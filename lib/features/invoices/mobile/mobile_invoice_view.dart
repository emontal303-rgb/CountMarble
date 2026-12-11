import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/math/marble_calculator.dart';
import '../../../core/repositories/erp_repository.dart';
import '../../../core/services/invoice_pdf_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/number_formatter.dart';
import '../invoice_controller.dart';

/// Touch-first Mobile Invoice Screen (Android .apk & iPhone Web App)
class MobileInvoiceView extends ConsumerStatefulWidget {
  const MobileInvoiceView({super.key});

  @override
  ConsumerState<MobileInvoiceView> createState() => _MobileInvoiceViewState();
}

class _MobileInvoiceViewState extends ConsumerState<MobileInvoiceView> {
  late final TextEditingController _usdCtrl;

  @override
  void initState() {
    super.initState();
    _usdCtrl = TextEditingController(
      text: ref.read(invoiceControllerProvider).usdRate.toString(),
    );
  }

  @override
  void dispose() {
    _usdCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<double>(
      invoiceControllerProvider.select((s) => s.usdRate),
      (_, next) {
        final nextStr = next.toString();
        if (double.tryParse(_usdCtrl.text) != next) {
          _usdCtrl.text = nextStr;
        }
      },
    );
    final draft = ref.watch(invoiceControllerProvider);
    final ctrl = ref.read(invoiceControllerProvider.notifier);
    final erp = ref.watch(erpRepositoryProvider);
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

        // Customer & Payment Info
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(labelText: 'اسم العميل', border: OutlineInputBorder(), isDense: true),
                onChanged: (v) => ctrl.update(draft.copyWith(customerName: v)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'المدفوع (ج.م)', border: OutlineInputBorder(), isDense: true),
                onChanged: (v) => ctrl.update(draft.copyWith(paidAmount: double.tryParse(v) ?? 0)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _usdCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: draft.isLiveUsdRate
                ? 'سعر الصرف لايف (${draft.usdRate} ج.م — قابل للتعديل)'
                : 'سعر الصرف للدولار (${draft.usdRate} ج.م — قابل للتعديل)',
            border: const OutlineInputBorder(),
            isDense: true,
            suffixIcon: IconButton(
              icon: draft.isFetchingUsdRate
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh),
              onPressed: draft.isFetchingUsdRate ? null : ctrl.refreshLiveUsdRate,
            ),
          ),
          onChanged: (v) => ctrl.update(draft.copyWith(
            usdRate: double.tryParse(v) ?? draft.usdRate,
            isLiveUsdRate: false,
          )),
        ),
        const SizedBox(height: 12),

        // Statement Lines Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('بنود الفاتورة (البيان)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            FilledButton.icon(
              onPressed: ctrl.addLine,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('إضافة بند'),
            ),
          ],
        ),
        const SizedBox(height: 8),

        ...List.generate(draft.lines.length, (i) {
          final line = draft.lines[i];
          return Card(
            key: ValueKey(line.id),
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('بند #${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.royalGold)),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                        onPressed: () => ctrl.removeLine(i),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      SizedBox(
                        width: 72,
                        child: TextFormField(
                          initialValue: _fmtNum(line.quantity),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'العدد', border: OutlineInputBorder(), isDense: true),
                          onChanged: (v) => ctrl.updateLine(
                            i,
                            line.copyWith(quantity: double.tryParse(v) ?? 0),
                            recalcArea: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          initialValue: line.itemName,
                          decoration: const InputDecoration(labelText: 'الصنف واللون', border: OutlineInputBorder(), isDense: true),
                          onChanged: (v) => ctrl.updateLine(i, line.copyWith(itemName: v)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('المقاس', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: _fmtNum(line.lengthCm),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'الطول', border: OutlineInputBorder(), isDense: true),
                          onChanged: (v) => ctrl.updateLine(
                            i,
                            line.copyWith(lengthCm: double.tryParse(v) ?? 0),
                            recalcArea: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextFormField(
                          initialValue: _fmtNum(line.widthCm),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'العرض', border: OutlineInputBorder(), isDense: true),
                          onChanged: (v) => ctrl.updateLine(
                            i,
                            line.copyWith(widthCm: double.tryParse(v) ?? 0),
                            recalcArea: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextFormField(
                          key: ValueKey('m_area_${line.id}_${line.areaM2}'),
                          initialValue: _fmtNum(line.areaM2),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'المساحة', border: OutlineInputBorder(), isDense: true),
                          onChanged: (v) => ctrl.updateLine(i, line.copyWith(areaM2: double.tryParse(v.replaceAll(',', '')) ?? 0)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextFormField(
                          initialValue: line.thickness,
                          decoration: const InputDecoration(labelText: 'السمك', border: OutlineInputBorder(), isDense: true),
                          onChanged: (v) => ctrl.updateLine(i, line.copyWith(thickness: v)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: line.notes,
                          decoration: const InputDecoration(labelText: 'ملاحظات', border: OutlineInputBorder(), isDense: true),
                          onChanged: (v) => ctrl.updateLine(i, line.copyWith(notes: v)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          initialValue: _fmtNum(line.lineTotal),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'الحساب الإجمالي', border: OutlineInputBorder(), isDense: true),
                          onChanged: (v) => ctrl.updateLine(i, line.copyWith(lineTotal: double.tryParse(v) ?? 0)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),

        // Collapsible Blocks + Live USD Rate
        Card(
          child: ExpansionTile(
            title: Text('حاسبة البلوكات والدولار لايف (${draft.usdRate} ج.م)'),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
              child: Column(
              children: [
                TextField(
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الوزن (طن)', border: OutlineInputBorder()),
                  onChanged: (v) => ctrl.update(draft.copyWith(weightTons: double.tryParse(v) ?? 0)),
                ),
                    const SizedBox(height: 8),
                    TextField(
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'سعر الطن بالدولار (\$)', border: OutlineInputBorder()),
                      onChanged: (v) => ctrl.update(draft.copyWith(tonPriceUsd: double.tryParse(v) ?? 0)),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'النقل / التخليص (ج.م)', border: OutlineInputBorder()),
                      onChanged: (v) => ctrl.update(draft.copyWith(transportEgp: double.tryParse(v) ?? 0)),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'سعر البيع للمتر المربع (ج.م)', border: OutlineInputBorder()),
                      onChanged: (v) => ctrl.update(draft.copyWith(sellPriceM2: double.tryParse(v) ?? 0)),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'مصروفات أخرى (ج.م)', border: OutlineInputBorder()),
                      onChanged: (v) => ctrl.update(draft.copyWith(otherExpensesEgp: double.tryParse(v) ?? 0)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Totals Card
        Card(
          color: AppTheme.royalNavy,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Text(
                  'السعر الإجمالي: ${AppNum.fmt(draft.effectiveTotalAmount)} ج.م',
                  style: const TextStyle(color: AppTheme.royalGoldSoft, fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 6),
                Text(
                  'المدفوع: ${AppNum.fmt(draft.paidAmount)} ج.م  |  الباقي: ${AppNum.fmt(draft.remainingAmount)} ج.م',
                  style: const TextStyle(color: Colors.white),
                ),
                if (res.netSalesEgp > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    'البلوك: ${AppNum.fmt(res.cubicMeters)} م³ | ${AppNum.fmt(res.squareMeters)} م² | الربح: ${AppNum.fmt(res.netProfitEgp)} ج.م',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () async {
                  final no = await ctrl.saveInvoiceOfflineFirst();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حفظ الفاتورة ($no) وتسميعها على الكمبيوتر')));
                  }
                },
                icon: const Icon(Icons.save_rounded),
                label: const Text('حفظ وإرسال'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => InvoicePdfService.printInvoice(_toPrintable(draft, res, erp)),
              icon: const Icon(Icons.print),
              label: const Text('PDF'),
            ),
          ],
        ),
      ],
    );
  }

  String _fmtNum(double v) {
    if (v == 0) return '';
    return AppNum.fmt(v);
  }

  PrintableInvoiceData _toPrintable(InvoiceDraftState d, BlocksCalcResult r, ErpDataState erp) {
    final activeLines = d.lines
        .where((l) => l.itemName.trim().isNotEmpty || l.lineTotal > 0 || l.areaM2 > 0)
        .map((l) => PrintableLine(
              quantity: l.quantity,
              description: l.itemName.trim(),
              categoryLabel: d.selectedCategory.labelAr,
              lengthCm: l.lengthCm,
              widthCm: l.widthCm,
              squareMeters: l.areaM2,
              thickness: l.thickness,
              notes: l.notes,
              lineTotal: l.lineTotal,
            ))
        .toList();

    if (activeLines.isEmpty && r.netSalesEgp > 0) {
      activeLines.add(PrintableLine(
        quantity: 1,
        description: 'رخام ${d.selectedCategory.labelAr}',
        categoryLabel: d.selectedCategory.labelAr,
        squareMeters: r.squareMeters,
        unitPrice: d.sellPriceM2,
        lineTotal: r.netSalesEgp,
      ));
    }

    return PrintableInvoiceData(
      invoiceNo: 'CM-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      companyName: erp.companyName,
      headerText: erp.invoiceHeader,
      footerText: erp.invoiceFooter,
      customerName: d.customerName.isEmpty ? 'عميل نقدي' : d.customerName,
      customerPhone: d.customerPhone,
      issuedAt: DateTime.now(),
      templateId: erp.invoiceTemplateId,
      previousBalance: 0,
      totalAmount: d.effectiveTotalAmount,
      paidAmount: d.paidAmount,
      lines: activeLines,
    );
  }
}
