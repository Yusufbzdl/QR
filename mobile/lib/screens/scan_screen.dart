import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../models/receipt.dart';
import '../services/receipt_parser.dart';
import '../services/wallet_store.dart';
import '../theme/app_theme.dart';

class ScanScreen extends StatefulWidget {
  final WalletStore store;
  final VoidCallback onReceiptSaved;

  const ScanScreen({
    super.key,
    required this.store,
    required this.onReceiptSaved,
  });

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final MobileScannerController _scannerController = MobileScannerController();
  final TextEditingController _manualController = TextEditingController();
  final TextEditingController _ocrController = TextEditingController();
  bool _processing = false;
  bool _torchOn = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scannerController.dispose();
    _manualController.dispose();
    _ocrController.dispose();
    super.dispose();
  }

  Future<void> _handleQrRaw(String raw) async {
    if (_processing) return;
    setState(() => _processing = true);
    try {
      final (receipt, warranties) = await widget.store.ingestQrContent(raw);
      if (!mounted) return;
      _showSuccess(receipt, warranties);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('QR okuma hatası: $e'), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _pickAndRunOcr(ImageSource source) async {
    setState(() => _processing = true);
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: source);
      if (file == null) {
        setState(() => _processing = false);
        return;
      }
      final inputImage = InputImage.fromFilePath(file.path);
      final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final recognized = await recognizer.processImage(inputImage);
      await recognizer.close();
      _ocrController.text = recognized.text;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OCR hatası: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _previewAndSaveOcr() async {
    if (_ocrController.text.trim().isEmpty) return;
    try {
      final parsed = ReceiptParser.parseOcrText(_ocrController.text);
      if (!mounted) return;
      final confirmed = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Fiş Önizleme (OCR)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text('Mağaza: ${parsed.merchant}', style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('Toplam: ${parsed.total.toStringAsFixed(2)} ₺ • ${parsed.items.length} kalem'),
              const Divider(height: 20),
              ...parsed.items.take(5).map((it) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text(it.name, overflow: TextOverflow.ellipsis)),
                        Text('${it.lineTotal.toStringAsFixed(2)} ₺',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  )),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Düzenle'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Cüzdana Kaydet'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

      if (confirmed == true) {
        final warranties = await widget.store.addReceipt(parsed);
        if (mounted) _showSuccess(parsed, warranties);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OCR ayrıştırma hatası: $e')),
        );
      }
    }
  }

  void _showSuccess(Receipt receipt, List<Warranty> warranties) {
    final warrantyMsg = warranties.isNotEmpty
        ? ' (${warranties.length} ürün için otomatik garanti başlatıldı)'
        : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${receipt.merchant} fişi kaydedildi!$warrantyMsg'),
        backgroundColor: AppColors.primary,
      ),
    );
    widget.onReceiptSaved();
  }

  void _loadDemoQr() {
    _manualController.text = jsonEncode({
      'receipt_id': 'RCP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      'merchant': 'Anadolu Teknoloji Market',
      'branch_code': 'TR-06024',
      'timestamp': DateTime.now().toIso8601String(),
      'currency': 'TRY',
      'total': 3299.00,
      'tax_total': 549.83,
      'items': [
        {'name': 'Akıllı Saat Sport', 'qty': 1, 'unit_price': 2899.00, 'vat_rate': 20},
        {'name': 'Filtre Kahve 250g', 'qty': 1, 'unit_price': 400.00, 'vat_rate': 1},
      ],
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: AppColors.surface,
          child: TabBar(
            controller: _tabController,
            labelColor: AppColors.primary,
            indicatorColor: AppColors.primary,
            tabs: const [
              Tab(icon: Icon(Icons.qr_code_scanner), text: 'Kamera QR'),
              Tab(icon: Icon(Icons.document_scanner), text: 'Akıllı OCR'),
              Tab(icon: Icon(Icons.code), text: 'QR / JSON Test'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              // 1) Kamera QR
              Stack(
                children: [
                  MobileScanner(
                    controller: _scannerController,
                    onDetect: (capture) {
                      final barcodes = capture.barcodes;
                      if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                        _handleQrRaw(barcodes.first.rawValue!);
                      }
                    },
                  ),
                  Center(
                    child: Container(
                      width: 240,
                      height: 240,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2.5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 16,
                    right: 16,
                    child: CircleAvatar(
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off, color: Colors.white),
                        onPressed: () {
                          _scannerController.toggleTorch();
                          setState(() => _torchOn = !_torchOn);
                        },
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 24,
                    left: 24,
                    right: 24,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Kasa ekranındaki Dinamik QR veya E-Arşiv / GİB karekodunu çerçeveye hizalayın.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),

              // 2) Akıllı OCR
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Kağıt Fiş Fotoğrafı Tara',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Google ML Kit ile fişteki mağaza, tarih ve kalemleri otomatik çıkarın.',
                            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: _processing ? null : () => _pickAndRunOcr(ImageSource.camera),
                                  icon: const Icon(Icons.camera_alt),
                                  label: const Text('Kamera'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _processing ? null : () => _pickAndRunOcr(ImageSource.gallery),
                                  icon: const Icon(Icons.photo_library),
                                  label: const Text('Galeri'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ocrController,
                    maxLines: 7,
                    decoration: const InputDecoration(
                      labelText: 'Fiş Metni (OCR Çıktısı)',
                      hintText: 'ORNEK BAKKAL\n18.12.2026\nTam Yağlı Süt 1L 45.00\nTOPLAM 45.00',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () {
                          _ocrController.text =
                              'KÖŞE SÜPERMARKET\n18.12.2026\nTam Yağlı Süt 1L 44.00\nEkmek 2 x 10.00\nTOPLAM 64.00';
                        },
                        child: const Text('Örnek OCR Doldur'),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _processing ? null : _previewAndSaveOcr,
                        icon: const Icon(Icons.visibility),
                        label: const Text('Önizle ve Kaydet'),
                      ),
                    ],
                  ),
                ],
              ),

              // 3) QR / JSON Test
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Dinamik QR JSON veya GİB E-Arşiv URL yapıştırarak tüm akışı kamerasız test edebilirsiniz.',
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _manualController,
                    maxLines: 9,
                    decoration: const InputDecoration(
                      labelText: 'QR İçeriği (JSON veya E-Arşiv URL)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: _loadDemoQr,
                        child: const Text('Demo Dinamik QR'),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          _manualController.text =
                              'https://earsivportal.efatura.gov.tr/verify?ettn=f1e2d3c4-5678&vkn=9876543210&tarih=18.12.2026&tutar=349.90';
                        },
                        child: const Text('Demo E-Arşiv GİB'),
                      ),
                      FilledButton(
                        onPressed: _processing ? null : () => _handleQrRaw(_manualController.text),
                        child: const Text('Çözümle ve Kaydet'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
