import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/repositories/erp_repository.dart';

class ReportsCenterView extends ConsumerWidget {
  const ReportsCenterView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final erp = ref.watch(erpRepositoryProvider);
    return DefaultTabController(
      length: 5,
      child: Column(
        children: [
          const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'المبيعات والأرباح'),
              Tab(text: 'الحسابات الجارية'),
              Tab(text: 'الخزينة والمصروفات'),
              Tab(text: 'التسليم والتسلّم'),
              Tab(text: 'سجل التدقيق (Audit Log)'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                // 1. Sales & Profits
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(child: ListTile(title: const Text('إجمالي المبيعات'), trailing: Text('${erp.totalSales.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)))),
                    Card(child: ListTile(title: const Text('صافي الأرباح'), trailing: Text('${erp.totalProfit.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)))),
                    ...erp.invoices.map((inv) => ListTile(
                          title: Text('فاتورة ${inv['local_temp_no']} — ${inv['customer_name']}'),
                          subtitle: Text('التاريخ: ${(inv['issued_at'] as String).substring(0, 10)}'),
                          trailing: Text('بيع: ${inv['total_amount']} | ربح: ${inv['net_profit']}'),
                        )),
                  ],
                ),
                // 2. Current Accounts
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(child: ListTile(title: const Text('إجمالي مديونية العملاء'), trailing: Text('${erp.totalCustomerDebt.toStringAsFixed(2)} ج.م'))),
                    Card(child: ListTile(title: const Text('مستحقات موردين (داخل مصر)'), trailing: Text('${erp.totalSupplierDueEgp.toStringAsFixed(2)} ج.م'))),
                    Card(child: ListTile(title: const Text('مستحقات موردين (خارج مصر)'), trailing: Text('\$${erp.totalSupplierDueUsd.toStringAsFixed(2)}'))),
                  ],
                ),
                // 3. Treasury & Expenses
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(child: ListTile(title: const Text('إجمالي المصروفات العامة'), trailing: Text('${erp.totalExpenses.toStringAsFixed(2)} ج.م'))),
                    Card(child: ListTile(title: const Text('إجمالي الرواتب المصروفة'), trailing: Text('${erp.totalPayroll.toStringAsFixed(2)} ج.م'))),
                    Card(
                      child: ListTile(
                        title: const Text('صافي الدخل بعد المصروفات والرواتب', style: TextStyle(fontWeight: FontWeight.bold)),
                        trailing: Text('${(erp.totalProfit - erp.totalExpenses - erp.totalPayroll).toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
                // 4. Delivery & Custody
                ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: erp.deliveries.length,
                  itemBuilder: (_, i) {
                    final d = erp.deliveries[i];
                    return Card(child: ListTile(title: Text('${d['party_name']} (${d['status']})'), subtitle: Text('المسلّم: ${d['handed_over_by']} ← المستلم: ${d['received_by']}')));
                  },
                ),
                // 5. Immutable Financial Audit Log
                ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: erp.auditLogs.length,
                  itemBuilder: (_, i) {
                    final log = erp.auditLogs[i];
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.verified_user_rounded),
                        title: Text(log['summary'] as String),
                        subtitle: Text('${log['actor_name']} | ${log['action']} | ${(log['created_at'] as String).substring(0, 19)}'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
