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
      ReceiptListScreen(store: _store),
      ScanScreen(
        store: _store,
        onReceiptSaved: () => setState(() => _currentIndex = 0),
      ),
      WarrantyScreen(store: _store),
      AnalyticsScreen(store: _store),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          titles[_currentIndex],
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Cüzdan & Paketler',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ProfileScreen(store: _store)),
            ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: _store,
        builder: (context, _) {
          if (_store.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          return pages[_currentIndex];
        },
      ),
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
  }
}
