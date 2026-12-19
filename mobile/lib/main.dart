import 'package:flutter/material.dart';
import 'screens/analytics_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/receipt_list_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/warranty_screen.dart';
import 'services/wallet_store.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DijitalFisApp());
}

class DijitalFisApp extends StatelessWidget {
  const DijitalFisApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dijital Fiş & Garanti',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final WalletStore _store = WalletStore();
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _store.init();
  }

  @override
  Widget build(BuildContext context) {
    const titles = [
      'Dijital Fiş Cüzdanı',
      'Fiş & QR Tarama',
      'Garanti ve İade Takibi',
      'Fiyat & Harcama Analizi',
    ];

    final pages = [
      ReceiptListScreen(
        store: _store,
        onQuickScan: () => setState(() => _currentIndex = 1),
      ),
      ScanScreen(
        store: _store,
        onReceiptSaved: () => setState(() => _currentIndex = 0),
      ),
      WarrantyScreen(store: _store),
      AnalyticsScreen(store: _store),
    ];

    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final planLabel = _store.planTier == 'pro'
            ? 'PRO'
            : (_store.planTier == 'corporate' ? 'KURUMSAL' : 'FREE');
        final planColor = _store.planTier == 'corporate'
            ? AppColors.secondary
            : (_store.planTier == 'pro' ? AppColors.primary : AppColors.muted);

        return Scaffold(
          appBar: AppBar(
            title: Text(
              titles[_currentIndex],
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: ActionChip(
                  label: Text(
                    planLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: planColor,
                    ),
                  ),
                  backgroundColor: planColor.withValues(alpha: 0.1),
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => ProfileScreen(store: _store)),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cüzdan & Paketler',
                icon: const Icon(Icons.account_circle_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ProfileScreen(store: _store)),
                ),
              ),
            ],
          ),
          body: _store.isLoading
              ? const Center(child: CircularProgressIndicator())
              : pages[_currentIndex],
          bottomNavigationBar: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: 'Fişlerim',
              ),
              NavigationDestination(
                icon: Icon(Icons.qr_code_scanner_outlined),
                selectedIcon: Icon(Icons.qr_code_scanner),
                label: 'Tara',
              ),
              NavigationDestination(
                icon: Icon(Icons.verified_user_outlined),
                selectedIcon: Icon(Icons.verified_user),
                label: 'Garantiler',
              ),
              NavigationDestination(
                icon: Icon(Icons.analytics_outlined),
                selectedIcon: Icon(Icons.analytics),
                label: 'Analiz',
              ),
            ],
          ),
        );
      },
    );
  }
}
