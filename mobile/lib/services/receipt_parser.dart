import 'dart:convert';
import '../models/receipt.dart';

class CategoryInfo {
  final String category;
  final int warrantyMonths;
  const CategoryInfo(this.category, this.warrantyMonths);
}

class ReceiptParser {
  static CategoryInfo classifyItem(String name) {
    final lower = name.toLowerCase();
    const electronics = [
      'kulaklık', 'kulaklik', 'telefon', 'şarj', 'sarj', 'kablo', 'mouse',
      'klavye', 'monitör', 'monitor', 'tv', 'televizyon', 'laptop', 'tablet',
      'kahve makinesi', 'blender', 'ütü', 'utu', 'süpürge', 'supurge', 'saat',
      'ssd', 'powerbank', 'hoparlör', 'hoparlor', 'airfryer',
    ];
    if (electronics.any(lower.contains)) {
      return const CategoryInfo('Elektronik', 24);
    }

    const food = [
      'süt', 'sut', 'kahve', 'ekmek', 'peynir', 'yoğurt', 'yogurt', 'yumurta',
      'çay', 'cay', 'su', 'makarna', 'pirinç', 'pirinc', 'yağ', 'yag', 'et',
      'tavuk', 'domates', 'elma', 'muz', 'çikolata', 'cikolata', 'bisküvi',
    ];
    if (food.any(lower.contains)) {
      return const CategoryInfo('Gıda', 0);
    }

    const cleaning = [
      'deterjan', 'şampuan', 'sampuan', 'sabun', 'çamaşır', 'camasir',
      'bulaşık', 'bulasik', 'kağıt havlu', 'tuvalet kağıdı', 'yumuşatıcı',
      'temizleyici', 'dezenfektan',
    ];
    if (cleaning.any(lower.contains)) {
      return const CategoryInfo('Temizlik', 0);
    }

    const clothing = [
      'ayakkabı', 'ayakkabi', 'mont', 'ceket', 'pantolon', 'gömlek', 'gomlek',
      'tişört', 'tisort', 'kazak', 'çanta', 'canta',
    ];
    if (clothing.any(lower.contains)) {
      return const CategoryInfo('Giyim', 12);
    }

    return const CategoryInfo('Diğer', 0);
  }

  /// Dinamik QR JSON veya E-Arşiv GİB karekodunu yerel olarak ayrıştırır.
  static Receipt parseQrContent(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Karekod içeriği boş');
    }

    // 1) Standart Dinamik QR JSON (Doküman Bölüm 4 şeması)
    if (trimmed.startsWith('{')) {
      final decoded = jsonDecode(trimmed) as Map<String, dynamic>;
      if (decoded.containsKey('ettn') || decoded.containsKey('vkn')) {
        return _buildFromEArsivMap(decoded);
      }
      final rawItems = (decoded['items'] as List<dynamic>? ?? []);
      final items = rawItems.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        final cat = classifyItem((m['name'] ?? '').toString());
        return ReceiptItem.fromJson(m, fallbackCategory: cat.category);
      }).toList();

      return Receipt(
        id: (decoded['receipt_id'] ?? 'RCP-${DateTime.now().millisecondsSinceEpoch}').toString(),
        receiptId: (decoded['receipt_id'] ?? 'RCP-${DateTime.now().millisecondsSinceEpoch}').toString(),
        sourceType: ReceiptSourceType.dynamicQr,
        merchant: (decoded['merchant'] ?? 'Market').toString(),
        branchCode: decoded['branch_code']?.toString(),
        timestamp: DateTime.tryParse((decoded['timestamp'] ?? '').toString()) ?? DateTime.now(),
        currency: (decoded['currency'] ?? 'TRY').toString(),
        total: (decoded['total'] is num) ? (decoded['total'] as num).toDouble() : 0.0,
        taxTotal: (decoded['tax_total'] is num) ? (decoded['tax_total'] as num).toDouble() : 0.0,
        items: items,
      );
    }

    // 2) E-Arşiv / GİB URL veya anahtar=değer formatı
    if (trimmed.contains('ettn=') ||
        trimmed.contains('ETTN=') ||
        trimmed.contains('vkn=') ||
        trimmed.contains('VKN=')) {
      final queryPart = trimmed.contains('?') ? trimmed.split('?')[1] : trimmed;
      final normalized = queryPart.replaceAll(';', '&').replaceAll('\n', '&');
      final params = Uri.splitQueryString(normalized);
      final lowerMap = <String, dynamic>{};
      params.forEach((k, v) => lowerMap[k.toLowerCase()] = v);
      return _buildFromEArsivMap(lowerMap);
    }

    throw const FormatException('Tanınmayan QR formatı (Dinamik QR veya E-Arşiv bekleniyor)');
  }

  static Receipt _buildFromEArsivMap(Map<String, dynamic> data) {
    final ettn = (data['ettn'] ?? data['uuid'] ?? '').toString();
    final vkn = (data['vkn'] ?? data['tckn'] ?? '').toString();
    final rawTotal = (data['tutar'] ?? data['toplam'] ?? data['total'] ?? '0')
        .toString()
        .replaceAll(',', '.');
    final total = double.tryParse(rawTotal) ?? 0.0;
    final merchant = (data['unvan'] ?? data['merchant'] ?? (vkn.isNotEmpty ? 'VKN $vkn' : 'E-Arşiv İşletme')).toString();

    DateTime ts = DateTime.now();
    final rawDate = (data['tarih'] ?? data['date'] ?? '').toString();
    final ddMmYyyy = RegExp(r'^(\d{2})\.(\d{2})\.(\d{4})$').firstMatch(rawDate);
    if (ddMmYyyy != null) {
      ts = DateTime(
        int.parse(ddMmYyyy.group(3)!),
        int.parse(ddMmYyyy.group(2)!),
        int.parse(ddMmYyyy.group(1)!),
        12,
      );
    } else if (rawDate.isNotEmpty) {
      ts = DateTime.tryParse(rawDate) ?? ts;
    }

    final rid = ettn.isNotEmpty
        ? 'GIB-${ettn.substring(0, ettn.length >= 10 ? 10 : ettn.length).toUpperCase()}'
        : 'GIB-${DateTime.now().millisecondsSinceEpoch}';

    return Receipt(
      id: rid,
      receiptId: rid,
      sourceType: ReceiptSourceType.eArsiv,
      merchant: merchant,
      branchCode: vkn.isNotEmpty ? 'VKN-$vkn' : null,
      ettn: ettn.isNotEmpty ? ettn : null,
      vkn: vkn.isNotEmpty ? vkn : null,
      timestamp: ts,
      total: total,
      taxTotal: double.parse((total * 0.1).toStringAsFixed(2)),
      items: [
        ReceiptItem(
          name: 'E-Arşiv Fiş Kalemi',
          qty: 1,
          unitPrice: total,
          vatRate: 10,
          category: 'Diğer',
        ),
      ],
    );
  }

  /// OCR ile okunan ham fiş metnini ayrıştırır.
  static Receipt parseOcrText(String ocrText) {
    final lines = ocrText
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      throw const FormatException('OCR metni boş');
    }

    final merchant = lines.first.length > 50 ? lines.first.substring(0, 50) : lines.first;
    DateTime ts = DateTime.now();
    final dateReg = RegExp(r'(\d{2})[./-](\d{2})[./-](\d{4})');
    for (final line in lines) {
      final m = dateReg.firstMatch(line);
      if (m != null) {
        ts = DateTime(
          int.parse(m.group(3)!),
          int.parse(m.group(2)!),
          int.parse(m.group(1)!),
          12,
        );
        break;
      }
    }

    double total = 0.0;
    double taxTotal = 0.0;
    final items = <ReceiptItem>[];
    final priceReg = RegExp(r'^(.+?)\s+(?:(\d+)\s*[xX*]\s*)?(\d+[.,]\d{2})\s*(?:TL|₺)?$');

    for (var i = 1; i < lines.length; i++) {
      final line = lines[i];
      final upper = line.toUpperCase();
      if (upper.contains('TOPLAM') && !upper.contains('KDV')) {
        final m = RegExp(r'(\d+[.,]\d{2})').firstMatch(line);
        if (m != null) total = double.tryParse(m.group(1)!.replaceAll(',', '.')) ?? total;
        continue;
      }
      if (upper.contains('KDV') || upper.contains('TOPKDV')) {
        final m = RegExp(r'(\d+[.,]\d{2})').firstMatch(line);
        if (m != null) taxTotal = double.tryParse(m.group(1)!.replaceAll(',', '.')) ?? taxTotal;
        continue;
      }
      final m = priceReg.firstMatch(line);
      if (m != null) {
        final name = m.group(1)!.replaceAll(RegExp(r'[*%#]+'), '').trim();
        final qty = m.group(2) != null ? double.parse(m.group(2)!) : 1.0;
        final price = double.tryParse(m.group(3)!.replaceAll(',', '.')) ?? 0.0;
        if (name.length >= 2 && price > 0) {
          final info = classifyItem(name);
          items.add(ReceiptItem(
            name: name,
            qty: qty,
            unitPrice: double.parse((price / qty).toStringAsFixed(2)),
            vatRate: 10,
            category: info.category,
          ));
        }
      }
    }

    if (total == 0.0 && items.isNotEmpty) {
      total = items.fold(0.0, (sum, it) => sum + it.lineTotal);
    }

    final rid = 'OCR-${DateTime.now().millisecondsSinceEpoch}';
    return Receipt(
      id: rid,
      receiptId: rid,
      sourceType: ReceiptSourceType.ocr,
      merchant: merchant,
      timestamp: ts,
      total: double.parse(total.toStringAsFixed(2)),
      taxTotal: taxTotal,
      items: items.isNotEmpty
          ? items
          : [
              ReceiptItem(
                name: 'Okunan Fiş Kalemi',
                qty: 1,
                unitPrice: total,
                vatRate: 10,
                category: 'Diğer',
              ),
            ],
    );
  }
}
