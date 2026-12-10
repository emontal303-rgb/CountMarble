import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import 'hardware_id_service.dart';

enum LicenseStatus { trialActive, licensedActive, expired, invalid }

class LicenseState {
  final LicenseStatus status;
  final String deviceSerial;
  final String companyName;
  final DateTime? expiresAt;
  final int maxDevices;
  final String message;

  const LicenseState({
    required this.status,
    required this.deviceSerial,
    this.companyName = 'CountMarble',
    this.expiresAt,
    this.maxDevices = AppConfig.maxLinkedDevices,
    this.message = '',
  });

  bool get isAllowed => status == LicenseStatus.trialActive || status == LicenseStatus.licensedActive;

  int get remainingDays {
    if (expiresAt == null) return 0;
    return expiresAt!.difference(DateTime.now()).inDays.clamp(0, 3650);
  }
}

class LicenseService extends StateNotifier<LicenseState> {
  static const _kLicenseKey = 'cm_signed_license_v1';
  static const _kTrialStart = 'cm_trial_start_epoch';
  static const _kLastSeenClock = 'cm_last_monotonic_epoch';

  LicenseService() : super(const LicenseState(status: LicenseStatus.trialActive, deviceSerial: '...')) {
    initialize();
  }

  Future<void> initialize() async {
    final serial = await HardwareIdService.getDeviceSerial();
    final prefs = await SharedPreferences.getInstance();

    // Anti-clock-tampering check
    final nowEpoch = DateTime.now().millisecondsSinceEpoch;
    final lastSeen = prefs.getInt(_kLastSeenClock) ?? nowEpoch;
    if (nowEpoch + 3600000 < lastSeen) {
      state = LicenseState(
        status: LicenseStatus.invalid,
        deviceSerial: serial,
        message: 'تم اكتشاف تعديل في تاريخ الجهاز. يرجى ضبط التاريخ الصحيح.',
      );
      return;
    }
    await prefs.setInt(_kLastSeenClock, nowEpoch);

    // 1. Check saved Ed25519 license key
    final savedKey = prefs.getString(_kLicenseKey);
    if (savedKey != null && savedKey.isNotEmpty) {
      final verified = await _verifyLicenseKey(savedKey, serial);
      if (verified != null) {
        state = verified;
        return;
      }
    }

    // 2. Fallback to 7-day Trial
    var trialStart = prefs.getInt(_kTrialStart);
    if (trialStart == null) {
      trialStart = nowEpoch;
      await prefs.setInt(_kTrialStart, trialStart);
    }
    final trialEnd = DateTime.fromMillisecondsSinceEpoch(trialStart).add(const Duration(days: AppConfig.trialDays));
    if (DateTime.now().isBefore(trialEnd)) {
      state = LicenseState(
        status: LicenseStatus.trialActive,
        deviceSerial: serial,
        expiresAt: trialEnd,
        message: 'نسخة تجريبية نشطة (7 أيام)',
      );
    } else {
      state = LicenseState(
        status: LicenseStatus.expired,
        deviceSerial: serial,
        expiresAt: trialEnd,
        message: 'انتهت الفترة التجريبية. يرجى إدخال مفتاح التفعيل.',
      );
    }
  }

  Future<bool> activateWithKey(String rawKey) async {
    final serial = state.deviceSerial;
    final verified = await _verifyLicenseKey(rawKey.trim(), serial);
    if (verified == null || !verified.isAllowed) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLicenseKey, rawKey.trim());
    state = verified;
    return true;
  }

  Future<LicenseState?> _verifyLicenseKey(String key, String currentSerial) async {
    try {
      final parts = key.split('.');
      if (parts.length != 3 || parts[0] != 'CM1') return null;

      final payloadBytes = base64Url.decode(base64Url.normalize(parts[1]));
      final sigBytes = base64Url.decode(base64Url.normalize(parts[2]));
      final pubBytes = _hexToBytes(AppConfig.ed25519PublicKeyHex);

      final algo = Ed25519();
      final isValid = await algo.verify(
        payloadBytes,
        signature: Signature(sigBytes, publicKey: SimplePublicKey(pubBytes, type: KeyPairType.ed25519)),
      );
      if (!isValid) return null;

      final data = jsonDecode(utf8.decode(payloadBytes)) as Map<String, dynamic>;
      if ((data['hw'] as String).toUpperCase() != currentSerial.toUpperCase()) {
        return LicenseState(
          status: LicenseStatus.invalid,
          deviceSerial: currentSerial,
          message: 'هذا المفتاح مخصص لجهاز آخر (${data['hw']}).',
        );
      }

      final exp = DateTime.parse('${data['exp']}T23:59:59');
      if (DateTime.now().isAfter(exp)) {
        return LicenseState(
          status: LicenseStatus.expired,
          deviceSerial: currentSerial,
          companyName: data['co'] ?? 'CountMarble',
          expiresAt: exp,
          maxDevices: (data['max_dev'] as num?)?.toInt() ?? 10,
          message: 'انتهت صلاحية الترخيص في ${data['exp']}.',
        );
      }

      return LicenseState(
        status: LicenseStatus.licensedActive,
        deviceSerial: currentSerial,
        companyName: data['co'] ?? 'CountMarble',
        expiresAt: exp,
        maxDevices: (data['max_dev'] as num?)?.toInt() ?? 10,
        message: 'ترخيص أصلي مفعّل وموثّق',
      );
    } catch (_) {
      return null;
    }
  }

  List<int> _hexToBytes(String hex) {
    final result = <int>[];
    for (var i = 0; i < hex.length; i += 2) {
      result.add(int.parse(hex.substring(i, i + 2), radix: 16));
    }
    return result;
  }
}

final licenseProvider = StateNotifierProvider<LicenseService, LicenseState>((ref) => LicenseService());
