import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/sync/smart_sync_engine.dart';
import '../../../core/theme/app_theme.dart';
import '../../dashboard/mobile/mobile_dashboard_view.dart';
import '../../invoices/mobile/mobile_invoice_view.dart';
import '../../parties/parties_view.dart';
import '../../reports/reports_center_view.dart';
import '../../settings/settings_hub_view.dart';
import '../../catalog/items_menu_view.dart';
import '../../delivery/delivery_custody_view.dart';
import '../../expenses_hr/expenses_and_hr_view.dart';

/// Dedicated Mobile UI for Android .apk & iPhone Web App (Vercel PWA)
class MobileShell extends ConsumerStatefulWidget {
  const MobileShell({super.key});

  @override
  ConsumerState<MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends ConsumerState<MobileShell> {
  int _tab = 0;

  final _pages = const [
    MobileDashboardView(),
    MobileInvoiceView(),
    PartiesView(),
    ReportsCenterView(),
    SettingsHubView(),
  ];

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(syncEngineProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('CountMarble'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Chip(
              label: Text(sync.isOnline ? 'أونلاين' : 'أوفلاين (${sync.pendingCount})', style: const TextStyle(fontSize: 11)),
              backgroundColor: sync.isOnline ? Colors.green.shade800 : Colors.orange.shade800,
              labelStyle: const TextStyle(color: Colors.white),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.brightness_6_rounded),
            onPressed: () => ref.read(themeProvider.notifier).toggleMode(),
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: AppTheme.royalNavy),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.diamond_rounded, color: AppTheme.royalGoldSoft, size: 36),
                  SizedBox(height: 8),
                  Text('CountMarble Mobile', style: TextStyle(color: AppTheme.royalGoldSoft, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.grid_view_rounded),
              title: const Text('قائمة الأصناف'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(appBar: _SubBar('قائمة الأصناف'), body: ItemsMenuView()))),
            ),
            ListTile(
              leading: const Icon(Icons.local_shipping_rounded),
              title: const Text('التسليم والتسلّم'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(appBar: _SubBar('التسليم والتسلّم'), body: DeliveryCustodyView()))),
            ),
            ListTile(
              leading: const Icon(Icons.account_balance_wallet_rounded),
              title: const Text('المصروفات والرواتب'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(appBar: _SubBar('المصروفات والرواتب'), body: ExpensesAndHrView()))),
            ),
          ],
        ),
      ),
      body: _pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_rounded), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.receipt_long_rounded), label: 'الفواتير'),
          NavigationDestination(icon: Icon(Icons.people_alt_rounded), label: 'الحسابات'),
          NavigationDestination(icon: Icon(Icons.bar_chart_rounded), label: 'التقارير'),
          NavigationDestination(icon: Icon(Icons.settings_rounded), label: 'الإعدادات'),
        ],
      ),
    );
  }
}

class _SubBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  const _SubBar(this.title);
  @override
  Widget build(BuildContext context) => AppBar(title: Text(title));
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
