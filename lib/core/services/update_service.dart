import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';
import '../security/hardware_id_service.dart';

class AppUpdateInfo {
  final String versionName;
  final int versionCode;
  final String downloadUrl;
  final String releaseNotesAr;
  final bool isMandatory;

  const AppUpdateInfo({
    required this.versionName,
    required this.versionCode,
    required this.downloadUrl,
    required this.releaseNotesAr,
    required this.isMandatory,
  });
}

class UpdateService {
  /// Fetches updates STRICTLY for the current platform (windows / android / web).
  /// Checks Supabase `app_releases` first, then falls back to GitHub Releases.
  static Future<AppUpdateInfo?> checkPlatformUpdate() async {
    final platform = HardwareIdService.getPlatformKey() == 'ios_web'
        ? 'web'
        : HardwareIdService.getPlatformKey();

    try {
      final res = await Supabase.instance.client
          .from('app_releases')
          .select()
          .eq('platform', platform)
          .gt('version_code', AppConfig.versionCode)
          .order('version_code', ascending: false)
          .limit(1)
          .maybeSingle();

      if (res != null) {
        return AppUpdateInfo(
          versionName: res['version_name'] as String,
          versionCode: res['version_code'] as int,
          downloadUrl: res['download_url'] as String,
          releaseNotesAr: (res['release_notes_ar'] as String?) ?? '',
          isMandatory: (res['is_mandatory'] as bool?) ?? false,
        );
      }
    } catch (_) {}

    return _checkGitHubRelease(platform);
  }

  static Future<AppUpdateInfo?> _checkGitHubRelease(String platform) async {
    try {
      final uri = Uri.parse(
        'https://api.github.com/repos/emontal303-rgb/CountMarble/releases/latest',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final rawTag = (data['tag_name'] as String? ?? '').trim();
      final remoteVersion = rawTag.startsWith('v') ? rawTag.substring(1) : rawTag;
      if (!_isNewerVersion(remoteVersion, AppConfig.appVersion)) return null;

      final assets = (data['assets'] as List<dynamic>? ?? []);
      String downloadUrl = data['html_url'] as String? ?? '';
      for (final asset in assets) {
        final name = (asset['name'] as String? ?? '').toLowerCase();
        final url = asset['browser_download_url'] as String? ?? '';
        if (platform == 'android' && name.endsWith('.apk')) {
          downloadUrl = url;
          break;
        }
        if (platform == 'windows' && name == 'countmarble-setup.exe') {
          downloadUrl = url;
          break;
        }
        if (platform == 'windows' && name.endsWith('.zip')) {
          downloadUrl = url;
        }
      }

      return AppUpdateInfo(
        versionName: remoteVersion,
        versionCode: AppConfig.versionCode + 1,
        downloadUrl: downloadUrl,
        releaseNotesAr: (data['body'] as String?) ?? 'إصدار جديد متاح على GitHub',
        isMandatory: false,
      );
    } catch (_) {
      return null;
    }
  }

  static bool _isNewerVersion(String remote, String current) {
    final rParts = remote.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final cParts = current.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final maxLen = rParts.length > cParts.length ? rParts.length : cParts.length;
    for (var i = 0; i < maxLen; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final c = i < cParts.length ? cParts[i] : 0;
      if (r > c) return true;
      if (r < c) return false;
    }
    return false;
  }
}
