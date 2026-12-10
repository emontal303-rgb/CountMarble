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
  /// Fetches updates STRICTLY for the current platform (windows / android / web)
  static Future<AppUpdateInfo?> checkPlatformUpdate() async {
    try {
      final platform = HardwareIdService.getPlatformKey() == 'ios_web' ? 'web' : HardwareIdService.getPlatformKey();
      final res = await Supabase.instance.client
          .from('app_releases')
          .select()
          .eq('platform', platform)
          .gt('version_code', AppConfig.versionCode)
          .order('version_code', ascending: false)
          .limit(1)
          .maybeSingle();

      if (res == null) return null;
      return AppUpdateInfo(
        versionName: res['version_name'] as String,
        versionCode: res['version_code'] as int,
        downloadUrl: res['download_url'] as String,
        releaseNotesAr: (res['release_notes_ar'] as String?) ?? '',
        isMandatory: (res['is_mandatory'] as bool?) ?? false,
      );
    } catch (_) {
      return null;
    }
  }
}
