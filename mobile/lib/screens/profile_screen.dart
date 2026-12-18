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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final plan = widget.store.planTier;
        final submittedCount = widget.store.receipts.where((r) => r.submittedToAccounting).length;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Cüzdan, Muhasebe & Paketler',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primarySoft,
                    child: Icon(Icons.offline_bolt, color: AppColors.primary),
                  ),
                  title: const Text('Çevrimdışı Dijital Cüzdan',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${widget.store.receipts.length} fiş cihazda önbellekte • $submittedCount muhasebeye iletildi'),
                  trailing: const Icon(Icons.check_circle, color: AppColors.primary),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Excel / CSV Muhasebe Çıktısı',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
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
              const SizedBox(height: 12),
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
              const SizedBox(height: 20),
              const Text(
                'Üyelik Planı Seçimi',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              _PlanCard(
                title: 'Freemium (B2C)',
                badge: plan == 'free' ? 'Aktif' : 'Seç',
                description: 'Sınırsız fiş saklama, temel arama ve çevrimdışı cüzdan.',
                highlighted: plan == 'free',
                onTap: () => widget.store.setPlanTier('free'),
              ),
              const SizedBox(height: 10),
              _PlanCard(
                title: 'Pro Paket',
                badge: plan == 'pro' ? 'Aktif' : 'Seç',
                description: 'Detaylı fiyat karşılaştırma, Excel/CSV muhasebe çıktısı ve sınırsız garanti hatırlatıcısı.',
                highlighted: plan == 'pro',
                onTap: () => widget.store.setPlanTier('pro'),
              ),
              const SizedBox(height: 10),
              _PlanCard(
                title: 'Kurumsal Harcama Yönetimi',
                badge: plan == 'corporate' ? 'Aktif' : 'Seç',
                description: 'Çalışan yemek, ulaşım ve ofis fişlerini tek tıkla muhasebeye iletme.',
                highlighted: plan == 'corporate',
                onTap: () => widget.store.setPlanTier('corporate'),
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
  final String badge;
  final String description;
  final bool highlighted;
  final VoidCallback onTap;

  const _PlanCard({
    required this.title,
    required this.badge,
    required this.description,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: highlighted ? AppColors.primary : AppColors.border,
          width: highlighted ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: highlighted ? AppColors.primarySoft : AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: highlighted ? AppColors.primary : AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(description, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}
