import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/wallet_store.dart';
import '../theme/app_theme.dart';
import 'receipt_list_screen.dart';

class WarrantyScreen extends StatelessWidget {
  final WalletStore store;
  const WarrantyScreen({super.key, required this.store});

  void _showAddDialog(BuildContext context) {
    final itemCtrl = TextEditingController();
    final merchantCtrl = TextEditingController();
    int months = 24;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Garanti Kaydı Ekle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: itemCtrl,
                decoration: const InputDecoration(labelText: 'Ürün Adı'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: merchantCtrl,
                decoration: const InputDecoration(labelText: 'Mağaza'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: months,
                decoration: const InputDecoration(labelText: 'Garanti Süresi'),
                items: const [
                  DropdownMenuItem(value: 12, child: Text('12 Ay (1 Yıl)')),
                  DropdownMenuItem(value: 24, child: Text('24 Ay (2 Yıl)')),
                  DropdownMenuItem(value: 36, child: Text('36 Ay (3 Yıl)')),
                ],
                onChanged: (v) => setState(() => months = v ?? 24),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () async {
                if (itemCtrl.text.trim().isEmpty) return;
                await store.addManualWarranty(
                  itemName: itemCtrl.text.trim(),
                  merchant: merchantCtrl.text.trim().isEmpty ? 'Mağaza' : merchantCtrl.text.trim(),
                  purchaseDate: DateTime.now(),
                  months: months,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final warranties = store.warranties;
        final activeCount = warranties.where((w) => !w.isExpired).length;
        final returnableCount = warranties.where((w) => w.canReturn).length;

        return Scaffold(
          body: warranties.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_user_outlined, size: 56, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      const Text(
                        'Henüz aktif garanti kaydı yok',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryBox(
                            title: 'Aktif Garanti',
                            value: '$activeCount',
                            color: AppColors.primary,
                            bg: AppColors.primarySoft,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SummaryBox(
                            title: 'İade Hakkı Açık',
                            value: '$returnableCount',
                            color: AppColors.secondary,
                            bg: AppColors.secondarySoft,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ...warranties.map((w) {
                      final endStr = DateFormat('dd.MM.yyyy').format(w.warrantyEndDate);
                      final buyStr = DateFormat('dd.MM.yyyy').format(w.purchaseDate);
                      final statusColor = w.isExpired
                          ? AppColors.danger
                          : (w.isExpiringSoon ? AppColors.warning : AppColors.primary);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: statusColor.withValues(alpha: 0.12),
                                      child: Icon(Icons.verified_user, color: statusColor, size: 20),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            w.itemName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                          Text(
                                            '${w.merchant} • Alım: $buyStr',
                                            style: const TextStyle(fontSize: 12, color: AppColors.muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.muted),
                                      onPressed: () => store.deleteWarranty(w.id),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                LinearProgressIndicator(
                                  value: w.progress,
                                  minHeight: 7,
                                  backgroundColor: AppColors.border,
                                  color: statusColor,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      w.isExpired
                                          ? 'Garanti süresi doldu'
                                          : 'Kalan: ${w.daysRemaining} gün ($endStr)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: statusColor,
                                      ),
                                    ),
                                    if (w.canReturn)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppColors.secondarySoft,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '14 Gün İade: ${w.returnDaysRemaining}g',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.secondary,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (store.findReceiptById(w.receiptId) != null) ...[
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton.icon(
                                      onPressed: () {
                                        final rec = store.findReceiptById(w.receiptId);
                                        if (rec == null) return;
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => ReceiptDetailScreen(
                                              receipt: rec,
                                              store: store,
                                            ),
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.receipt_long, size: 16),
                                      label: const Text('Bağlı Fişi Gör'),
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showAddDialog(context),
            icon: const Icon(Icons.add),
            label: const Text('Garanti Ekle'),
          ),
        );
      },
    );
  }
}

class _SummaryBox extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final Color bg;
  const _SummaryBox({
    required this.title,
    required this.value,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
