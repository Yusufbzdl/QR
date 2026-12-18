enum ReceiptSourceType { dynamicQr, eArsiv, ocr }

extension ReceiptSourceTypeExt on ReceiptSourceType {
  String get apiValue {
    switch (this) {
      case ReceiptSourceType.dynamicQr:
        return 'dynamic_qr';
      case ReceiptSourceType.eArsiv:
        return 'e_arsiv';
      case ReceiptSourceType.ocr:
        return 'ocr';
    }
  }

  String get label {
    switch (this) {
      case ReceiptSourceType.dynamicQr:
        return 'Dinamik QR';
      case ReceiptSourceType.eArsiv:
        return 'E-Arşiv / GİB';
      case ReceiptSourceType.ocr:
        return 'Akıllı OCR';
    }
  }

  static ReceiptSourceType fromApi(String? value) {
    switch (value) {
      case 'e_arsiv':
        return ReceiptSourceType.eArsiv;
      case 'ocr':
        return ReceiptSourceType.ocr;
      default:
        return ReceiptSourceType.dynamicQr;
    }
  }
}

class ReceiptItem {
  final String name;
  final double qty;
  final double unitPrice;
  final double vatRate;
  final String category;

  const ReceiptItem({
    required this.name,
    required this.qty,
    required this.unitPrice,
    required this.vatRate,
    required this.category,
  });

  double get lineTotal => double.parse((qty * unitPrice).toStringAsFixed(2));

  factory ReceiptItem.fromJson(Map<String, dynamic> json, {String? fallbackCategory}) {
    return ReceiptItem(
      name: (json['name'] ?? '').toString(),
      qty: (json['qty'] is num) ? (json['qty'] as num).toDouble() : 1.0,
      unitPrice: (json['unit_price'] is num)
          ? (json['unit_price'] as num).toDouble()
          : double.tryParse((json['unit_price'] ?? '0').toString()) ?? 0.0,
      vatRate: (json['vat_rate'] is num) ? (json['vat_rate'] as num).toDouble() : 1.0,
      category: (json['category'] ?? fallbackCategory ?? 'Diğer').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'qty': qty,
        'unit_price': unitPrice,
        'vat_rate': vatRate,
        'category': category,
      };
}

class Receipt {
  final String id;
  final String receiptId;
  final ReceiptSourceType sourceType;
  final String merchant;
  final String? branchCode;
  final String? ettn;
  final String? vkn;
  final DateTime timestamp;
  final String currency;
  final double total;
  final double taxTotal;
  final List<ReceiptItem> items;
  final bool synced;
  final bool submittedToAccounting;
  final String? expenseType; // Yemek, Ulaşım, Ofis, Kişisel

  const Receipt({
    required this.id,
    required this.receiptId,
    required this.sourceType,
    required this.merchant,
    this.branchCode,
    this.ettn,
    this.vkn,
    required this.timestamp,
    this.currency = 'TRY',
    required this.total,
    required this.taxTotal,
    required this.items,
    this.synced = false,
    this.submittedToAccounting = false,
    this.expenseType,
  });

  Receipt copyWith({
    bool? synced,
    bool? submittedToAccounting,
    String? expenseType,
  }) {
    return Receipt(
      id: id,
      receiptId: receiptId,
      sourceType: sourceType,
      merchant: merchant,
      branchCode: branchCode,
      ettn: ettn,
      vkn: vkn,
      timestamp: timestamp,
      currency: currency,
      total: total,
      taxTotal: taxTotal,
      items: items,
      synced: synced ?? this.synced,
      submittedToAccounting: submittedToAccounting ?? this.submittedToAccounting,
      expenseType: expenseType ?? this.expenseType,
    );
  }

  factory Receipt.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? []);
    return Receipt(
      id: (json['id'] ?? json['receipt_id'] ?? '').toString(),
      receiptId: (json['receipt_id'] ?? '').toString(),
      sourceType: ReceiptSourceTypeExt.fromApi(json['source_type']?.toString()),
      merchant: (json['merchant'] ?? 'Bilinmeyen Mağaza').toString(),
      branchCode: json['branch_code']?.toString(),
      ettn: json['ettn']?.toString(),
      vkn: json['vkn']?.toString(),
      timestamp: DateTime.tryParse((json['timestamp'] ?? '').toString()) ?? DateTime.now(),
      currency: (json['currency'] ?? 'TRY').toString(),
      total: (json['total'] is num) ? (json['total'] as num).toDouble() : 0.0,
      taxTotal: (json['tax_total'] is num) ? (json['tax_total'] as num).toDouble() : 0.0,
      items: rawItems
          .map((e) => ReceiptItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      synced: json['synced'] == true,
      submittedToAccounting: json['submitted_to_accounting'] == true,
      expenseType: json['expense_type']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'receipt_id': receiptId,
        'source_type': sourceType.apiValue,
        'merchant': merchant,
        'branch_code': branchCode,
        'ettn': ettn,
        'vkn': vkn,
        'timestamp': timestamp.toIso8601String(),
        'currency': currency,
        'total': total,
        'tax_total': taxTotal,
        'items': items.map((e) => e.toJson()).toList(),
        'synced': synced,
        'submitted_to_accounting': submittedToAccounting,
        'expense_type': expenseType,
      };
}

class Warranty {
  final String id;
  final String? receiptId;
  final String itemName;
  final String merchant;
  final DateTime purchaseDate;
  final int warrantyMonths;
  final DateTime warrantyEndDate;
  final DateTime returnDeadlineDate;
  final String? notes;

  const Warranty({
    required this.id,
    this.receiptId,
    required this.itemName,
    required this.merchant,
    required this.purchaseDate,
    required this.warrantyMonths,
    required this.warrantyEndDate,
    required this.returnDeadlineDate,
    this.notes,
  });

  int get daysRemaining {
    final diff = warrantyEndDate.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  int get returnDaysRemaining {
    final diff = returnDeadlineDate.difference(DateTime.now()).inDays;
    return diff < 0 ? 0 : diff;
  }

  bool get canReturn => returnDeadlineDate.isAfter(DateTime.now());
  bool get isExpired => warrantyEndDate.isBefore(DateTime.now());
  bool get isExpiringSoon => !isExpired && daysRemaining <= 30;

  double get progress {
    final totalDays = warrantyEndDate.difference(purchaseDate).inDays;
    if (totalDays <= 0) return 1.0;
    final elapsed = DateTime.now().difference(purchaseDate).inDays;
    return (elapsed / totalDays).clamp(0.0, 1.0);
  }

  factory Warranty.fromJson(Map<String, dynamic> json) {
    final purchase = DateTime.tryParse((json['purchase_date'] ?? '').toString()) ?? DateTime.now();
    final months = (json['warranty_months'] is num) ? (json['warranty_months'] as num).toInt() : 24;
    final end = DateTime.tryParse((json['warranty_end_date'] ?? '').toString()) ??
        DateTime(purchase.year, purchase.month + months, purchase.day);
    final ret = DateTime.tryParse((json['return_deadline_date'] ?? '').toString()) ??
        purchase.add(const Duration(days: 14));

    return Warranty(
      id: (json['id'] ?? '').toString(),
      receiptId: json['receipt_id']?.toString(),
      itemName: (json['item_name'] ?? '').toString(),
      merchant: (json['merchant'] ?? '').toString(),
      purchaseDate: purchase,
      warrantyMonths: months,
      warrantyEndDate: end,
      returnDeadlineDate: ret,
      notes: json['notes']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'receipt_id': receiptId,
        'item_name': itemName,
        'merchant': merchant,
        'purchase_date': purchaseDate.toIso8601String(),
        'warranty_months': warrantyMonths,
        'warranty_end_date': warrantyEndDate.toIso8601String(),
        'return_deadline_date': returnDeadlineDate.toIso8601String(),
        'notes': notes,
      };
}
