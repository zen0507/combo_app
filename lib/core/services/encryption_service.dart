import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/app_constants.dart';

/// Abstraction over secure key-value storage for testability.
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Default FlutterSecureStorage implementation backed by Android Keystore.
class FlutterSecretStore implements SecretStore {
  FlutterSecretStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Provides AES-256-CBC + HMAC-SHA256 authenticated encryption for Personal Vault
/// files and personal notes, plus salted iterated SHA-256 PIN hashing.
class EncryptionService {
  EncryptionService(this._secretStore);

  final SecretStore _secretStore;
  final Random _random = Random.secure();

  static const int _ivLength = 16;
  static const int _macLength = 32;
  static const int _pinIterations = 10000;

  /// Retrieves the persistent 256-bit vault master key or generates one on first use.
  Future<Uint8List> getOrCreateMasterKey() async {
    final existing = await _secretStore.read(AppConstants.vaultEncryptionKey);
    if (existing != null && existing.isNotEmpty) {
      final decoded = base64Decode(existing);
      if (decoded.length == 32) {
        return decoded;
      }
    }
    final keyBytes = Uint8List.fromList(
      List<int>.generate(32, (_) => _random.nextInt(256)),
    );
    await _secretStore.write(
      AppConstants.vaultEncryptionKey,
      base64Encode(keyBytes),
    );
    return keyBytes;
  }

  /// Replaces the master key (used during full restore if needed).
  Future<void> storeMasterKey(Uint8List keyBytes) async {
    if (keyBytes.length != 32) {
      throw ArgumentError('Master key must be exactly 32 bytes.');
    }
    await _secretStore.write(
      AppConstants.vaultEncryptionKey,
      base64Encode(keyBytes),
    );
  }

  /// Encrypts bytes as: [16-byte IV][ciphertext][32-byte HMAC-SHA256(IV + ciphertext)].
  Future<Uint8List> encryptBytes(Uint8List plainBytes) async {
    final masterKey = await getOrCreateMasterKey();
    final encKeyBytes = _deriveSubKey(masterKey, 'enc');
    final macKeyBytes = _deriveSubKey(masterKey, 'mac');

    final ivBytes = Uint8List.fromList(
      List<int>.generate(_ivLength, (_) => _random.nextInt(256)),
    );
    final iv = enc.IV(ivBytes);
    final encrypter = enc.Encrypter(
      enc.AES(enc.Key(encKeyBytes), mode: enc.AESMode.cbc),
    );
    final encrypted = encrypter.encryptBytes(plainBytes, iv: iv);

    final body = BytesBuilder(copy: false)
      ..add(ivBytes)
      ..add(encrypted.bytes);
    final bodyBytes = body.toBytes();

    final mac = Hmac(sha256, macKeyBytes).convert(bodyBytes).bytes;

    final out = BytesBuilder(copy: false)
      ..add(bodyBytes)
      ..add(mac);
    return out.toBytes();
  }

  /// Verifies HMAC-SHA256 and decrypts payload produced by [encryptBytes].
  Future<Uint8List> decryptBytes(Uint8List encryptedPayload) async {
    if (encryptedPayload.length <= _ivLength + _macLength) {
      throw const FormatException('Encrypted payload is corrupted or too short.');
    }

    final masterKey = await getOrCreateMasterKey();
    final encKeyBytes = _deriveSubKey(masterKey, 'enc');
    final macKeyBytes = _deriveSubKey(masterKey, 'mac');

    final splitPoint = encryptedPayload.length - _macLength;
    final bodyBytes = encryptedPayload.sublist(0, splitPoint);
    final providedMac = encryptedPayload.sublist(splitPoint);

    final expectedMac = Hmac(sha256, macKeyBytes).convert(bodyBytes).bytes;
    if (!_constantTimeEquals(providedMac, expectedMac)) {
      throw StateError('Vault file authentication failed (HMAC mismatch).');
    }

    final ivBytes = bodyBytes.sublist(0, _ivLength);
    final cipherBytes = bodyBytes.sublist(_ivLength);

    final encrypter = enc.Encrypter(
      enc.AES(enc.Key(encKeyBytes), mode: enc.AESMode.cbc),
    );
    final decrypted = encrypter.decryptBytes(
      enc.Encrypted(cipherBytes),
      iv: enc.IV(ivBytes),
    );
    return Uint8List.fromList(decrypted);
  }

  Future<String> encryptText(String plainText) async {
    final encrypted = await encryptBytes(Uint8List.fromList(utf8.encode(plainText)));
    return base64Encode(encrypted);
  }

  Future<String> decryptText(String base64Cipher) async {
    final payload = base64Decode(base64Cipher);
    final plainBytes = await decryptBytes(payload);
    return utf8.decode(plainBytes);
  }

  String generateSalt() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    return base64Encode(bytes);
  }

  String hashPin(String pin, String salt) {
    List<int> digest = utf8.encode('$salt:$pin');
    for (var i = 0; i < _pinIterations; i++) {
      digest = sha256.convert(digest).bytes;
    }
    return base64Encode(digest);
  }

  bool verifyPin(String pin, String salt, String expectedHash) {
    final actual = utf8.encode(hashPin(pin, salt));
    final expected = Uint8List.fromList(utf8.encode(expectedHash));
    return _constantTimeEquals(actual, expected);
  }

  String computeSha256(Uint8List bytes) {
    return sha256.convert(bytes).toString();
  }

  Uint8List _deriveSubKey(Uint8List masterKey, String purpose) {
    return Uint8List.fromList(
      Hmac(sha256, masterKey).convert(utf8.encode(purpose)).bytes,
    );
  }

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}

final secretStoreProvider = Provider<SecretStore>((ref) => FlutterSecretStore());

final encryptionServiceProvider = Provider<EncryptionService>(
  (ref) => EncryptionService(ref.watch(secretStoreProvider)),
);
