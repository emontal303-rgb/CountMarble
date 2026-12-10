import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/repositories/erp_repository.dart';
import '../../core/services/invoice_pdf_service.dart';

class PartiesView extends ConsumerWidget {
  const PartiesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final erp = ref.watch(erpRepositoryProvider);

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.people_rounded), text: 'العملاء (حساب جاري)'),
              Tab(icon: Icon(Icons.factory_rounded), text: 'الموردون (داخلي / خارجي)'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                // TAB 1: CUSTOMERS + CURRENT ACCOUNT
                _buildCustomersTab(context, ref, erp),
                // TAB 2: SUPPLIERS (LOCAL EGP / FOREIGN USD + CUSTOM CATEGORIES)
                _buildSuppliersTab(context, ref, erp),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomersTab(BuildContext context, WidgetRef ref, ErpDataState erp) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('إجمالي العملاء: ${erp.customers.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
              FilledButton.icon(
                onPressed: () => _addCustomerDialog(context, ref),
                icon: const Icon(Icons.person_add),
                label: const Text('إضافة عميل'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: erp.customers.isEmpty
                ? const Center(child: Text('لا يوجد عملاء بعد — أضف أول عميل لمتابعة حسابه الجاري.'))
                : ListView.builder(
                    itemCount: erp.customers.length,
                    itemBuilder: (_, i) {
                      final c = erp.customers[i];
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.person)),
                          title: Text(c['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('الهاتف: ${c['phone']}  |  الرصيد الجاري: ${c['current_balance']} ج.م'),
                          trailing: Wrap(
                            spacing: 6,
                            children: [
                              OutlinedButton(
                                onPressed: () => _addPaymentDialog(context, ref, partyType: 'customer', party: c),
                                child: const Text('سند قبض'),
                              ),
                              FilledButton.tonal(
                                onPressed: () => _showStatementDialog(context, erp, partyType: 'customer', party: c),
                                child: const Text('كشف حساب'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuppliersTab(BuildContext context, WidgetRef ref, ErpDataState erp) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            children: [
              FilledButton.icon(
                onPressed: () => _addSupplierDialog(context, ref, erp),
                icon: const Icon(Icons.add_business),
                label: const Text('إضافة مورد'),
              ),
              OutlinedButton.icon(
                onPressed: () => _addSupplierCategoryDialog(context, ref),
                icon: const Icon(Icons.category_rounded),
                label: const Text('إضافة تصنيف موردين'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: erp.suppliers.isEmpty
                ? const Center(child: Text('لا يوجد موردون بعد — يمكنك التمييز بين المورد المحلي داخل مصر والمورد الخارجي.'))
                : ListView.builder(
                    itemCount: erp.suppliers.length,
                    itemBuilder: (_, i) {
                      final s = erp.suppliers[i];
                      final isForeign = s['scope'] == 'foreign';
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isForeign ? Colors.indigo.shade100 : Colors.amber.shade100,
                            child: Icon(isForeign ? Icons.public : Icons.location_on),
                          ),
                          title: Text('${s['name']} — [${s['category_name']}]', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                            '${isForeign ? 'مورد خارج مصر (استيراد USD)' : 'مورد داخل مصر (محلي EGP)'}  |  الرصيد: ${s['current_balance']} ${s['currency']}',
                          ),
                          trailing: Wrap(
                            spacing: 6,
                            children: [
                              OutlinedButton(
                                onPressed: () => _addPaymentDialog(context, ref, partyType: 'supplier', party: s),
                                child: const Text('سند صرف'),
                              ),
                              FilledButton.tonal(
                                onPressed: () => _showStatementDialog(context, erp, partyType: 'supplier', party: s),
                                child: const Text('كشف حساب'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _addCustomerDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final balCtrl = TextEditingController(text: '0');
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إضافة عميل جديد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم العميل')),
            TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'رقم الواتساب / الهاتف')),
            TextField(controller: balCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الرصيد الافتتاحي (ج.م)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await ref.read(erpRepositoryProvider.notifier).saveCustomer(
                    name: nameCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    openingBalance: double.tryParse(balCtrl.text) ?? 0,
                  );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _addSupplierDialog(BuildContext context, WidgetRef ref, ErpDataState erp) async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final balCtrl = TextEditingController(text: '0');
    String scope = 'local';
    String cat = erp.supplierCategories.first;

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إضافة مورد جديد'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم المورد')),
              DropdownButtonFormField<String>(
                value: scope,
                decoration: const InputDecoration(labelText: 'نطاق المورد'),
                items: const [
                  DropdownMenuItem(value: 'local', child: Text('داخل مصر (جنيه مصري EGP)')),
                  DropdownMenuItem(value: 'foreign', child: Text('خارج مصر — استيراد (دولار USD)')),
                ],
                onChanged: (v) => scope = v ?? 'local',
              ),
              DropdownButtonFormField<String>(
                value: cat,
                decoration: const InputDecoration(labelText: 'تصنيف المورد'),
                items: erp.supplierCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => cat = v ?? cat,
              ),
              TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'الهاتف')),
              TextField(controller: balCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الرصيد الافتتاحي')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await ref.read(erpRepositoryProvider.notifier).saveSupplier(
                    name: nameCtrl.text.trim(),
                    scope: scope,
                    categoryName: cat,
                    phone: phoneCtrl.text.trim(),
                    openingBalance: double.tryParse(balCtrl.text) ?? 0,
                  );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _addSupplierCategoryDialog(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إضافة تصنيف موردين جديد'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'اسم التصنيف (مثال: أحجار، شحن بحري)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              ref.read(erpRepositoryProvider.notifier).addSupplierCategory(ctrl.text);
              Navigator.pop(context);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  Future<void> _addPaymentDialog(BuildContext context, WidgetRef ref, {required String partyType, required Map<String, dynamic> party}) async {
    final amtCtrl = TextEditingController();
    final descCtrl = TextEditingController(text: partyType == 'customer' ? 'دفعة نقدية من العميل' : 'دفعة مسددة للمورد');
    final currency = (party['currency'] as String?) ?? 'EGP';

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('${partyType == 'customer' ? 'سند قبض من' : 'سند صرف إلى'}: ${party['name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'المبلغ ($currency)')),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'البيان / الملاحظة')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(amtCtrl.text) ?? 0;
              if (amt <= 0) return;
              await ref.read(erpRepositoryProvider.notifier).addLedgerEntry(
                    partyType: partyType,
                    partyId: party['id'] as String,
                    partyName: party['name'] as String,
                    entryType: partyType == 'customer' ? 'receipt' : 'payment',
                    currency: currency,
                    credit: amt,
                    description: descCtrl.text.trim(),
                  );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('ترحيل للحساب الجاري'),
          ),
        ],
      ),
    );
  }

  Future<void> _showStatementDialog(BuildContext context, ErpDataState erp, {required String partyType, required Map<String, dynamic> party}) async {
    final rows = erp.ledger.where((l) => l['party_type'] == partyType && l['party_id'] == party['id']).toList();
    final currency = (party['currency'] as String?) ?? 'EGP';
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('كشف الحساب الجاري — ${party['name']}'),
        content: SizedBox(
          width: 520,
          height: 360,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('الرصيد الحالي: ${party['current_balance']} $currency', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const Divider(),
              Expanded(
                child: rows.isEmpty
                    ? const Center(child: Text('لا توجد حركات مسجلة في دفتر الأستاذ بعد.'))
                    : ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (_, i) {
                          final r = rows[i];
                          return ListTile(
                            dense: true,
                            title: Text(r['description'] as String? ?? ''),
                            subtitle: Text((r['entry_date'] as String).substring(0, 10)),
                            trailing: Text('مدين: ${r['debit']} | دائن: ${r['credit']}'),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        actions: [
          if (partyType == 'customer')
            TextButton.icon(
              onPressed: () => InvoicePdfService.shareViaWhatsApp(
                PrintableInvoiceData(
                  invoiceNo: 'STATEMENT',
                  companyName: erp.companyName,
                  headerText: erp.invoiceHeader,
                  footerText: erp.invoiceFooter,
                  customerName: party['name'] as String,
                  customerPhone: (party['phone'] as String?) ?? '',
                  issuedAt: DateTime.now(),
                  templateId: erp.invoiceTemplateId,
                  previousBalance: (party['current_balance'] as num).toDouble(),
                  totalAmount: 0,
                  paidAmount: 0,
                  lines: const [],
                ),
              ),
              icon: const Icon(Icons.chat),
              label: const Text('مشاركة واتساب'),
            ),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
        ],
      ),
    );
  }
}
