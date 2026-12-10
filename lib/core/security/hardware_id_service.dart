import 'dart:convert';
import 'dart:io' show Platform, Process;
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class HardwareIdService {
  static const _webTokenKey = 'cm_web_hw_token_v1';

  /// Returns a persistent hardware-bound serial (survives Windows format).
  static Future<String> getDeviceSerial() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      var token = prefs.getString(_webTokenKey);
      if (token == null) {
        token = const Uuid().v4().replaceAll('-', '').substring(0, 16).toUpperCase();
        await prefs.setString(_webTokenKey, token);
      }
      return 'CM-WEB-${_formatGroups(token)}';
    }

    if (Platform.isWindows) {
      final cpu = await _runPowerShell('(Get-CimInstance Win32_Processor).ProcessorId');
      final board = await _runPowerShell('(Get-CimInstance Win32_BaseBoard).SerialNumber');
      final bios = await _runPowerShell('(Get-CimInstance Win32_ComputerSystemProduct).UUID');
      final raw = '$cpu|$board|$bios';
      final digest = sha256.convert(utf8.encode(raw)).toString().substring(0, 16).toUpperCase();
      return 'CM-WIN-${_formatGroups(digest)}';
    }

    if (Platform.isAndroid) {
      final info = await DeviceInfoPlugin().androidInfo;
      final raw = '${info.id}|${info.board}|${info.hardware}|${info.fingerprint}';
      final digest = sha256.convert(utf8.encode(raw)).toString().substring(0, 16).toUpperCase();
      return 'CM-AND-${_formatGroups(digest)}';
    }

    final fallback = sha256.convert(utf8.encode(Platform.localHostname)).toString().substring(0, 16).toUpperCase();
    return 'CM-DEV-${_formatGroups(fallback)}';
  }

  static String getPlatformKey() {
    if (kIsWeb) return 'ios_web';
    if (Platform.isWindows) return 'windows';
    if (Platform.isAndroid) return 'android';
    return 'windows';
  }

  static Future<String> _runPowerShell(String command) async {
    try {
      final result = await Process.run('powershell', ['-NoProfile', '-Command', command]);
      return result.stdout.toString().trim();
    } catch (_) {
      return 'UNKNOWN';
    }
  }

  static String _formatGroups(String s) {
    final clean = s.padRight(16, '0').substring(0, 16);
    return '${clean.substring(0, 4)}-${clean.substring(4, 8)}-${clean.substring(8, 12)}-${clean.substring(12, 16)}';
  }
}
