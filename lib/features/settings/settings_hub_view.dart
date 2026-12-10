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
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final license = ref.watch(licenseProvider);
    final erp = ref.watch(erpRepositoryProvider);

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const TabBar(
            isScrollable: true,
            tabs: [
              Tab(icon: Icon(Icons.business_rounded), text: 'الشركة والمظهر والتحديثات والترخيص'),
              Tab(icon: Icon(Icons.backup_rounded), text: 'مركز الاستعادة وإدارة النسخ'),
              Tab(icon: Icon(Icons.devices_rounded), text: 'الأجهزة المرتبطة (حتى 10) والصلاحيات'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                // PAGE 1: Company, Theme, 7-Level Font, 5 Invoice Templates + Header/Footer, Updates, License
                ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    SwitchListTile(
                      title: const Text('الوضع الليلي / الوضع النهاري الملكي (ذهبي + كحلي)'),
                      value: theme.mode == ThemeMode.dark,
                      onChanged: (_) => ref.read(themeProvider.notifier).toggleMode(),
                    ),
                    ListTile(
                      title: Text('حجم خط Cairo (المستوى الحالي: ${theme.fontLevel} من -3 إلى +3)'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: () => ref.read(themeProvider.notifier).decreaseFont()),
                          IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: () => ref.read(themeProvider.notifier).increaseFont()),
                        ],
                      ),
                    ),
                    const Divider(),
                    TextField(controller: _companyCtrl, decoration: const InputDecoration(labelText: 'اسم الشركة', border: OutlineInputBorder())),
                    const SizedBox(height: 10),
                    TextField(controller: _headerCtrl, decoration: const InputDecoration(labelText: 'ترويسة الفاتورة (Header)', border: OutlineInputBorder())),
                    const SizedBox(height: 10),
                    TextField(controller: _footerCtrl, decoration: const InputDecoration(labelText: 'تذييل الفاتورة (Footer)', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    const Text('اختر قالب الفاتورة (5 قوالب احترافية)', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: List.generate(
                        5,
                        (i) => ChoiceChip(
                          label: Text('قالب ${i + 1}'),
                          selected: erp.invoiceTemplateId == i + 1,
                          onSelected: (_) => ref.read(erpRepositoryProvider.notifier).updateCompanySettings(templateId: i + 1),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () {
                        ref.read(erpRepositoryProvider.notifier).updateCompanySettings(
                              name: _companyCtrl.text.trim(),
                              header: _headerCtrl.text.trim(),
                              footer: _footerCtrl.text.trim(),
                            );
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ بيانات الشركة وتخصيص الفاتورة')));
                      },
                      icon: const Icon(Icons.save),
                      label: const Text('حفظ بيانات الشركة وتخصيص الفاتورة'),
                    ),
                    const Divider(height: 28),
                    ListTile(
                      leading: const Icon(Icons.diamond_rounded, color: AppTheme.royalGold),
                      title: const Text('${AppConfig.appName} — الإصدار ${AppConfig.appVersion}'),
                      subtitle: const Text('استقبال التحديثات المخصصة لهذه المنصة فقط'),
                      trailing: FilledButton(
                        onPressed: () async {
                          final upd = await UpdateService.checkPlatformUpdate();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(upd == null ? 'لديك أحدث إصدار بالفعل.' : 'يتوفر تحديث جديد: ${upd.versionName}')),
                            );
                          }
                        },
                        child: const Text('التحقق من التحديثات'),
                      ),
                    ),
                    const Divider(height: 28),
                    Card(
                      child: ListTile(
                        title: Text('حالة الترخيص: ${license.message} (متبقي ${license.remainingDays} يوم)'),
                        subtitle: SelectableText('معرّف الجهاز: ${license.deviceSerial}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.copy),
                          onPressed: () => Clipboard.setData(ClipboardData(text: license.deviceSerial)),
                        ),
                      ),
                    ),
                  ],
                ),

                // PAGE 2: Recovery Center
                ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    SwitchListTile(
                      title: const Text('تشفير النسخ الاحتياطية بتشفير عالٍ (AES-256-GCM)'),
                      subtitle: const Text('يتم التشفير قبل الحفظ المحلي أو الرفع السحابي إلى Supabase'),
                      value: _encryptBackups,
                      onChanged: (v) => setState(() => _encryptBackups = v),
                    ),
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
                            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم النسخ بنجاح: $path')));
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
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم تنظيف الكاش بأمان (${(freed / 1024).toStringAsFixed(1)} KB)')));
                            }
                          },
                          icon: const Icon(Icons.cleaning_services_rounded),
                          label: const Text('تنظيف الكاش الذكي'),
                        ),
                      ],
                    ),
                    const Divider(height: 32),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: Colors.red.shade800),
                      onPressed: () => _showTripleFactoryResetDialog(context, license.deviceSerial),
                      icon: const Icon(Icons.warning_amber_rounded),
                      label: const Text('ضبط المصنع (تأكيد ثلاثي)'),
                    ),
                  ],
                ),

                // PAGE 3: Linked Devices (Up to 10) & Granular Employee RBAC Permissions Matrix
                ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('الأجهزة المرتبطة (${erp.linkedDevices.length} / ${AppConfig.maxLinkedDevices})',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        FilledButton.icon(
                          onPressed: erp.linkedDevices.length >= AppConfig.maxLinkedDevices ? null : () => _devicePermissionsDialog(context),
                          icon: const Icon(Icons.add_to_queue_rounded),
                          label: const Text('ربط جهاز موظف جديد'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (erp.linkedDevices.isEmpty)
                      const Card(child: Padding(padding: EdgeInsets.all(18), child: Text('أضف حتى 10 أجهزة موظفين (كمبيوتر أو أندرويد APK أو أيفون) بالسيريال وحدد صلاحيات كل جهاز بدقة.'))),
                    ...erp.linkedDevices.map((dev) {
                      return Card(
                        child: ListTile(
                          leading: Icon(dev['platform'] == 'windows' ? Icons.computer : Icons.smartphone),
                          title: Text('${dev['employee_name']} (${dev['role']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('السيريال: ${dev['device_serial']}  |  المنصة: ${dev['platform']}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(icon: const Icon(Icons.tune_rounded), tooltip: 'تعديل الجهاز والصلاحيات', onPressed: () => _devicePermissionsDialog(context, existing: dev)),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                tooltip: 'إلغاء ربط الجهاز',
                                onPressed: () => ref.read(erpRepositoryProvider.notifier).deleteLinkedDevice(dev['id'] as String),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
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
                TextField(controller: empCtrl, decoration: const InputDecoration(labelText: 'اسم الموظف')),
                DropdownButtonFormField<String>(
                  value: platform,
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
