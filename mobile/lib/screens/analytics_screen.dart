import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/wallet_store.dart';
import '../theme/app_theme.dart';

class AnalyticsScreen extends StatefulWidget {
  final WalletStore store;
  const AnalyticsScreen({super.key, required this.store});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  String _itemQuery = 'Süt';
  bool _onlyThisMonth = true;

  IconData _categoryIcon(String cat) {
    switch (cat) {
      case 'Elektronik':
        return Icons.devices_other;
      case 'Gıda':
        return Icons.shopping_basket;
      case 'Temizlik':
        return Icons.cleaning_services;
      case 'Giyim':
        return Icons.checkroom;
      default:
        return Icons.category;
    }
  }

  Color _categoryColor(String cat) {
    switch (cat) {
      case 'Elektronik':
        return AppColors.secondary;
      case 'Gıda':
        return AppColors.primary;
      case 'Temizlik':
        return AppColors.warning;
      case 'Giyim':
        return const Color(0xFF7C3AED);
      default:
        return AppColors.muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final now = DateTime.now();
        final totalSpent = _onlyThisMonth
            ? widget.store.getTotalSpending(year: now.year, month: now.month)
            : widget.store.getTotalSpending();
        final categories = _onlyThisMonth
            ? widget.store.getCategorySpending(year: now.year, month: now.month)
            : widget.store.getCategorySpending();

        final sortedCats = categories.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final totalCatSum = sortedCats.fold(0.0, (s, e) => s + e.value);

        final pricePoints = widget.store.getPriceHistory(_itemQuery);
        double? minPrice;
        double? maxPrice;
        if (pricePoints.isNotEmpty) {
          minPrice = pricePoints.map((e) => e.unitPrice).reduce((a, b) => a < b ? a : b);
          maxPrice = pricePoints.map((e) => e.unitPrice).reduce((a, b) => a > b ? a : b);
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                ChoiceChip(
                  label: Text(DateFormat('MMMM yyyy').format(now)),
                  selected: _onlyThisMonth,
                  onSelected: (_) => setState(() => _onlyThisMonth = true),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Tüm Zamanlar'),
                  selected: !_onlyThisMonth,
                  onSelected: (_) => setState(() => _onlyThisMonth = false),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _onlyThisMonth ? 'Aylık Toplam Harcama' : 'Tüm Zamanlar Harcama',
                      style: const TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${totalSpent.toStringAsFixed(2)} ₺',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (totalCatSum > 0) ...[
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: SizedBox(
                          height: 10,
                          child: Row(
                            children: sortedCats.map((entry) {
                              final flex = ((entry.value / totalCatSum) * 1000).round().clamp(1, 1000);
                              return Expanded(
                                flex: flex,
                                child: Container(
                                  margin: const EdgeInsets.only(right: 1.5),
                                  color: _categoryColor(entry.key),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Kategori Bazlı Dağılım',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: sortedCats.isEmpty
                    ? const Text('Henüz kategori verisi yok.', style: TextStyle(color: AppColors.muted))
                    : Column(
                        children: sortedCats.map((entry) {
                          final ratio = totalCatSum > 0
                              ? (entry.value / totalCatSum).clamp(0.0, 1.0)
                              : 0.0;
                          final pct = (ratio * 100).toStringAsFixed(0);
                          final color = _categoryColor(entry.key);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Icon(_categoryIcon(entry.key), size: 18, color: color),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(entry.key,
                                          style: const TextStyle(fontWeight: FontWeight.w600)),
                                    ),
                                    Text(
                                      '${entry.value.toStringAsFixed(2)} ₺ (%$pct)',
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 8,
                                  backgroundColor: AppColors.border,
                                  color: color,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Marketler Arası Fiyat Karşılaştırma',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            TextFormField(
              initialValue: _itemQuery,
              decoration: const InputDecoration(
                hintText: 'Ürün ara (örn: Süt, Kahve, Kulaklık)...',
                prefixIcon: Icon(Icons.trending_up),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _itemQuery = v),
            ),
            if (minPrice != null && maxPrice != null && maxPrice > minPrice) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.savings_outlined, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Bu üründe en uygun markette birim başına ${(maxPrice - minPrice).toStringAsFixed(2)} ₺ tasarruf fırsatı var.',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (pricePoints.isEmpty)
              const Text('Eşleşen ürün fiyat kaydı bulunamadı.',
                  style: TextStyle(color: AppColors.muted))
            else
              ...pricePoints.map((p) {
                final isCheapest = minPrice != null && p.unitPrice == minPrice && pricePoints.length > 1;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isCheapest ? AppColors.primarySoft : AppColors.background,
                        child: Icon(
                          Icons.storefront,
                          color: isCheapest ? AppColors.primary : AppColors.muted,
                          size: 20,
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(p.itemName,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                          if (isCheapest)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'En Uygun',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      subtitle: Text(
                        '${p.merchant} • ${DateFormat('dd.MM.yyyy').format(p.timestamp)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Text(
                        '${p.unitPrice.toStringAsFixed(2)} ₺',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: isCheapest ? AppColors.primary : AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}
