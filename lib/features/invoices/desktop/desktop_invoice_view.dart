import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/math/marble_calculator.dart';
import '../../../core/security/rbac_service.dart';
import '../../../core/services/invoice_pdf_service.dart';
import '../../../core/theme/app_theme.dart';
import '../invoice_controller.dart';

class DesktopInvoiceView extends ConsumerWidget {
  const DesktopInvoiceView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(invoiceControllerProvider);
    final ctrl = ref.read(invoiceControllerProvider.notifier);
    final rbac = ref.watch(rbacProvider);
    final res = draft.blocksResult;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Form: Category + 5 Blocks Inputs + Customer/Internal Supplier
          Expanded(
            flex: 3,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('اختر قسم حساب الرخام', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      children: MarbleCategory.values.map((cat) {
                        return ChoiceChip(
                          label: Text(cat.labelAr),
                          selected: draft.selectedCategory == cat,
                          onSelected: (_) => ctrl.update(draft.copyWith(selectedCategory: cat)),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: _numField('سعر الدولار لايف (قابل للتعديل)', draft.usdRate.toString(),
                              (v) => ctrl.update(draft.copyWith(usdRate: double.tryParse(v) ?? draft.usdRate))),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'تحديث سعر الدولار لايف',
                          onPressed: ctrl.refreshLiveUsdRate,
                          icon: const Icon(Icons.currency_exchange_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (draft.selectedCategory == MarbleCategory.blocks) ...[
                      Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          SizedBox(width: 200, child: _numField('الوزن (طن)', '', (v) => ctrl.update(draft.copyWith(weightTons: double.tryParse(v) ?? 0)))),
                          SizedBox(width: 200, child: _numField('سعر الطن بالدولار (\$)', '', (v) => ctrl.update(draft.copyWith(tonPriceUsd: double.tryParse(v) ?? 0)))),
                          SizedBox(width: 200, child: _numField('النقل / التخليص (ج.م)', '', (v) => ctrl.update(draft.copyWith(transportEgp: double.tryParse(v) ?? 0)))),
                          SizedBox(width: 200, child: _numField('سعر البيع للمتر المربع (ج.م)', '', (v) => ctrl.update(draft.copyWith(sellPriceM2: double.tryParse(v) ?? 0)))),
                          SizedBox(width: 200, child: _numField('مصروفات أخرى (ج.م)', '', (v) => ctrl.update(draft.copyWith(otherExpensesEgp: double.tryParse(v) ?? 0)))),
                        ],
                      ),
                    ] else
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text('محرك المعادلات المرن جاهز لإضافة معادلات هذا القسم من إعدادات المعادلات.'),
                      ),
                    const Divider(height: 30),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            decoration: const InputDecoration(labelText: 'اسم العميل (يظهر في الفاتورة)', border: OutlineInputBorder()),
                            onChanged: (v) => ctrl.update(draft.copyWith(customerName: v)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (rbac.canViewSupplierName)
                          Expanded(
                            child: TextField(
                              decoration: const InputDecoration(labelText: 'اسم المورد (داخلي — لا يظهر للعميل)', border: OutlineInputBorder()),
                              onChanged: (v) => ctrl.update(draft.copyWith(supplierName: v)),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 20),
          // Right Summary: Live Calculation Outputs + Print / PDF / Excel / WhatsApp
          Expanded(
            flex: 2,
            child: Card(
              color: AppTheme.royalNavy,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('ملخص الحسبة الفورية للبلوك', style: TextStyle(color: AppTheme.royalGoldSoft, fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 14),
                    _sumRow('المتر المكعب (الوزن ÷ 3)', '${res.cubicMeters} م³'),
                    _sumRow('المتر المربع (× 48)', '${res.squareMeters} م²'),
                    if (rbac.canViewCostPrice) _sumRow('السعر صافي إلى مصر', '${res.netToEgyptEgp} ج.م'),
                    if (rbac.canViewCostPrice) _sumRow('إجمالي التكلفة', '${res.totalCostEgp} ج.م'),
                    if (rbac.canViewSellPrice) _sumRow('صافي البيع', '${res.netSalesEgp} ج.م', highlight: true),
                    if (rbac.canViewProfit) _sumRow('صافي الربح', '${res.netProfitEgp} ج.م', highlight: true),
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
                          onPressed: () => InvoicePdfService.printInvoice(_toPrintable(draft, res)),
                          icon: const Icon(Icons.print, color: Colors.white),
                          label: const Text('طباعة / PDF', style: TextStyle(color: Colors.white)),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => InvoicePdfService.exportToExcelAndShare(_toPrintable(draft, res)),
                          icon: const Icon(Icons.table_chart, color: Colors.white),
                          label: const Text('Excel', style: TextStyle(color: Colors.white)),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => InvoicePdfService.shareViaWhatsApp(_toPrintable(draft, res)),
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

  PrintableInvoiceData _toPrintable(InvoiceDraftState d, BlocksCalcResult r) => PrintableInvoiceData(
        invoiceNo: 'CM-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
        companyName: 'CountMarble',
        headerText: 'توريد وتصنيع الرخام والجرانيت',
        footerText: 'شكراً لتعاملكم معنا',
        customerName: d.customerName.isEmpty ? 'عميل نقدي' : d.customerName,
        customerPhone: d.customerPhone,
        issuedAt: DateTime.now(),
        templateId: 1,
        previousBalance: 0,
        totalAmount: r.netSalesEgp,
        paidAmount: d.paidAmount,
        lines: [
          PrintableLine(
            description: 'رخام ${d.selectedCategory.labelAr}',
            categoryLabel: d.selectedCategory.labelAr,
            squareMeters: r.squareMeters,
            unitPrice: d.sellPriceM2,
            lineTotal: r.netSalesEgp,
          ),
        ],
      );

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
