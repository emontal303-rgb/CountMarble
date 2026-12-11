import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/math/marble_calculator.dart';
import '../../../core/repositories/erp_repository.dart';
import '../../../core/security/rbac_service.dart';
import '../../../core/services/invoice_pdf_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/number_formatter.dart';
import '../invoice_controller.dart';

class DesktopInvoiceView extends ConsumerStatefulWidget {
  const DesktopInvoiceView({super.key});

  @override
  ConsumerState<DesktopInvoiceView> createState() => _DesktopInvoiceViewState();
}

class _DesktopInvoiceViewState extends ConsumerState<DesktopInvoiceView> {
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
    final rbac = ref.watch(rbacProvider);
    final erp = ref.watch(erpRepositoryProvider);
    final res = draft.blocksResult;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Main Left Area: Customer Info + Statement Table + Blocks Calculator
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Customer & Category & Live USD Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text('القسم:', style: TextStyle(fontWeight: FontWeight.bold)),
                            ...MarbleCategory.values.map((cat) => ChoiceChip(
                                  label: Text(cat.labelAr),
                                  selected: draft.selectedCategory == cat,
                                  onSelected: (_) => ctrl.update(draft.copyWith(selectedCategory: cat)),
                                )),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextField(
                                decoration: const InputDecoration(
                                  labelText: 'اسم العميل (يظهر في الفاتورة)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                onChanged: (v) => ctrl.update(draft.copyWith(customerName: v)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'هاتف العميل',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                onChanged: (v) => ctrl.update(draft.copyWith(customerPhone: v)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'المدفوع (ج.م)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                onChanged: (v) => ctrl.update(draft.copyWith(paidAmount: double.tryParse(v) ?? 0)),
                              ),
                            ),
                          ],
                        ),
                        if (rbac.canViewSupplierName) ...[
                          const SizedBox(height: 10),
                          TextField(
                            decoration: const InputDecoration(
                              labelText: 'اسم المورد (داخلي — لا يظهر للعميل)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (v) => ctrl.update(draft.copyWith(supplierName: v)),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _usdCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(
                                  labelText: draft.isLiveUsdRate
                                      ? 'سعر الصرف لايف (مباشر: ${draft.usdRate} ج.م — قابل للتعديل)'
                                      : 'سعر الصرف للدولار (ج.م — قابل للتعديل)',
                                  border: const OutlineInputBorder(),
                                  isDense: true,
                                  suffixIcon: draft.isLiveUsdRate
                                      ? const Icon(Icons.check_circle, color: Colors.green, size: 20)
                                      : null,
                                ),
                                onChanged: (v) => ctrl.update(draft.copyWith(
                                  usdRate: double.tryParse(v) ?? draft.usdRate,
                                  isLiveUsdRate: false,
                                )),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonalIcon(
                              onPressed: draft.isFetchingUsdRate ? null : ctrl.refreshLiveUsdRate,
                              icon: draft.isFetchingUsdRate
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Icon(Icons.currency_exchange_rounded, size: 18),
                              label: const Text('تحديث السعر لايف'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Statement Table (العدد | الصنف واللون | المقاس [الطول / العرض / المساحة / السمك] | ملاحظات | الحساب الإجمالي)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.receipt_long_rounded, color: AppTheme.royalGold),
                                SizedBox(width: 8),
                                Text('بيان الفاتورة (المقاسات والحساب)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              ],
                            ),
                            FilledButton.icon(
                              onPressed: ctrl.addLine,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('إضافة سطر'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Grouped Header matching the paper invoice
                        Container(
                          decoration: BoxDecoration(
                            color: AppTheme.royalNavy,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  _hdrCell('العدد', flex: 1),
                                  _hdrCell('الصنف واللون', flex: 3),
                                  Expanded(
                                    flex: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      decoration: BoxDecoration(
                                        border: Border.symmetric(
                                          vertical: BorderSide(color: AppTheme.royalGold.withValues(alpha: 0.4)),
                                        ),
                                      ),
                                      child: const Center(
                                        child: Text('المقاس', style: TextStyle(color: AppTheme.royalGoldSoft, fontWeight: FontWeight.bold, fontSize: 12)),
                                      ),
                                    ),
                                  ),
                                  _hdrCell('ملاحظات', flex: 2),
                                  _hdrCell('الحساب الإجمالي', flex: 2),
                                  const SizedBox(width: 40),
                                ],
                              ),
                              Container(
                                color: AppTheme.royalNavySurface,
                                child: Row(
                                  children: [
                                    _subHdrCell('', flex: 1),
                                    _subHdrCell('', flex: 3),
                                    _subHdrCell('الطول', flex: 1),
                                    _subHdrCell('العرض', flex: 1),
                                    _subHdrCell('المساحة', flex: 1),
                                    _subHdrCell('السمك', flex: 1),
                                    _subHdrCell('', flex: 2),
                                    _subHdrCell('جنيه', flex: 2),
                                    const SizedBox(width: 40),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Editable Line Rows
                        ...List.generate(draft.lines.length, (i) {
                          final line = draft.lines[i];
                          return Container(
                            key: ValueKey(line.id),
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                            decoration: BoxDecoration(
                              border: Border(
                                left: BorderSide(color: Theme.of(context).dividerColor),
                                right: BorderSide(color: Theme.of(context).dividerColor),
                                bottom: BorderSide(color: Theme.of(context).dividerColor),
                              ),
                            ),
                            child: Row(
                              children: [
                                _cellField(
                                  flex: 1,
                                  initial: _fmtNum(line.quantity),
                                  isNum: true,
                                  onChanged: (v) => ctrl.updateLine(
                                    i,
                                    line.copyWith(quantity: double.tryParse(v) ?? 0),
                                    recalcArea: true,
                                  ),
                                ),
                                _cellField(
                                  flex: 3,
                                  initial: line.itemName,
                                  hint: 'سفرة / بوفيه...',
                                  onChanged: (v) => ctrl.updateLine(i, line.copyWith(itemName: v)),
                                ),
                                _cellField(
                                  flex: 1,
                                  initial: _fmtNum(line.lengthCm),
                                  isNum: true,
                                  onChanged: (v) => ctrl.updateLine(
                                    i,
                                    line.copyWith(lengthCm: double.tryParse(v) ?? 0),
                                    recalcArea: true,
                                  ),
                                ),
                                _cellField(
                                  flex: 1,
                                  initial: _fmtNum(line.widthCm),
                                  isNum: true,
                                  onChanged: (v) => ctrl.updateLine(
                                    i,
                                    line.copyWith(widthCm: double.tryParse(v) ?? 0),
                                    recalcArea: true,
                                  ),
                                ),
                                _cellField(
                                  flex: 1,
                                  keySuffix: 'area_${line.areaM2}',
                                  initial: _fmtNum(line.areaM2),
                                  isNum: true,
                                  onChanged: (v) => ctrl.updateLine(
                                    i,
                                    line.copyWith(areaM2: double.tryParse(v.replaceAll(',', '')) ?? 0),
                                  ),
                                ),
                                _cellField(
                                  flex: 1,
                                  initial: line.thickness,
                                  hint: '2 سم',
                                  onChanged: (v) => ctrl.updateLine(i, line.copyWith(thickness: v)),
                                ),
                                _cellField(
                                  flex: 2,
                                  initial: line.notes,
                                  hint: 'فانتازيا...',
                                  onChanged: (v) => ctrl.updateLine(i, line.copyWith(notes: v)),
                                ),
                                _cellField(
                                  flex: 2,
                                  initial: _fmtNum(line.lineTotal),
                                  isNum: true,
                                  onChanged: (v) => ctrl.updateLine(
                                    i,
                                    line.copyWith(lineTotal: double.tryParse(v) ?? 0),
                                  ),
                                ),
                                SizedBox(
                                  width: 40,
                                  child: IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                    tooltip: 'حذف السطر',
                                    onPressed: () => ctrl.removeLine(i),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Collapsible Blocks & Live USD Rate Calculator
                Card(
                  child: ExpansionTile(
                    initiallyExpanded: false,
                    leading: const Icon(Icons.currency_exchange_rounded, color: AppTheme.royalGold),
                    title: Text('حاسبة البلوكات وسعر الدولار لايف (${draft.usdRate} ج.م)', style: const TextStyle(fontWeight: FontWeight.bold)),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                SizedBox(width: 180, child: _numField('الوزن (طن)', '', (v) => ctrl.update(draft.copyWith(weightTons: double.tryParse(v) ?? 0)))),
                                SizedBox(width: 180, child: _numField('سعر الطن بالدولار (\$)', '', (v) => ctrl.update(draft.copyWith(tonPriceUsd: double.tryParse(v) ?? 0)))),
                                SizedBox(width: 180, child: _numField('النقل / التخليص (ج.م)', '', (v) => ctrl.update(draft.copyWith(transportEgp: double.tryParse(v) ?? 0)))),
                                SizedBox(width: 180, child: _numField('سعر البيع للمتر المربع (ج.م)', '', (v) => ctrl.update(draft.copyWith(sellPriceM2: double.tryParse(v) ?? 0)))),
                                SizedBox(width: 180, child: _numField('مصروفات أخرى (ج.م)', '', (v) => ctrl.update(draft.copyWith(otherExpensesEgp: double.tryParse(v) ?? 0)))),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),

          // Right Summary Panel: Totals + Save + Print PDF / Excel / WhatsApp
          Expanded(
            flex: 2,
            child: Card(
              color: AppTheme.royalNavy,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('ملخص الفاتورة والحساب', style: TextStyle(color: AppTheme.royalGoldSoft, fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 14),
                    _sumRow('إجمالي المساحة', '${AppNum.fmt(draft.linesTotalArea)} م²'),
                    _sumRow('السعر الإجمالي', '${AppNum.fmt(draft.effectiveTotalAmount)} ج.م', highlight: true),
                    _sumRow('المدفوع', '${AppNum.fmt(draft.paidAmount)} ج.م'),
                    _sumRow('الباقي', '${AppNum.fmt(draft.remainingAmount)} ج.م', highlight: true),
                    if (res.netSalesEgp > 0) ...[
                      const Divider(color: Colors.white24, height: 22),
                      _sumRow('المتر المكعب للبلوك', '${AppNum.fmt(res.cubicMeters)} م³'),
                      if (rbac.canViewCostPrice) _sumRow('إجمالي التكلفة', '${AppNum.fmt(res.totalCostEgp)} ج.م'),
                      if (rbac.canViewProfit) _sumRow('صافي الربح', '${AppNum.fmt(res.netProfitEgp)} ج.م', highlight: true),
                    ],
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: AppTheme.royalGold, foregroundColor: AppTheme.royalNavy),
                      onPressed: () async {
                        final no = await ctrl.saveInvoiceOfflineFirst();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حفظ الفاتورة ($no) وجاري المزامنة اللحظية')));
                        }
                      },
                      icon: const Icon(Icons.save_rounded),
                      label: const Text('حفظ الفاتورة ومزامنتها'),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => InvoicePdfService.printInvoice(_toPrintable(draft, res, erp)),
                          icon: const Icon(Icons.print, color: Colors.white),
                          label: const Text('طباعة / PDF', style: TextStyle(color: Colors.white)),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => InvoicePdfService.exportToExcelAndShare(_toPrintable(draft, res, erp)),
                          icon: const Icon(Icons.table_chart, color: Colors.white),
                          label: const Text('Excel', style: TextStyle(color: Colors.white)),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => InvoicePdfService.shareViaWhatsApp(_toPrintable(draft, res, erp)),
                          icon: const Icon(Icons.chat, color: Colors.greenAccent),
                          label: const Text('واتساب', style: TextStyle(color: Colors.greenAccent)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _fmtNum(double v) {
    if (v == 0) return '';
    return AppNum.fmt(v);
  }

  Widget _hdrCell(String text, {required int flex}) => Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Center(
            child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ),
      );

  Widget _subHdrCell(String text, {required int flex}) => Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Center(
            child: Text(text, style: const TextStyle(color: AppTheme.royalGoldSoft, fontWeight: FontWeight.bold, fontSize: 11)),
          ),
        ),
      );

  Widget _cellField({
    required int flex,
    required String initial,
    required ValueChanged<String> onChanged,
    bool isNum = false,
    String? hint,
    String? keySuffix,
  }) =>
      Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: TextFormField(
            key: keySuffix != null ? ValueKey(keySuffix) : null,
            initialValue: initial,
            textAlign: TextAlign.center,
            keyboardType: isNum ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: hint,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              border: const OutlineInputBorder(),
            ),
            onChanged: onChanged,
          ),
        ),
      );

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

  Widget _numField(String label, String hint, ValueChanged<String> onChanged) => TextField(
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
        onChanged: onChanged,
      );

  Widget _sumRow(String label, String val, {bool highlight = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(color: highlight ? AppTheme.royalGoldSoft : Colors.white70, fontSize: 13)),
            Text(val, style: TextStyle(color: highlight ? AppTheme.royalGoldSoft : Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
      );
}
