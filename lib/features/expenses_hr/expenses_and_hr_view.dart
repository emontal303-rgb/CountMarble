import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/repositories/erp_repository.dart';
import '../../core/utils/number_formatter.dart';

class ExpensesAndHrView extends ConsumerWidget {
  const ExpensesAndHrView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final erp = ref.watch(erpRepositoryProvider);
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.receipt_rounded), text: 'المصروفات العامة'),
              Tab(icon: Icon(Icons.badge_rounded), text: 'شؤون الموظفين والرواتب'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                // TAB 1: EXPENSES
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Wrap(
                        spacing: 10,
                        children: [
                          FilledButton.icon(onPressed: () => _addExpenseDialog(context, ref, erp), icon: const Icon(Icons.add), label: const Text('تسجيل مصروف')),
                          OutlinedButton.icon(onPressed: () => _addExpenseCatDialog(context, ref), icon: const Icon(Icons.category), label: const Text('إضافة بند مصروفات')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: erp.expenses.isEmpty
                            ? const Center(child: Text('لا توجد مصروفات مسجلة بعد.'))
                            : ListView.builder(
                                itemCount: erp.expenses.length,
                                itemBuilder: (_, i) {
                                  final e = erp.expenses[i];
                                  return Card(
                                    child: ListTile(
                                      leading: const Icon(Icons.money_off_rounded),
                                      title: Text(e['category_name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: Text(e['notes'] as String? ?? ''),
                                      trailing: Text('${AppNum.fmt(e['amount'])} ج.م', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),

                // TAB 2: SEPARATED HR & PAYROLL
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('إجمالي الرواتب المصروفة: ${AppNum.fmt(erp.totalPayroll)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)),
                          FilledButton.icon(onPressed: () => _addEmployeeDialog(context, ref), icon: const Icon(Icons.person_add), label: const Text('إضافة موظف')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: erp.employeesHr.isEmpty
                            ? const Center(child: Text('أضف موظفي المصنع والإدارة لصرف الرواتب والسلف والخصومات.'))
                            : ListView.builder(
                                itemCount: erp.employeesHr.length,
                                itemBuilder: (_, i) {
                                  final emp = erp.employeesHr[i];
                                  return Card(
                                    child: ListTile(
                                      leading: const CircleAvatar(child: Icon(Icons.badge)),
                                      title: Text('${emp['full_name']} — ${emp['job_title']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: Text('الراتب الأساسي: ${AppNum.fmt(emp['base_salary'])} ج.م'),
                                      trailing: FilledButton.tonal(
                                        onPressed: () => _paySalaryDialog(context, ref, emp),
                                        child: const Text('صرف راتب'),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addExpenseDialog(BuildContext context, WidgetRef ref, ErpDataState erp) async {
    String cat = erp.expenseCategories.first;
    final amtCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('تسجيل مصروف عام'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: cat,
              items: erp.expenseCategories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (v) => cat = v ?? cat,
            ),
            TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المبلغ (ج.م)')),
            TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'ملاحظات')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(amtCtrl.text) ?? 0;
              if (amt <= 0) return;
              await ref.read(erpRepositoryProvider.notifier).addExpense(categoryName: cat, amount: amt, notes: notesCtrl.text);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _addExpenseCatDialog(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إضافة بند مصروفات جديد'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'اسم البند')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              ref.read(erpRepositoryProvider.notifier).addExpenseCategory(ctrl.text);
              Navigator.pop(context);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  Future<void> _addEmployeeDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final jobCtrl = TextEditingController();
    final salCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إضافة موظف جديد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'الاسم الكامل')),
            TextField(controller: jobCtrl, decoration: const InputDecoration(labelText: 'الوظيفة (مثال: فني منشار / محاسب)')),
            TextField(controller: salCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الراتب الأساسي (ج.م)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await ref.read(erpRepositoryProvider.notifier).saveEmployeeHr(
                    fullName: nameCtrl.text.trim(),
                    jobTitle: jobCtrl.text.trim(),
                    baseSalary: double.tryParse(salCtrl.text) ?? 0,
                  );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _paySalaryDialog(BuildContext context, WidgetRef ref, Map<String, dynamic> emp) async {
    final monthCtrl = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 7));
    final advCtrl = TextEditingController(text: '0');
    final dedCtrl = TextEditingController(text: '0');
    final bonCtrl = TextEditingController(text: '0');

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('صرف راتب — ${emp['full_name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: monthCtrl, decoration: const InputDecoration(labelText: 'الشهر (YYYY-MM)')),
            TextField(controller: bonCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'مكافآت (+)')),
            TextField(controller: advCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'سلف (-)')),
            TextField(controller: dedCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'خصومات (-)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              await ref.read(erpRepositoryProvider.notifier).recordPayroll(
                    employeeId: emp['id'] as String,
                    employeeName: emp['full_name'] as String,
                    periodMonth: monthCtrl.text.trim(),
                    baseSalary: (emp['base_salary'] as num).toDouble(),
                    bonuses: double.tryParse(bonCtrl.text) ?? 0,
                    advances: double.tryParse(advCtrl.text) ?? 0,
                    deductions: double.tryParse(dedCtrl.text) ?? 0,
                  );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('اعتماد الصرف'),
          ),
        ],
      ),
    );
  }
}
