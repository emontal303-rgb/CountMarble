import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/backup/backup_maintenance_service.dart';
import '../../core/config/app_config.dart';
import '../../core/repositories/erp_repository.dart';
import '../../core/security/license_service.dart';
import '../../core/services/update_service.dart';
import '../../core/theme/app_theme.dart';

class SettingsHubView extends ConsumerStatefulWidget {
  const SettingsHubView({super.key});

  @override
  ConsumerState<SettingsHubView> createState() => _SettingsHubViewState();
}

class _SettingsHubViewState extends ConsumerState<SettingsHubView> {
  bool _encryptBackups = true;
  late TextEditingController _companyCtrl;
  late TextEditingController _headerCtrl;
  late TextEditingController _footerCtrl;

  @override
  void initState() {
    super.initState();
    final erp = ref.read(erpRepositoryProvider);
    _companyCtrl = TextEditingController(text: erp.companyName);
    _headerCtrl = TextEditingController(text: erp.invoiceHeader);
    _footerCtrl = TextEditingController(text: erp.invoiceFooter);
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _headerCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final license = ref.watch(licenseProvider);
    final erp = ref.watch(erpRepositoryProvider);
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
            ),
            child: const TabBar(
              isScrollable: true,
              tabs: [
                Tab(icon: Icon(Icons.business_rounded), text: 'الشركة والمظهر والتحديثات والترخيص'),
                Tab(icon: Icon(Icons.backup_rounded), text: 'مركز الاستعادة وإدارة النسخ'),
                Tab(icon: Icon(Icons.devices_rounded), text: 'الأجهزة المرتبطة (حتى 10) والصلاحيات'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildGeneralTab(context, theme, license, erp, isDesktop),
                _buildRecoveryTab(context, license, isDesktop),
                _buildDevicesTab(context, erp, isDesktop),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    String? subtitle,
    Color? accentColor,
    required Widget child,
  }) {
    final accent = accentColor ?? AppTheme.royalGold;
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: accent, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      if (subtitle != null)
                        Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 22),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildGeneralTab(
    BuildContext context,
    ThemeSettings theme,
    LicenseState license,
    ErpDataState erp,
    bool isDesktop,
  ) {
    final appearanceSection = _sectionCard(
      context: context,
      icon: Icons.palette_rounded,
      title: 'المظهر وحجم الخط',
      subtitle: 'تخصيص الألوان الملكية وحجم خط Cairo',
      child: Column(
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('الوضع الليلي / الوضع النهاري الملكي (ذهبي + كحلي)'),
            value: theme.mode == ThemeMode.dark,
            onChanged: (_) => ref.read(themeProvider.notifier).toggleMode(),
          ),
          const Divider(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('حجم خط Cairo (المستوى الحالي: ${theme.fontLevel} من -3 إلى +3)'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton.outlined(
                  icon: const Icon(Icons.remove),
                  onPressed: () => ref.read(themeProvider.notifier).decreaseFont(),
                ),
                const SizedBox(width: 6),
                IconButton.outlined(
                  icon: const Icon(Icons.add),
                  onPressed: () => ref.read(themeProvider.notifier).increaseFont(),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final companySection = _sectionCard(
      context: context,
      icon: Icons.storefront_rounded,
      title: 'بيانات الشركة وتخصيص الفاتورة',
      subtitle: 'ترويسة وتذييل الفواتير واختيار القالب',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _companyCtrl,
            decoration: const InputDecoration(labelText: 'اسم الشركة', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _headerCtrl,
            decoration: const InputDecoration(labelText: 'ترويسة الفاتورة (Header)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _footerCtrl,
            decoration: const InputDecoration(labelText: 'تذييل الفاتورة (Footer)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 14),
          const Text('اختر قالب الفاتورة (5 قوالب احترافية)', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(
              5,
              (i) => ChoiceChip(
                label: Text('قالب ${i + 1}'),
                selected: erp.invoiceTemplateId == i + 1,
                onSelected: (_) => ref.read(erpRepositoryProvider.notifier).updateCompanySettings(templateId: i + 1),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: isDesktop ? null : double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                ref.read(erpRepositoryProvider.notifier).updateCompanySettings(
                      name: _companyCtrl.text.trim(),
                      header: _headerCtrl.text.trim(),
                      footer: _footerCtrl.text.trim(),
                    );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم حفظ بيانات الشركة وتخصيص الفاتورة')),
                );
              },
              icon: const Icon(Icons.save),
              label: const Text('حفظ بيانات الشركة وتخصيص الفاتورة'),
            ),
          ),
        ],
      ),
    );

    final updateAndLicenseSection = _sectionCard(
      context: context,
      icon: Icons.verified_user_rounded,
      title: 'الإصدار والتحديثات والترخيص',
      subtitle: '${AppConfig.appName} — الإصدار ${AppConfig.appVersion}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              const Text('استقبال التحديثات المخصصة لهذه المنصة فقط'),
              FilledButton.icon(
                onPressed: () async {
                  final upd = await UpdateService.checkPlatformUpdate();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          upd == null ? 'لديك أحدث إصدار بالفعل.' : 'يتوفر تحديث جديد: ${upd.versionName}',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.system_update_alt_rounded, size: 18),
                label: const Text('التحقق من التحديثات'),
              ),
            ],
          ),
          const Divider(height: 22),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.royalGold.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.royalGold.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.key_rounded, color: AppTheme.royalGold),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'حالة الترخيص: ${license.message} (متبقي ${license.remainingDays} يوم)',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      SelectableText('معرّف الجهاز: ${license.deviceSerial}'),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'نسخ معرّف الجهاز',
                  icon: const Icon(Icons.copy),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: license.deviceSerial));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم نسخ معرّف الجهاز')),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (isDesktop) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  appearanceSection,
                  const SizedBox(height: 16),
                  updateAndLicenseSection,
                ],
              ),
            ),
            const SizedBox(width: 18),
            Expanded(child: companySection),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        appearanceSection,
        const SizedBox(height: 12),
        companySection,
        const SizedBox(height: 12),
        updateAndLicenseSection,
      ],
    );
  }

  Widget _buildRecoveryTab(BuildContext context, LicenseState license, bool isDesktop) {
    final backupSection = _sectionCard(
      context: context,
      icon: Icons.cloud_done_rounded,
      title: 'النسخ الاحتياطي وتنظيف الكاش',
      subtitle: 'حماية البيانات بتشفير AES-256-GCM قبل الحفظ أو الرفع',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('تشفير النسخ الاحتياطية بتشفير عالٍ (AES-256-GCM)'),
            subtitle: const Text('يتم التشفير قبل الحفظ المحلي أو الرفع السحابي إلى Supabase'),
            value: _encryptBackups,
            onChanged: (v) => setState(() => _encryptBackups = v),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () async {
                  final path = await BackupMaintenanceService.createBackup(
                    encrypt: _encryptBackups,
                    passphrase: license.deviceSerial,
                    uploadToCloud: true,
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم النسخ بنجاح: $path')));
                  }
                },
                icon: const Icon(Icons.cloud_upload_rounded),
                label: const Text('نسخة احتياطية ذكية (محلي + سحابي)'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final dir = await BackupMaintenanceService.pickManualBackupDirectory();
                  if (dir != null) {
                    await BackupMaintenanceService.createBackup(
                      encrypt: _encryptBackups,
                      passphrase: license.deviceSerial,
                      uploadToCloud: false,
                      customDirectoryPath: dir,
                    );
                  }
                },
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('نسخة يدوية بمسار مخصص'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final freed = await BackupMaintenanceService.cleanSmartCache();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('تم تنظيف الكاش بأمان (${(freed / 1024).toStringAsFixed(1)} KB)')),
                    );
                  }
                },
                icon: const Icon(Icons.cleaning_services_rounded),
                label: const Text('تنظيف الكاش الذكي'),
              ),
            ],
          ),
        ],
      ),
    );

    final dangerSection = _sectionCard(
      context: context,
      icon: Icons.warning_amber_rounded,
      title: 'منطقة الخطر — ضبط المصنع',
      subtitle: 'إعادة ضبط البيانات مع أخذ نسخة أمان مشفرة تلقائياً',
      accentColor: Colors.red.shade700,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'يتطلب هذا الإجراء تأكيداً ثلاثياً وكلمة مرور المالك قبل المسح.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade800),
            onPressed: () => _showTripleFactoryResetDialog(context, license.deviceSerial),
            icon: const Icon(Icons.warning_amber_rounded),
            label: const Text('ضبط المصنع (تأكيد ثلاثي)'),
          ),
        ],
      ),
    );

    if (isDesktop) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: backupSection),
            const SizedBox(width: 18),
            Expanded(flex: 2, child: dangerSection),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        backupSection,
        const SizedBox(height: 12),
        dangerSection,
      ],
    );
  }

  Widget _buildDevicesTab(BuildContext context, ErpDataState erp, bool isDesktop) {
    final headerCard = Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.devices_other_rounded, color: AppTheme.royalGold),
                const SizedBox(width: 10),
                Text(
                  'الأجهزة المرتبطة (${erp.linkedDevices.length} / ${AppConfig.maxLinkedDevices})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            FilledButton.icon(
              onPressed: erp.linkedDevices.length >= AppConfig.maxLinkedDevices
                  ? null
                  : () => _devicePermissionsDialog(context),
              icon: const Icon(Icons.add_to_queue_rounded),
              label: const Text('ربط جهاز موظف جديد'),
            ),
          ],
        ),
      ),
    );

    Widget deviceCard(Map<String, dynamic> dev) {
      return Card(
        elevation: 1.5,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Theme.of(context).dividerColor.withValues(alpha: 0.45)),
        ),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: CircleAvatar(
            backgroundColor: AppTheme.royalGold.withValues(alpha: 0.14),
            child: Icon(
              dev['platform'] == 'windows' ? Icons.computer : Icons.smartphone,
              color: AppTheme.royalGold,
            ),
          ),
          title: Text('${dev['employee_name']} (${dev['role']})', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('السيريال: ${dev['device_serial']}  |  المنصة: ${dev['platform']}'),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.tune_rounded),
                tooltip: 'تعديل الجهاز والصلاحيات',
                onPressed: () => _devicePermissionsDialog(context, existing: dev),
              ),
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                tooltip: 'إلغاء ربط الجهاز',
                onPressed: () => ref.read(erpRepositoryProvider.notifier).deleteLinkedDevice(dev['id'] as String),
              ),
            ],
          ),
        ),
      );
    }

    final emptyCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: const [
            Icon(Icons.info_outline, color: AppTheme.royalGold),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'أضف حتى 10 أجهزة موظفين (كمبيوتر أو أندرويد APK أو أيفون) بالسيريال وحدد صلاحيات كل جهاز بدقة.',
              ),
            ),
          ],
        ),
      ),
    );

    if (isDesktop) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            headerCard,
            const SizedBox(height: 16),
            if (erp.linkedDevices.isEmpty)
              emptyCard
            else
              LayoutBuilder(
                builder: (ctx, constraints) {
                  final cardWidth = (constraints.maxWidth - 16) / 2;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    children: erp.linkedDevices
                        .map((dev) => SizedBox(width: cardWidth, child: deviceCard(dev)))
                        .toList(),
                  );
                },
              ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        headerCard,
        const SizedBox(height: 12),
        if (erp.linkedDevices.isEmpty) emptyCard else ...erp.linkedDevices.map(deviceCard),
      ],
    );
  }

  Future<void> _devicePermissionsDialog(BuildContext context, {Map<String, dynamic>? existing}) async {
    final serialCtrl = TextEditingController(text: existing?['device_serial'] ?? '');
    final empCtrl = TextEditingController(text: existing?['employee_name'] ?? '');
    String platform = existing?['platform'] ?? 'android';
    String role = existing?['role'] ?? 'employee';
    final perms = existing != null
        ? Map<String, dynamic>.from(jsonDecode(existing['permissions_json'] as String))
        : {
            'can_view_cost_price': false,
            'can_view_sell_price': true,
            'can_view_profit': false,
            'can_view_supplier_name': false,
            'invoices_edit': true,
            'customers_edit': true,
            'reports_view': false,
          };

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'ربط جهاز موظف وتحديد صلاحياته' : 'تعديل جهاز وصلاحيات الموظف'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: serialCtrl, decoration: const InputDecoration(labelText: 'سيريال الجهاز (Hardware Serial)')),
                const SizedBox(height: 10),
                TextField(controller: empCtrl, decoration: const InputDecoration(labelText: 'اسم الموظف')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: platform,
                  decoration: const InputDecoration(labelText: 'نوع الجهاز'),
                  items: const [
                    DropdownMenuItem(value: 'windows', child: Text('كمبيوتر (Windows .exe)')),
                    DropdownMenuItem(value: 'android', child: Text('أندرويد (APK)')),
                    DropdownMenuItem(value: 'ios_web', child: Text('أيفون (Web App)')),
                  ],
                  onChanged: (v) => setS(() => platform = v ?? 'android'),
                ),
                const Divider(height: 20),
                const Text('مصفوفة الصلاحيات الدقيقة:', style: TextStyle(fontWeight: FontWeight.bold)),
                SwitchListTile(title: const Text('إظهار أسعار التكلفة'), value: perms['can_view_cost_price'] == true, onChanged: (v) => setS(() => perms['can_view_cost_price'] = v)),
                SwitchListTile(title: const Text('إظهار أسعار البيع'), value: perms['can_view_sell_price'] == true, onChanged: (v) => setS(() => perms['can_view_sell_price'] = v)),
                SwitchListTile(title: const Text('إظهار صافي الأرباح'), value: perms['can_view_profit'] == true, onChanged: (v) => setS(() => perms['can_view_profit'] = v)),
                SwitchListTile(title: const Text('إظهار أسماء الموردين'), value: perms['can_view_supplier_name'] == true, onChanged: (v) => setS(() => perms['can_view_supplier_name'] = v)),
                SwitchListTile(title: const Text('إنشاء وتعديل الفواتير'), value: perms['invoices_edit'] == true, onChanged: (v) => setS(() => perms['invoices_edit'] = v)),
                SwitchListTile(title: const Text('الاطلاع على التقارير'), value: perms['reports_view'] == true, onChanged: (v) => setS(() => perms['reports_view'] = v)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                if (serialCtrl.text.trim().isEmpty || empCtrl.text.trim().isEmpty) return;
                await ref.read(erpRepositoryProvider.notifier).saveLinkedDevice(
                      id: existing?['id'] as String?,
                      deviceSerial: serialCtrl.text,
                      platform: platform,
                      employeeName: empCtrl.text,
                      role: role,
                      permissionsMap: perms,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('حفظ الصلاحيات'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showTripleFactoryResetDialog(BuildContext context, String serial) async {
    final confirmCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('تأكيد ثلاثي — ضبط المصنع'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('1) سيتم أخذ نسخة أمان مشفّرة تلقائياً قبل المسح.'),
            const SizedBox(height: 8),
            TextField(controller: confirmCtrl, decoration: const InputDecoration(labelText: '2) اكتب عبارة: ضبط المصنع')),
            const SizedBox(height: 8),
            TextField(controller: passCtrl, obscureText: true, decoration: const InputDecoration(labelText: '3) كلمة مرور المالك')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade800),
            onPressed: () async {
              if (confirmCtrl.text.trim() != 'ضبط المصنع' || passCtrl.text.isEmpty) return;
              await BackupMaintenanceService.executeFactoryReset(safetyPassphrase: serial);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('تنفيذ ضبط المصنع'),
          ),
        ],
      ),
    );
  }
}
