import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/receipt.dart';
import '../services/wallet_store.dart';
import '../theme/app_theme.dart';

class ReceiptListScreen extends StatefulWidget {
  final WalletStore store;
  final VoidCallback? onQuickScan;
  const ReceiptListScreen({super.key, required this.store, this.onQuickScan});

  @override
  State<ReceiptListScreen> createState() => _ReceiptListScreenState();
}

class _ReceiptListScreenState extends State<ReceiptListScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  ReceiptSourceType? _sourceFilter;
  int _dateFilter = 0; // 0: Tümü, 1: Son 7 Gün, 2: Bu Ay

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Color _badgeColor(ReceiptSourceType type) {
    switch (type) {
      case ReceiptSourceType.dynamicQr:
        return AppColors.primary;
      case ReceiptSourceType.eArsiv:
        return AppColors.secondary;
      case ReceiptSourceType.ocr:
        return AppColors.warning;
    }
  }

  Color _badgeBg(ReceiptSourceType type) {
    switch (type) {
      case ReceiptSourceType.dynamicQr:
        return AppColors.primarySoft;
      case ReceiptSourceType.eArsiv:
        return AppColors.secondarySoft;
      case ReceiptSourceType.ocr:
        return AppColors.warningSoft;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final now = DateTime.now();
        final allFiltered = widget.store.searchReceipts(
          query: _query,
          sourceFilter: _sourceFilter,
        ).where((r) {
          if (_dateFilter == 1) {
            return r.timestamp.isAfter(now.subtract(const Duration(days: 7)));
          }
          if (_dateFilter == 2) {
            return r.timestamp.year == now.year && r.timestamp.month == now.month;
          }
          return true;
        }).toList();

        final monthTotal = widget.store.getTotalSpending(year: now.year, month: now.month);
        final activeWarranties = widget.store.warranties.where((w) => !w.isExpired).length;

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  children: [
                    // Özet Cüzdan Kartı
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryLight],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.22),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Bu Ayki Harcama',
                                      style: TextStyle(color: Colors.white70, fontSize: 12.5),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${monthTotal.toStringAsFixed(2)} ₺',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 25,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _StatPill(
                                label: 'Fiş',
                                value: '${widget.store.receipts.length}',
                              ),
                              const SizedBox(width: 8),
                              _StatPill(
                                label: 'Garanti',
                                value: '$activeWarranties',
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: AppColors.primary,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: widget.onQuickScan,
                                  icon: const Icon(Icons.qr_code_scanner, size: 18),
                                  label: const Text('Hızlı QR Tara', style: TextStyle(fontWeight: FontWeight.w700)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: const BorderSide(color: Colors.white54),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: () {
                                    final csv = widget.store.exportReceiptsCsv();
                                    Clipboard.setData(ClipboardData(text: csv));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Excel/CSV özeti panoya kopyalandı'),
                                        backgroundColor: AppColors.primary,
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.download_outlined, size: 18),
                                  label: const Text('CSV Aktar', style: TextStyle(fontWeight: FontWeight.w700)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Arama Kutusu
                    TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Ürün, mağaza veya fiş no ara...',
                        prefixIcon: const Icon(Icons.search, color: AppColors.muted),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        fillColor: AppColors.surface,
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                    const SizedBox(height: 10),
                    // Tarih & Kaynak Filtreleri
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _DateChip(
                            label: 'Tümü',
                            selected: _dateFilter == 0,
                            onTap: () => setState(() => _dateFilter = 0),
                          ),
                          const SizedBox(width: 6),
                          _DateChip(
                            label: 'Son 7 Gün',
                            selected: _dateFilter == 1,
                            onTap: () => setState(() => _dateFilter = 1),
                          ),
                          const SizedBox(width: 6),
                          _DateChip(
                            label: 'Bu Ay',
                            selected: _dateFilter == 2,
                            onTap: () => setState(() => _dateFilter = 2),
                          ),
                          const SizedBox(width: 10),
                          ...ReceiptSourceType.values.map((t) => Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilterChip(
                                  label: Text(t.label, style: const TextStyle(fontSize: 12)),
                                  selected: _sourceFilter == t,
                                  onSelected: (_) => setState(
                                    () => _sourceFilter = _sourceFilter == t ? null : t,
                                  ),
                                ),
                              )),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (allFiltered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.receipt_long_outlined, size: 56, color: Colors.grey.shade400),
                      const SizedBox(height: 10),
                      const Text(
                        'Eşleşen fiş bulunamadı',
                        style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverList.separated(
                  itemCount: allFiltered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final r = allFiltered[index];
                    final dateStr = DateFormat('dd MMM yyyy • HH:mm').format(r.timestamp);
                    final color = _badgeColor(r.sourceType);
                    final bg = _badgeBg(r.sourceType);
                    final previewItems = r.items.take(2).map((e) => e.name).join(', ');

                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ReceiptDetailScreen(receipt: r, store: widget.store),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: bg,
                                child: Text(
                                  r.merchant.isNotEmpty ? r.merchant[0].toUpperCase() : 'F',
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 17,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.merchant,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      dateStr,
                                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                                    ),
                                    if (previewItems.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        previewItems,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: bg,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            r.sourceType.label,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: color,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Icon(Icons.offline_pin, size: 14, color: AppColors.primary),
                                        const SizedBox(width: 3),
                                        const Text(
                                          'Çevrimdışı',
                                          style: TextStyle(fontSize: 11, color: AppColors.primary),
                                        ),
                                        if (r.submittedToAccounting) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.secondarySoft,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              r.expenseType ?? 'Muhasebe',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.secondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${r.total.toStringAsFixed(2)} ₺',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${r.items.length} kalem',
                                    style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  const _StatPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
          ),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _DateChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class ReceiptDetailScreen extends StatelessWidget {
  final Receipt receipt;
  final WalletStore store;

  const ReceiptDetailScreen({
    super.key,
    required this.receipt,
    required this.store,
  });

  void _copyReceiptSummary(BuildContext context) {
    final buffer = StringBuffer()
      ..writeln('${receipt.merchant} (${receipt.receiptId})')
      ..writeln('Tarih: ${DateFormat('dd.MM.yyyy HH:mm').format(receipt.timestamp)}')
      ..writeln('---');
    for (final it in receipt.items) {
      buffer.writeln('${it.name} x${it.qty} = ${it.lineTotal.toStringAsFixed(2)} TL');
    }
    buffer
      ..writeln('---')
      ..writeln('KDV: ${receipt.taxTotal.toStringAsFixed(2)} TL')
      ..writeln('TOPLAM: ${receipt.total.toStringAsFixed(2)} TL');

    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Fiş özeti panoya kopyalandı')),
    );
  }

  Future<void> _submitCorporate(BuildContext context) async {
    const types = ['Yemek', 'Ulaşım', 'Ofis', 'Diğer'];
    final chosen = await showModalBottomSheet<String>(
      context: context,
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
              'Muhasebeye İlet (Kurumsal Harcama)',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Masraf kategorisini seçin, fiş tek tıkla muhasebe departmanına iletilsin.',
              style: TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            const SizedBox(height: 12),
            ...types.map(
              (t) => ListTile(
                leading: const Icon(Icons.business_center_outlined, color: AppColors.secondary),
                title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.of(ctx).pop(t),
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen != null) {
      await store.submitToAccounting(receipt.receiptId, chosen);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Fiş "$chosen" masrafı olarak muhasebeye iletildi.'),
            backgroundColor: AppColors.secondary,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('dd MMMM yyyy, HH:mm').format(receipt.timestamp);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final current = store.findReceiptById(receipt.receiptId) ?? receipt;
        final linkedWarranties = store.warrantiesForReceipt(current.receiptId);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Dijital Fiş Detayı', style: TextStyle(fontWeight: FontWeight.w700)),
            actions: [
              IconButton(
                icon: const Icon(Icons.copy_outlined),
                tooltip: 'Fiş Özeti Kopyala',
                onPressed: () => _copyReceiptSummary(context),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                tooltip: 'Fişi Sil',
                onPressed: () async {
                  await store.deleteReceipt(current.receiptId);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const CircleAvatar(
                        radius: 26,
                        backgroundColor: AppColors.primarySoft,
                        child: Icon(Icons.verified, color: AppColors.primary, size: 28),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        current.merchant,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(dateStr, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          Chip(
                            label: Text(current.receiptId, style: const TextStyle(fontSize: 12)),
                            visualDensity: VisualDensity.compact,
                          ),
                          Chip(
                            label: Text(current.sourceType.label, style: const TextStyle(fontSize: 12)),
                            backgroundColor: AppColors.primarySoft,
                            visualDensity: VisualDensity.compact,
                          ),
                          if (current.submittedToAccounting)
                            Chip(
                              label: Text(
                                'Muhasebe: ${current.expenseType ?? "İletildi"}',
                                style: const TextStyle(fontSize: 12, color: AppColors.secondary),
                              ),
                              backgroundColor: AppColors.secondarySoft,
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                      if (current.branchCode != null || current.ettn != null) ...[
                        const Divider(height: 24),
                        if (current.branchCode != null)
                          _MetaRow(label: 'Şube / VKN Kodu', value: current.branchCode!),
                        if (current.ettn != null)
                          _MetaRow(label: 'GİB ETTN', value: current.ettn!),
                      ],
                      const Divider(height: 24),
                      ...current.items.map(
                        (item) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    Text(
                                      '${item.qty % 1 == 0 ? item.qty.toInt() : item.qty} x ${item.unitPrice.toStringAsFixed(2)} ₺ • KDV %${item.vatRate.toInt()} • ${item.category}',
                                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '${item.lineTotal.toStringAsFixed(2)} ₺',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 24),
                      _MetaRow(
                        label: 'Toplam KDV',
                        value: '${current.taxTotal.toStringAsFixed(2)} ₺',
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'GENEL TOPLAM',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          Text(
                            '${current.total.toStringAsFixed(2)} ₺',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 22,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (linkedWarranties.isNotEmpty) ...[
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Bağlı Garanti & İade Süreleri',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                        const SizedBox(height: 8),
                        ...linkedWarranties.map(
                          (w) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.verified_user, color: AppColors.primary),
                            title: Text(w.itemName, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              'Kalan Garanti: ${w.daysRemaining} gün${w.canReturn ? " • İade: ${w.returnDaysRemaining} gün" : ""}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: current.submittedToAccounting ? null : () => _submitCorporate(context),
                icon: Icon(current.submittedToAccounting ? Icons.check : Icons.send),
                label: Text(
                  current.submittedToAccounting
                      ? 'Muhasebeye İletildi (${current.expenseType})'
                      : 'Muhasebeye İlet (Kurumsal)',
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;
  const _MetaRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}
