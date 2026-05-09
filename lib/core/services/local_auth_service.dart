import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

final localAuthServiceProvider = Provider<LocalAuthService>((ref) {
  return LocalAuthService();
});

class LocalAuthService {
  final LocalAuthentication auth = LocalAuthentication();

  Future<bool> authenticate({bool isBiometricEnabled = true}) async {
    try {
      if (!isBiometricEnabled) {
        return true; // Bypass if user disabled it
      }

      final bool canAuthenticateWithBiometrics = await auth.canCheckBiometrics;
      final bool canAuthenticate =
          canAuthenticateWithBiometrics || await auth.isDeviceSupported();

      if (!canAuthenticate || kDebugMode) {
        // Device doesn't support biometrics or PIN fallback properly, or we are debugging.
        return true;
      }

      final bool didAuthenticate = await auth.authenticate(
        localizedReason: 'Please authenticate to access your Personal Doc Vault',
      );

      return didAuthenticate;
    } catch (e) {
      return false;
    }
  }
}
