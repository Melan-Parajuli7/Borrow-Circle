import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import 'fingerprint_repository.dart';

/// Concrete implementation of [FingerprintRepository] using local_auth.
class FingerprintRepositoryImpl implements FingerprintRepository {
  final LocalAuthentication _auth = LocalAuthentication();

  @override
  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.fingerprintEnabledKey) ?? false;
  }

  @override
  Future<bool> canAuthenticate() async {
    try {
      final supported =
          await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
      if (!supported) return false;
      final methods = await _auth.getAvailableBiometrics();
      if (methods.isNotEmpty) return true;
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Confirm your identity to open BorrowCircle',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException catch (e) {
      switch (e.code) {
        case LocalAuthExceptionCode.userCanceled:
        case LocalAuthExceptionCode.systemCanceled:
        case LocalAuthExceptionCode.timeout:
          return false;
        case LocalAuthExceptionCode.noBiometricsEnrolled:
          throw Exception(
            'No fingerprint enrolled. Add one in your phone Security settings first.',
          );
        case LocalAuthExceptionCode.noCredentialsSet:
          throw Exception(
            'Set a screen lock (PIN/pattern) and fingerprint in your phone settings first.',
          );
        case LocalAuthExceptionCode.noBiometricHardware:
        case LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable:
          throw Exception('Biometric hardware is unavailable on this device.');
        case LocalAuthExceptionCode.biometricLockout:
        case LocalAuthExceptionCode.temporaryLockout:
          throw Exception('Too many failed attempts. Unlock with your password.');
        default:
          throw Exception(e.description ?? 'Fingerprint authentication failed.');
      }
    }
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.fingerprintEnabledKey, enabled);
    if (enabled) {
      final refresh = prefs.getString(AppConstants.refreshTokenKey);
      if (refresh != null && refresh.isNotEmpty) {
        await prefs.setString(AppConstants.biometricRefreshTokenKey, refresh);
      }
    } else {
      await prefs.remove(AppConstants.biometricRefreshTokenKey);
    }
  }
}
