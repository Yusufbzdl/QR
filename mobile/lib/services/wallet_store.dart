import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/receipt.dart';
import 'receipt_parser.dart';

class PriceComparisonPoint {
  final String itemName;
  final String merchant;
  final double unitPrice;
  final DateTime timestamp;
  final String receiptId;

  const PriceComparisonPoint({
    required this.itemName,
    required this.merchant,
    required this.unitPrice,
    required this.timestamp,
    required this.receiptId,
  });
}

class WalletStore extends ChangeNotifier {
  static const _receiptsKey = 'df_receipts_v1';
  static const _warrantiesKey = 'df_warranties_v1';
  static const _seededKey = 'df_seeded_v1';
  static const _planKey = 'df_plan_v1';
  static const _apiUrlKey = 'df_api_url_v1';

  String _apiBaseUrl;
  String _planTier = 'free'; // free | pro | corporate
  List<Receipt> _receipts = [];
  List<Warranty> _warranties = [];
  bool _loading = true;

  WalletStore({String apiBaseUrl = 'http://10.0.2.2:4000'}) : _apiBaseUrl = apiBaseUrl;

  String get apiBaseUrl => _apiBaseUrl;
  String get planTier => _planTier;
  List<Receipt> get receipts => List.unmodifiable(_receipts);
  List<Warranty> get warranties => List.unmodifiable(_warranties);
  bool get isLoading => _loading;

  Future<void> init() async {
    _loading = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    _planTier = prefs.getString(_planKey) ?? 'free';
    _apiBaseUrl = prefs.getString(_apiUrlKey) ?? _apiBaseUrl;
    final seeded = prefs.getBool(_seededKey) ?? false;

    if (!seeded) {
      await _seedInitialData(prefs);
    } else {
      _loadFromPrefs(prefs);
    }
    _loading = false;
    notifyListeners();
  }

  void _loadFromPrefs(SharedPreferences prefs) {
    final rJson = prefs.getString(_receiptsKey);
    if (rJson != null) {
      final list = jsonDecode(rJson) as List<dynamic>;
      _receipts = list
          .map((e) => Receipt.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }

    final wJson = prefs.getString(_warrantiesKey);
    if (wJson != null) {
      final list = jsonDecode(wJson) as List<dynamic>;
      _warranties = list
          .map((e) => Warranty.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList()
        ..sort((a, b) => a.warrantyEndDate.compareTo(b.warrantyEndDate));
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _receiptsKey,
      jsonEncode(_receipts.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(
      _warrantiesKey,
      jsonEncode(_warranties.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _seedInitialData(SharedPreferences prefs) async {
    final now = DateTime.now();
    final samples = [
      Receipt(
        id: 'RCP-20261217-8842',
        receiptId: 'RCP-20261217-8842',
        sourceType: ReceiptSourceType.dynamicQr,
        merchant: 'Ornek Market',
        branchCode: 'TR-34012',
        timestamp: now.subtract(const Duration(days: 1)),
        total: 485.50,
        taxTotal: 44.10,
        items: const [
          ReceiptItem(name: 'Tam Yağlı Süt 1L', qty: 2, unitPrice: 45.00, vatRate: 1, category: 'Gıda'),
          ReceiptItem(name: 'Filtre Kahve 250g', qty: 1, unitPrice: 395.50, vatRate: 1, category: 'Gıda'),
        ],
      ),
      Receipt(
        id: 'RCP-TEK-4410',
        receiptId: 'RCP-TEK-4410',
        sourceType: ReceiptSourceType.dynamicQr,
        merchant: 'TeknoStore Kadıköy',
        branchCode: 'TR-34088',
        timestamp: now.subtract(const Duration(days: 5)),
        total: 2649.00,
        taxTotal: 441.50,
        items: const [
          ReceiptItem(name: 'Bluetooth Kulaklık Pro', qty: 1, unitPrice: 2499.00, vatRate: 20, category: 'Elektronik'),
          ReceiptItem(name: 'USB-C Hızlı Şarj Kablosu', qty: 1, unitPrice: 150.00, vatRate: 20, category: 'Elektronik'),
        ],
      ),
      Receipt(
        id: 'GIB-9A8B7C6D5E',
        receiptId: 'GIB-9A8B7C6D5E',
        sourceType: ReceiptSourceType.eArsiv,
        merchant: 'Ege Süpermarket',
        branchCode: 'VKN-1234567890',
        ettn: '9a8b7c6d-5e4f-1122-3344-556677889900',
        vkn: '1234567890',
        timestamp: now.subtract(const Duration(days: 9)),
        total: 237.50,
        taxTotal: 19.50,
        items: const [
          ReceiptItem(name: 'Tam Yağlı Süt 1L', qty: 2, unitPrice: 42.50, vatRate: 1, category: 'Gıda'),
          ReceiptItem(name: 'Bulaşık Deterjanı 1.5L', qty: 1, unitPrice: 152.50, vatRate: 20, category: 'Temizlik'),
        ],
      ),
    ];

    for (final r in samples) {
      await addReceipt(r, persistNow: false);
    }
    await prefs.setBool(_seededKey, true);
    await _persist();
  }

  /// Fiş ekler ve elektronik/dayanıklı tüketim ürünleri için otomatik garanti + 14 gün iade başlatır.
  Future<List<Warranty>> addReceipt(Receipt receipt, {bool persistNow = true}) async {
    final exists = _receipts.any((r) => r.receiptId == receipt.receiptId);
    if (exists) return [];

    _receipts.insert(0, receipt);
    _receipts.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final createdWarranties = <Warranty>[];
    for (final item in receipt.items) {
      final info = ReceiptParser.classifyItem(item.name);
      if (info.warrantyMonths > 0) {
        final end = DateTime(
          receipt.timestamp.year,
          receipt.timestamp.month + info.warrantyMonths,
          receipt.timestamp.day,
        );
        final ret = receipt.timestamp.add(const Duration(days: 14));
        final w = Warranty(
          id: 'WAR-${receipt.receiptId}-${item.name.hashCode.abs()}',
          receiptId: receipt.receiptId,
          itemName: item.name,
          merchant: receipt.merchant,
          purchaseDate: receipt.timestamp,
          warrantyMonths: info.warrantyMonths,
          warrantyEndDate: end,
          returnDeadlineDate: ret,
          notes: '${receipt.receiptId} fişinden otomatik eklendi',
        );
        _warranties.add(w);
        createdWarranties.add(w);
      }
    }
    _warranties.sort((a, b) => a.warrantyEndDate.compareTo(b.warrantyEndDate));

    if (persistNow) {
      await _persist();
      notifyListeners();
    }
    return createdWarranties;
  }

  Future<void> deleteReceipt(String receiptId) async {
    _receipts.removeWhere((r) => r.receiptId == receiptId);
    await _persist();
    notifyListeners();
  }

  Future<void> addManualWarranty({
    required String itemName,
    required String merchant,
    required DateTime purchaseDate,
    required int months,
  }) async {
    final end = DateTime(purchaseDate.year, purchaseDate.month + months, purchaseDate.day);
    final ret = purchaseDate.add(const Duration(days: 14));
    _warranties.add(Warranty(
      id: 'WAR-MAN-${DateTime.now().millisecondsSinceEpoch}',
      itemName: itemName,
      merchant: merchant,
      purchaseDate: purchaseDate,
      warrantyMonths: months,
      warrantyEndDate: end,
      returnDeadlineDate: ret,
      notes: 'Manuel garanti kaydı',
    ));
    _warranties.sort((a, b) => a.warrantyEndDate.compareTo(b.warrantyEndDate));
    await _persist();
    notifyListeners();
  }

  Future<void> deleteWarranty(String id) async {
    _warranties.removeWhere((w) => w.id == id);
    await _persist();
    notifyListeners();
  }

  Future<void> setPlanTier(String tier) async {
    _planTier = tier;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_planKey, tier);
    notifyListeners();
  }

  Future<void> setApiBaseUrl(String url) async {
    _apiBaseUrl = url.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiUrlKey, _apiBaseUrl);
    notifyListeners();
  }

  Future<bool> checkBackendHealth() async {
    try {
      final resp = await http
          .get(Uri.parse('$_apiBaseUrl/health'))
          .timeout(const Duration(seconds: 3));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<void> submitToAccounting(String receiptId, String expenseType) async {
    final idx = _receipts.indexWhere((r) => r.receiptId == receiptId);
    if (idx == -1) return;
    _receipts[idx] = _receipts[idx].copyWith(
      submittedToAccounting: true,
      expenseType: expenseType,
    );
    await _persist();
    notifyListeners();
  }

  Receipt? findReceiptById(String? receiptId) {
    if (receiptId == null) return null;
    for (final r in _receipts) {
      if (r.receiptId == receiptId) return r;
    }
    return null;
  }

  List<Warranty> warrantiesForReceipt(String receiptId) {
    return _warranties.where((w) => w.receiptId == receiptId).toList();
  }

  String exportReceiptsCsv() {
    final buf = StringBuffer()
      ..writeln('Fis No;Tarih;Magaza;Kaynak;Kategori/Masraf;KDV;Toplam;Para Birimi;Muhasebe');
    for (final r in _receipts) {
      final date = r.timestamp.toIso8601String().substring(0, 16).replaceAll('T', ' ');
      final exp = r.expenseType ?? (r.items.isNotEmpty ? r.items.first.category : 'Diğer');
      final acc = r.submittedToAccounting ? 'İletildi' : 'Bekliyor';
      buf.writeln(
        '${r.receiptId};$date;${r.merchant};${r.sourceType.label};$exp;${r.taxTotal.toStringAsFixed(2)};${r.total.toStringAsFixed(2)};${r.currency};$acc',
      );
    }
    return buf.toString();
  }

  /// QR içeriğini çözümler: `dfis://` tokenı ise backend API'den çeker, JSON/E-Arşiv ise yerel ayrıştırır.
  Future<(Receipt, List<Warranty>)> ingestQrContent(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.startsWith('dfis://')) {
      final uri = Uri.parse(trimmed);
      final token = uri.queryParameters['token'];
      if (token == null) {
        throw const FormatException('Geçersiz dfis:// QR bağlantısı');
      }
      final resp = await http
          .post(
            Uri.parse('$apiBaseUrl/api/receipts/demo-qr'),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final receipt = Receipt.fromJson(Map<String, dynamic>.from(data['payload'] as Map));
        final warranties = await addReceipt(receipt);
        return (receipt, warranties);
      }
      throw Exception('Sunucudan QR çözümlenemedi (${resp.statusCode})');
    }

    final receipt = ReceiptParser.parseQrContent(trimmed);
    final warranties = await addReceipt(receipt);
    return (receipt, warranties);
  }

  List<Receipt> searchReceipts({
    String query = '',
    ReceiptSourceType? sourceFilter,
  }) {
    final q = query.trim().toLowerCase();
    return _receipts.where((r) {
      if (sourceFilter != null && r.sourceType != sourceFilter) return false;
      if (q.isEmpty) return true;
      return r.merchant.toLowerCase().contains(q) ||
          r.receiptId.toLowerCase().contains(q) ||
          r.items.any((it) => it.name.toLowerCase().contains(q));
    }).toList();
  }

  Map<String, double> getCategorySpending({int? year, int? month}) {
    final totals = <String, double>{};
    for (final r in _receipts) {
      if (year != null && r.timestamp.year != year) continue;
      if (month != null && r.timestamp.month != month) continue;
      for (final it in r.items) {
        totals[it.category] = (totals[it.category] ?? 0.0) + it.lineTotal;
      }
    }
    return totals;
  }

  double getTotalSpending({int? year, int? month}) {
    return _receipts.where((r) {
      if (year != null && r.timestamp.year != year) return false;
      if (month != null && r.timestamp.month != month) return false;
      return true;
    }).fold(0.0, (sum, r) => sum + r.total);
  }

  List<PriceComparisonPoint> getPriceHistory(String itemQuery) {
    final q = itemQuery.trim().toLowerCase();
    final points = <PriceComparisonPoint>[];
    for (final r in _receipts) {
      for (final it in r.items) {
        if (q.isEmpty || it.name.toLowerCase().contains(q)) {
          points.add(PriceComparisonPoint(
            itemName: it.name,
            merchant: r.merchant,
            unitPrice: it.unitPrice,
            timestamp: r.timestamp,
            receiptId: r.receiptId,
          ));
        }
      }
    }
    points.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return points;
  }
}
