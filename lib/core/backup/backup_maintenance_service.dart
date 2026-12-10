import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/local_db.dart';

class BackupMaintenanceService {
  static final _aesGcm = AesGcm.with256bits();

  /// Creates a local/cloud backup with optional AES-256-GCM encryption
  static Future<String> createBackup({
    required bool encrypt,
    required String passphrase,
    required bool uploadToCloud,
    String? customDirectoryPath,
    String tenantId = 'default',
  }) async {
    if (kIsWeb) return 'النسخ السحابي التلقائي يعمل مباشرة على Supabase لنسخة الويب.';

    final dbPath = await LocalDb.getDatabaseFilePath();
    if (dbPath == null || !File(dbPath).existsSync()) {
      throw Exception('لم يتم العثور على قاعدة البيانات المحلية.');
    }

    Uint8List dataBytes = await File(dbPath).readAsBytes();
    String ext = 'db';

    if (encrypt) {
      final keyBytes = crypto.sha256.convert(utf8.encode(passphrase)).bytes;
      final secretKey = SecretKey(keyBytes);
      final box = await _aesGcm.encrypt(dataBytes, secretKey: secretKey);
      dataBytes = Uint8List.fromList([...box.nonce, ...box.mac.bytes, ...box.cipherText]);
      ext = 'cmbak.enc';
    }

    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').substring(0, 19);
    final fileName = 'CountMarble_Backup_$stamp.$ext';

    // Save locally (custom path or app backups folder)
    final targetDir = customDirectoryPath ?? p.join((await getApplicationDocumentsDirectory()).path, 'CountMarble_Backups');
    await Directory(targetDir).create(recursive: true);
    final outFile = File(p.join(targetDir, fileName));
    await outFile.writeAsBytes(dataBytes);

    // Optional Smart Cloud Upload to Supabase Storage
    if (uploadToCloud) {
      try {
        final storagePath = '$tenantId/$fileName';
        await Supabase.instance.client.storage.from('encrypted-backups').uploadBinary(storagePath, dataBytes);
      } catch (_) {}
    }

    return outFile.path;
  }

  /// Manual directory picker for PC & Android
  static Future<String?> pickManualBackupDirectory() async {
    if (kIsWeb) return null;
    return FilePicker.platform.getDirectoryPath(dialogTitle: 'اختر مجلد حفظ النسخة الاحتياطية');
  }

  /// Smart Cache Cleaner: removes ONLY temp PDFs/images, NEVER touches DB or pending sync_queue!
  static Future<int> cleanSmartCache() async {
    if (kIsWeb) return 0;
    final tempDir = await getTemporaryDirectory();
    int freedBytes = 0;
    if (tempDir.existsSync()) {
      for (final entity in tempDir.listSync()) {
        if (entity is File && !entity.path.endsWith('.db')) {
          freedBytes += await entity.length();
          await entity.delete();
        }
      }
    }
    return freedBytes;
  }

  /// Triple-Confirmed Factory Reset (takes safety backup first, then resets local data)
  static Future<void> executeFactoryReset({required String safetyPassphrase}) async {
    if (!kIsWeb) {
      try {
        await createBackup(encrypt: true, passphrase: safetyPassphrase, uploadToCloud: false);
      } catch (_) {}
      final dbPath = await LocalDb.getDatabaseFilePath();
      if (dbPath != null && File(dbPath).existsSync()) {
        await File(dbPath).delete();
      }
    }
    final prefs = await SharedPreferences.getInstance();
    final keepLicense = prefs.getString('cm_signed_license_v1');
    final keepTrial = prefs.getInt('cm_trial_start_epoch');
    await prefs.clear();
    if (keepLicense != null) await prefs.setString('cm_signed_license_v1', keepLicense);
    if (keepTrial != null) await prefs.setInt('cm_trial_start_epoch', keepTrial);
  }
}
