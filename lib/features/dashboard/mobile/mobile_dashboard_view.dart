import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/repositories/erp_repository.dart';
import '../../../core/security/rbac_service.dart';
import '../../../core/theme/app_theme.dart';

class MobileDashboardView extends ConsumerWidget {
  const MobileDashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final erp = ref.watch(erpRepositoryProvider);
    final rbac = ref.watch(rbacProvider);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.trending_up, color: AppTheme.royalGold),
            title: const Text('إجمالي المبيعات'),
            trailing: Text('${erp.totalSales.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        if (rbac.canViewProfit)
          Card(
            child: ListTile(
              leading: const Icon(Icons.savings_rounded, color: Colors.green),
              title: const Text('صافي الأرباح'),
              trailing: Text('${erp.totalProfit.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.people_alt_rounded, color: AppTheme.royalNavy),
            title: const Text('مديونية العملاء'),
            trailing: Text('${erp.totalCustomerDebt.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.local_shipping_rounded, color: Colors.deepOrange),
            title: const Text('رصيد الموردين'),
            subtitle: Text('خارجي: \$${erp.totalSupplierDueUsd.toStringAsFixed(2)}'),
            trailing: Text('${erp.totalSupplierDueEgp.toStringAsFixed(2)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }
}
