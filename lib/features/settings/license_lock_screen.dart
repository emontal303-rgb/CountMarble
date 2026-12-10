import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/security/license_service.dart';
import '../../core/theme/app_theme.dart';

class LicenseLockScreen extends ConsumerStatefulWidget {
  const LicenseLockScreen({super.key});

  @override
  ConsumerState<LicenseLockScreen> createState() => _LicenseLockScreenState();
}

class _LicenseLockScreenState extends ConsumerState<LicenseLockScreen> {
  final _keyCtrl = TextEditingController();
  String _error = '';

  @override
  Widget build(BuildContext context) {
    final lic = ref.watch(licenseProvider);
    return Scaffold(
      backgroundColor: AppTheme.royalNavy,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            margin: const EdgeInsets.all(20),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_rounded, size: 48, color: AppTheme.royalGold),
                  const SizedBox(height: 12),
                  const Text('تفعيل برنامج CountMarble', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(lic.message, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  ListTile(
                    tileColor: Colors.grey.shade100,
                    title: const Text('معرّف الجهاز الفيزيائي (أرسله لصاحب المشروع)'),
                    subtitle: SelectableText(lic.deviceSerial, style: const TextStyle(fontWeight: FontWeight.bold)),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy),
                      onPressed: () => Clipboard.setData(ClipboardData(text: lic.deviceSerial)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _keyCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'أدخل مفتاح التفعيل الموقّع (CM1....)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error, style: const TextStyle(color: Colors.red))),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () async {
                      final ok = await ref.read(licenseProvider.notifier).activateWithKey(_keyCtrl.text);
                      if (!ok) setState(() => _error = 'المفتاح غير صحيح أو مخصص لجهاز آخر.');
                    },
                    child: const Text('تفعيل البرنامج الآن'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
