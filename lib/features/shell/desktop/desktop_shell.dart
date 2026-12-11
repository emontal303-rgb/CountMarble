import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/security/license_service.dart';
import '../../../core/security/rbac_service.dart';
import '../../../core/sync/smart_sync_engine.dart';
import '../../../core/theme/app_theme.dart';
import '../../dashboard/desktop/desktop_dashboard_view.dart';
import '../../invoices/desktop/desktop_invoice_view.dart';
import '../../catalog/items_menu_view.dart';
import '../../parties/parties_view.dart';
import '../../delivery/delivery_custody_view.dart';
import '../../expenses_hr/expenses_and_hr_view.dart';
import '../../reports/reports_center_view.dart';
import '../../settings/settings_hub_view.dart';

class DesktopShell extends ConsumerStatefulWidget {
  const DesktopShell({super.key});

  @override
  ConsumerState<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends ConsumerState<DesktopShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final rbac = ref.watch(rbacProvider);
    final sync = ref.watch(syncEngineProvider);
    final license = ref.watch(licenseProvider);

    final navItems = <({String key, String label, IconData icon, Widget page})>[
      (key: 'dashboard', label: 'لوحة القيادة', icon: Icons.dashboard_rounded, page: const DesktopDashboardView()),
      (key: 'invoices', label: 'الفواتير وحاسبة الرخام', icon: Icons.receipt_long_rounded, page: const DesktopInvoiceView()),
      (key: 'items', label: 'قائمة الأصناف', icon: Icons.grid_view_rounded, page: const ItemsMenuView()),
      (key: 'customers', label: 'العملاء والموردون', icon: Icons.people_alt_rounded, page: const PartiesView()),
      (key: 'delivery', label: 'التسليم والتسلّم', icon: Icons.local_shipping_rounded, page: const DeliveryCustodyView()),
      (key: 'expenses', label: 'المصروفات والرواتب', icon: Icons.account_balance_wallet_rounded, page: const ExpensesAndHrView()),
      (key: 'reports', label: 'مركز التقارير', icon: Icons.bar_chart_rounded, page: const ReportsCenterView()),
      (key: 'settings', label: 'الإعدادات والأجهزة', icon: Icons.settings_rounded, page: const SettingsHubView()),
    ].where((item) => rbac.canView(item.key)).toList();

    final safeIndex = _selectedIndex.clamp(0, navItems.length - 1);

    return Scaffold(
      body: Row(
        children: [
          // Royal Navy Sidebar (Desktop Exclusive)
          Container(
            width: 248,
            color: AppTheme.royalNavy,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppTheme.royalGold, width: 2)),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.diamond_rounded, color: AppTheme.royalGoldSoft, size: 38),
                      const SizedBox(height: 8),
                      Text(
                        license.companyName,
                        style: const TextStyle(color: AppTheme.royalGoldSoft, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const Text('CountMarble Desktop ERP', style: TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    itemCount: navItems.length,
                    itemBuilder: (_, i) {
                      final active = i == safeIndex;
                      return ListTile(
                        leading: Icon(navItems[i].icon, color: active ? AppTheme.royalGoldSoft : Colors.white70),
                        title: Text(
                          navItems[i].label,
                          style: TextStyle(
                            color: active ? AppTheme.royalGoldSoft : Colors.white,
                            fontWeight: active ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        tileColor: active ? Colors.white.withOpacity(0.1) : null,
                        onTap: () => setState(() => _selectedIndex = i),
                      );
                    },
                  ),
                ),
                // Sync & License Footer Pill
                Container(
                  margin: const EdgeInsets.all(12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.royalGold.withOpacity(0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(sync.isOnline ? Icons.cloud_done : Icons.cloud_off,
                              size: 16, color: sync.isOnline ? Colors.greenAccent : Colors.orangeAccent),
                          const SizedBox(width: 6),
                          Text(
                            sync.isOnline ? 'متصل — مزامنة لحظية' : 'وضع أوفلاين (${sync.pendingCount} معلق)',
                            style: const TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'متبقي بالترخيص: ${license.remainingDays} يوم',
                        style: const TextStyle(color: AppTheme.royalGoldSoft, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Main Workspace Area
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 60,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border(bottom: BorderSide(color: Theme.of(context).colorScheme.outline)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(navItems[safeIndex].label,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'مزامنة فورية',
                            icon: const Icon(Icons.sync_rounded),
                            onPressed: () => ref.read(syncEngineProvider.notifier).flushQueue(),
                          ),
                          IconButton(
                            tooltip: 'تبديل الوضع الليلي/النهاري',
                            icon: const Icon(Icons.brightness_6_rounded),
                            onPressed: () => ref.read(themeProvider.notifier).toggleMode(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(child: navItems[safeIndex].page),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
