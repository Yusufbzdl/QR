import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/wallet_store.dart';
import '../theme/app_theme.dart';

class ProfileScreen extends StatefulWidget {
  final WalletStore store;
  const ProfileScreen({super.key, required this.store});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _apiCtrl;
  bool? _apiHealthy;
  bool _checkingApi = false;
  bool _annualBilling = true;

  @override
  void initState() {
    super.initState();
    _apiCtrl = TextEditingController(text: widget.store.apiBaseUrl);
  }

  @override
  void dispose() {
    _apiCtrl.dispose();
    super.dispose();
  }

  Future<void> _testApi() async {
    setState(() => _checkingApi = true);
    await widget.store.setApiBaseUrl(_apiCtrl.text);
    final ok = await widget.store.checkBackendHealth();
    if (!mounted) return;
    setState(() {
      _apiHealthy = ok;
      _checkingApi = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Backend API bağlantısı başarılı!' : 'Sunucuya ulaşılamadı (Çevrimdışı mod aktif)'),
        backgroundColor: ok ? AppColors.primary : AppColors.warning,
      ),
    );
  }

  void _exportCsv() {
    final csv = widget.store.exportReceiptsCsv();
    Clipboard.setData(ClipboardData(text: csv));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Excel/CSV muhasebe çıktısı panoya kopyalandı!'),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  Future<void> _activatePlan(String tier, String label) async {
    await widget.store.setPlanTier(tier);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label aktif edildi!'),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final plan = widget.store.planTier;
        final submittedCount = widget.store.receipts.where((r) => r.submittedToAccounting).length;

        final proPrice = _annualBilling ? '62,40 ₺' : '79,00 ₺';
        final proSub = _annualBilling ? 'Yıllık 749 ₺ faturalandırılır (%21 tasarruf)' : 'Aylık faturalandırılır';
        final corpPrice = _annualBilling ? '199,00 ₺' : '249,00 ₺';
        final corpSub = _annualBilling ? 'Kullanıcı / ay (Yıllık ekip planı)' : 'Kullanıcı / ay (Aylık ekip planı)';

        return Scaffold(
          appBar: AppBar(
            title: const Text('Cüzdan, Muhasebe & Paketler',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Çevrimdışı Cüzdan Özeti
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primarySoft,
                    child: Icon(Icons.offline_bolt, color: AppColors.primary),
                  ),
                  title: const Text('Çevrimdışı Dijital Cüzdan',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${widget.store.receipts.length} fiş önbellekte • $submittedCount muhasebeye iletildi'),
                  trailing: const Icon(Icons.check_circle, color: AppColors.primary),
                ),
              ),
              const SizedBox(height: 12),

              // Excel / CSV Çıktısı
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Excel / CSV Muhasebe Çıktısı',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'PRO',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tüm fişlerinizi KDV ve masraf kırılımıyla Excel uyumlu CSV formatında dışa aktarın.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _exportCsv,
                          icon: const Icon(Icons.table_chart_outlined),
                          label: const Text('CSV Çıktısını Kopyala'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // Üyelik Planları Başlığı + Aylık/Yıllık Toggle
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Üyelik Planları',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Aylık', style: TextStyle(fontSize: 12))),
                      ButtonSegment(value: true, label: Text('Yıllık -%21', style: TextStyle(fontSize: 12))),
                    ],
                    selected: {_annualBilling},
                    onSelectionChanged: (s) => setState(() => _annualBilling = s.first),
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              _PlanCard(
                title: 'Freemium (B2C)',
                price: '0 ₺',
                priceSubtitle: 'Sonsuza kadar ücretsiz',
                badge: plan == 'free' ? 'Aktif Plan' : 'Seç',
                accentColor: AppColors.muted,
                highlighted: plan == 'free',
                features: const [
                  'Sınırsız dijital fiş saklama',
                  'Temel mağaza & ürün araması',
                  'Çevrimdışı dijital cüzdan erişimi',
                  'Aylık 3 adete kadar garanti hatırlatıcısı',
                ],
                ctaLabel: plan == 'free' ? 'Mevcut Planınız' : 'Ücretsiz Plana Geç',
                onTap: () => _activatePlan('free', 'Freemium (B2C)'),
              ),
              const SizedBox(height: 12),

              _PlanCard(
                title: 'Pro Paket (Bireysel)',
                price: '$proPrice / ay',
                priceSubtitle: proSub,
                badge: plan == 'pro' ? 'Aktif Plan' : 'En Popüler',
                accentColor: AppColors.primary,
                highlighted: plan == 'pro',
                recommended: true,
                features: const [
                  'Sınırsız garanti & 14 gün yasal iade alarmı',
                  'Marketler arası detaylı fiyat karşılaştırma',
                  'Excel / CSV & PDF muhasebe çıktısı',
                  'Sınırsız akıllı OCR fiş tarama',
                ],
                ctaLabel: plan == 'pro' ? 'Pro Aktif' : '7 Gün Ücretsiz Dene',
                onTap: () => _activatePlan('pro', 'Pro Paket'),
              ),
              const SizedBox(height: 12),

              _PlanCard(
                title: 'Kurumsal Harcama Yönetimi',
                price: corpPrice,
                priceSubtitle: corpSub,
                badge: plan == 'corporate' ? 'Aktif Plan' : 'Ekip & Şirket',
                accentColor: AppColors.secondary,
                highlighted: plan == 'corporate',
                features: const [
                  'Yemek, ulaşım ve ofis fişlerini tek tıkla muhasebeye iletme',
                  'Departman bazlı harcama limiti & onay akışı',
                  'Logo / Mikro / Excel uyumlu toplu KDV raporu',
                  'Çoklu kullanıcı ve merkezi fatura arşivi',
                ],
                ctaLabel: plan == 'corporate' ? 'Kurumsal Aktif' : 'Kurumsal Planı Seç',
                onTap: () => _activatePlan('corporate', 'Kurumsal Harcama Yönetimi'),
              ),

              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Backend API Sunucusu',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                          ),
                          if (_apiHealthy != null)
                            Icon(
                              _apiHealthy! ? Icons.cloud_done : Icons.cloud_off,
                              color: _apiHealthy! ? AppColors.primary : AppColors.warning,
                              size: 20,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _apiCtrl,
                        decoration: const InputDecoration(
                          labelText: 'API URL',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: _checkingApi ? null : _testApi,
                          icon: const Icon(Icons.sync),
                          label: Text(_checkingApi ? 'Test ediliyor...' : 'Bağlantıyı Test Et'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlanCard extends StatelessWidget {
  final String title;
  final String price;
  final String priceSubtitle;
  final String badge;
  final Color accentColor;
  final List<String> features;
  final String ctaLabel;
  final bool highlighted;
  final bool recommended;
  final VoidCallback onTap;

  const _PlanCard({
    required this.title,
    required this.price,
    required this.priceSubtitle,
    required this.badge,
    required this.accentColor,
    required this.features,
    required this.ctaLabel,
    required this.onTap,
    this.highlighted = false,
    this.recommended = false,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = highlighted
        ? accentColor
        : (recommended ? AppColors.primary.withValues(alpha: 0.45) : AppColors.border);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: borderColor,
          width: (highlighted || recommended) ? 1.8 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: highlighted ? AppColors.primarySoft : accentColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: highlighted ? AppColors.primary : accentColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              price,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: accentColor == AppColors.muted ? AppColors.ink : accentColor,
              ),
            ),
            Text(priceSubtitle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            const Divider(height: 20),
            ...features.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(Icons.check_circle, size: 16, color: accentColor == AppColors.muted ? AppColors.primary : accentColor),
                    const SizedBox(width: 8),
                    Expanded(child: Text(f, style: const TextStyle(fontSize: 13))),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: highlighted
                  ? OutlinedButton(onPressed: onTap, child: Text(ctaLabel))
                  : FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: accentColor),
                      onPressed: onTap,
                      child: Text(ctaLabel),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
