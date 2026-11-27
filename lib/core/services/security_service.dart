import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../constants/app_constants.dart';
import 'encryption_service.dart';

/// Abstraction over LocalAuthentication for unit/widget testing.
abstract class BiometricAuthenticator {
  Future<bool> isBiometricAvailable();
  Future<bool> authenticate(String reason);
}

class DeviceBiometricAuthenticator implements BiometricAuthenticator {
  DeviceBiometricAuthenticator([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isBiometricAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final supported = await _auth.isDeviceSupported();
      return canCheck || supported;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } catch (e) {
      debugPrint('Biometric auth failed: $e');
      return false;
    }
  }
}

/// Manages PIN protection (salted iterated SHA-256 in secure storage) and
/// biometric verification for Personal Vault and optional App Lock.
class SecurityService {
  SecurityService({
    required this.secretStore,
    required this.encryptionService,
    required this.biometrics,
  });

  final SecretStore secretStore;
  final EncryptionService encryptionService;
  final BiometricAuthenticator biometrics;

  Future<bool> hasPinConfigured() async {
    final hash = await secretStore.read(AppConstants.vaultPinHashKey);
    final salt = await secretStore.read(AppConstants.vaultPinSaltKey);
    return hash != null && hash.isNotEmpty && salt != null && salt.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    final clean = pin.trim();
    if (clean.length < 4) {
      throw ArgumentError('PIN must be at least 4 digits.');
    }
    final salt = encryptionService.generateSalt();
    final hash = encryptionService.hashPin(clean, salt);
    await secretStore.write(AppConstants.vaultPinSaltKey, salt);
    await secretStore.write(AppConstants.vaultPinHashKey, hash);
  }

  Future<bool> verifyPin(String pin) async {
    final hash = await secretStore.read(AppConstants.vaultPinHashKey);
    final salt = await secretStore.read(AppConstants.vaultPinSaltKey);
    if (hash == null || salt == null) return false;
    return encryptionService.verifyPin(pin.trim(), salt, hash);
  }

  Future<void> clearPin() async {
    await secretStore.delete(AppConstants.vaultPinHashKey);
    await secretStore.delete(AppConstants.vaultPinSaltKey);
  }

  Future<bool> isBiometricSupported() => biometrics.isBiometricAvailable();

  Future<bool> authenticateWithBiometrics({
    String reason = 'Authenticate to unlock your private data',
  }) {
    return biometrics.authenticate(reason);
  }
}

final biometricAuthenticatorProvider = Provider<BiometricAuthenticator>(
  (ref) => DeviceBiometricAuthenticator(),
);

final securityServiceProvider = Provider<SecurityService>((ref) {
  return SecurityService(
    secretStore: ref.watch(secretStoreProvider),
    encryptionService: ref.watch(encryptionServiceProvider),
    biometrics: ref.watch(biometricAuthenticatorProvider),
  );
});

final hasPinConfiguredProvider = FutureProvider<bool>((ref) {
  return ref.watch(securityServiceProvider).hasPinConfigured();
});

final biometricAvailableProvider = FutureProvider<bool>((ref) {
  return ref.watch(securityServiceProvider).isBiometricSupported();
});
