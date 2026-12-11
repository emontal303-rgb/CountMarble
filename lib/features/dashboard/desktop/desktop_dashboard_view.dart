import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/repositories/erp_repository.dart';
import '../../../core/security/rbac_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/number_formatter.dart';

class DesktopDashboardView extends ConsumerWidget {
  const DesktopDashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final erp = ref.watch(erpRepositoryProvider);
    final rbac = ref.watch(rbacProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _KpiCard(title: 'إجمالي المبيعات', value: '${AppNum.fmt(erp.totalSales)} ج.م', icon: Icons.trending_up, accent: AppTheme.royalGold),
              if (rbac.canViewProfit)
                _KpiCard(title: 'صافي الأرباح', value: '${AppNum.fmt(erp.totalProfit)} ج.م', icon: Icons.savings_rounded, accent: Colors.green),
              _KpiCard(title: 'مديونية العملاء', value: '${AppNum.fmt(erp.totalCustomerDebt)} ج.م', icon: Icons.people_rounded, accent: AppTheme.royalNavy),
              _KpiCard(title: 'موردين (محلي / خارجي)', value: '${AppNum.fmt(erp.totalSupplierDueEgp)} ج.م | \$${AppNum.fmt(erp.totalSupplierDueUsd)}', icon: Icons.local_shipping, accent: Colors.deepOrange),
              _KpiCard(title: 'المصروفات والرواتب', value: '${AppNum.fmt(erp.totalExpenses + erp.totalPayroll)} ج.م', icon: Icons.account_balance_wallet, accent: Colors.purple),
            ],
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('التحليل البياني المالي (المبيعات مقابل الأرباح والمصروفات)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 260,
                    child: BarChart(
                      BarChartData(
                        borderData: FlBorderData(show: false),
                        titlesData: const FlTitlesData(show: true),
                        barGroups: [
                          BarChartGroupData(x: 1, barRods: [BarChartRodData(toY: erp.totalSales > 0 ? erp.totalSales : 120000, color: AppTheme.royalNavy, width: 28, borderRadius: BorderRadius.circular(6))]),
                          BarChartGroupData(x: 2, barRods: [BarChartRodData(toY: erp.totalProfit > 0 ? erp.totalProfit : 42000, color: AppTheme.royalGold, width: 28, borderRadius: BorderRadius.circular(6))]),
                          BarChartGroupData(x: 3, barRods: [BarChartRodData(toY: erp.totalCustomerDebt > 0 ? erp.totalCustomerDebt : 35000, color: Colors.teal, width: 28, borderRadius: BorderRadius.circular(6))]),
                          BarChartGroupData(x: 4, barRods: [BarChartRodData(toY: (erp.totalExpenses + erp.totalPayroll) > 0 ? (erp.totalExpenses + erp.totalPayroll) : 18000, color: Colors.deepOrange, width: 28, borderRadius: BorderRadius.circular(6))]),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color accent;
  const _KpiCard({required this.title, required this.value, required this.icon, required this.accent});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 248,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(backgroundColor: accent.withOpacity(0.15), child: Icon(icon, color: accent)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    const SizedBox(height: 4),
                    Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
