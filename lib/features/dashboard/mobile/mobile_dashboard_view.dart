import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/repositories/erp_repository.dart';
import '../../../core/security/rbac_service.dart';
import '../../../core/utils/number_formatter.dart';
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
            trailing: Text('${AppNum.fmt(erp.totalSales)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        if (rbac.canViewProfit)
          Card(
            child: ListTile(
              leading: const Icon(Icons.savings_rounded, color: Colors.green),
              title: const Text('صافي الأرباح'),
              trailing: Text('${AppNum.fmt(erp.totalProfit)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.people_alt_rounded, color: AppTheme.royalNavy),
            title: const Text('مديونية العملاء'),
            trailing: Text('${AppNum.fmt(erp.totalCustomerDebt)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.local_shipping_rounded, color: Colors.deepOrange),
            title: const Text('رصيد الموردين'),
            subtitle: Text('خارجي: \$${AppNum.fmt(erp.totalSupplierDueUsd)}'),
            trailing: Text('${AppNum.fmt(erp.totalSupplierDueEgp)} ج.م', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }
}
