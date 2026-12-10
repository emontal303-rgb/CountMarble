import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/math/marble_calculator.dart';
import '../../../core/theme/app_theme.dart';
import '../invoice_controller.dart';

/// Touch-first Mobile Invoice Screen (Android .apk & iPhone Web App)
class MobileInvoiceView extends ConsumerWidget {
  const MobileInvoiceView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(invoiceControllerProvider);
    final ctrl = ref.read(invoiceControllerProvider.notifier);
    final res = draft.blocksResult;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: MarbleCategory.values.map((cat) {
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  label: Text(cat.labelAr),
                  selected: draft.selectedCategory == cat,
                  onSelected: (_) => ctrl.update(draft.copyWith(selectedCategory: cat)),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'سعر الدولار (${draft.usdRate} ج.م)',
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(icon: const Icon(Icons.refresh), onPressed: ctrl.refreshLiveUsdRate),
          ),
          onChanged: (v) => ctrl.update(draft.copyWith(usdRate: double.tryParse(v) ?? draft.usdRate)),
        ),
        const SizedBox(height: 10),
        TextField(
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'الوزن (طن)', border: OutlineInputBorder()),
          onChanged: (v) => ctrl.update(draft.copyWith(weightTons: double.tryParse(v) ?? 0)),
        ),
        const SizedBox(height: 10),
        TextField(
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'سعر الطن بالدولار (\$)', border: OutlineInputBorder()),
          onChanged: (v) => ctrl.update(draft.copyWith(tonPriceUsd: double.tryParse(v) ?? 0)),
        ),
        const SizedBox(height: 10),
        TextField(
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'النقل / التخليص (ج.م)', border: OutlineInputBorder()),
          onChanged: (v) => ctrl.update(draft.copyWith(transportEgp: double.tryParse(v) ?? 0)),
        ),
        const SizedBox(height: 10),
        TextField(
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'سعر البيع للمتر المربع (ج.م)', border: OutlineInputBorder()),
          onChanged: (v) => ctrl.update(draft.copyWith(sellPriceM2: double.tryParse(v) ?? 0)),
        ),
        const SizedBox(height: 10),
        TextField(
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'مصروفات أخرى (ج.م)', border: OutlineInputBorder()),
          onChanged: (v) => ctrl.update(draft.copyWith(otherExpensesEgp: double.tryParse(v) ?? 0)),
        ),
        const SizedBox(height: 14),
        Card(
          color: AppTheme.royalNavy,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Text('المتر المكعب: ${res.cubicMeters} م³  |  المتر المربع: ${res.squareMeters} م²',
                    style: const TextStyle(color: Colors.white)),
                const SizedBox(height: 6),
                Text('صافي البيع: ${res.netSalesEgp} ج.م  |  الربح: ${res.netProfitEgp} ج.م',
                    style: const TextStyle(color: AppTheme.royalGoldSoft, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () async {
            final no = await ctrl.saveInvoiceOfflineFirst();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حفظ الفاتورة ($no) وتسميعها على الكمبيوتر')));
            }
          },
          icon: const Icon(Icons.save_rounded),
          label: const Text('حفظ وإرسال لحظي للكمبيوتر'),
        ),
      ],
    );
  }
}
