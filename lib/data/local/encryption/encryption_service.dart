import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart' as pc;

/// Service for AES-256-GCM encryption/decryption of diary content.
/// Keys are derived from a user password and can be unlocked via biometric.
class EncryptionService {
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  static const String _keyPrefix = 'diary_encryption_key_v1_';
  static const int _keyLength = 32; // 256-bit
  static const int _ivLength = 12;  // GCM recommended IV size

  encrypt.Key? _currentKey;
  String? _currentUserId;

  /// Initialize encryption for a user with their password.
  /// Derives a key using PBKDF2 with a random salt.
  Future<void> initialize(String userId, String password) async {
    final salt = _generateSalt();
    final derivedKey = _deriveKey(password, salt);

    // Store salt and key hash in secure storage
    await _secureStorage.write(key: '${_keyPrefix}${userId}_salt', value: base64Encode(salt));
    await _secureStorage.write(
      key: '${_keyPrefix}${userId}_hash',
      value: sha256.convert(derivedKey.bytes).toString(),
    );

    _currentKey = derivedKey;
    _currentUserId = userId;
  }

  /// Unlock encryption using password.
  /// Returns true if password is correct.
  Future<bool> unlock(String userId, String password) async {
    final saltB64 = await _secureStorage.read(key: '${_keyPrefix}${userId}_salt');
    final storedHash = await _secureStorage.read(key: '${_keyPrefix}${userId}_hash');

    if (saltB64 == null || storedHash == null) return false;

    final salt = base64Decode(saltB64);
    final derivedKey = _deriveKey(password, salt);
    final derivedHash = sha256.convert(derivedKey.bytes).toString();

    if (derivedHash == storedHash) {
      _currentKey = derivedKey;
      _currentUserId = userId;
      return true;
    }
    return false;
  }

  /// Check if encryption is initialized for a user.
  Future<bool> isInitialized(String userId) async {
    final salt = await _secureStorage.read(key: '${_keyPrefix}${userId}_salt');
    final hash = await _secureStorage.read(key: '${_keyPrefix}${userId}_hash');
    return salt != null && hash != null;
  }

  /// Encrypt plaintext. Returns base64-encoded { iv, ciphertext }.
  /// In GCM mode, the base64 ciphertext includes the auth tag.
  String encryptData(String plaintext) {
    _ensureUnlocked();
    final iv = encrypt.IV.fromSecureRandom(_ivLength);
    final encrypter = encrypt.Encrypter(encrypt.AES(_currentKey!, mode: encrypt.AESMode.gcm));

    final encrypted = encrypter.encrypt(plaintext, iv: iv);

    return jsonEncode({
      'iv': iv.base64,
      'ct': encrypted.base64,
    });
  }

  /// Decrypt ciphertext from the format produced by [encryptData].
  String decryptData(String encryptedData) {
    _ensureUnlocked();
    final parsed = jsonDecode(encryptedData) as Map<String, dynamic>;

    final iv = encrypt.IV.fromBase64(parsed['iv'] as String);
    final ciphertext = parsed['ct'] as String;

    final encrypter = encrypt.Encrypter(encrypt.AES(_currentKey!, mode: encrypt.AESMode.gcm));

    return encrypter.decrypt64(ciphertext, iv: iv);
  }

  /// Change the encryption password.
  /// Decrypts with old key, re-encrypts with new key via [reEncrypt].
  /// [reEncrypt] receives (oldKey, newKey) and must decrypt all entries
  /// with oldKey and re-encrypt with the EncryptionService.
  Future<void> changePassword(String newPassword, Future<void> Function(encrypt.Key oldKey) reEncrypt) async {
    _ensureUnlocked();
    final oldKey = _currentKey!;

    // Derive new key
    final newSalt = _generateSalt();
    final newKey = _deriveKey(newPassword, newSalt);

    // Let caller re-encrypt all entries with the old key for decryption
    await reEncrypt(oldKey);

    // Switch to new key and commit to secure storage
    _currentKey = newKey;
    await _secureStorage.write(key: '${_keyPrefix}${_currentUserId}_salt', value: base64Encode(newSalt));
    await _secureStorage.write(
      key: '${_keyPrefix}${_currentUserId}_hash',
      value: sha256.convert(newKey.bytes).toString(),
    );
  }

  /// Decrypt with a specific key (used during password change).
  String decryptWithKey(String encryptedData, encrypt.Key key) {
    final parsed = jsonDecode(encryptedData) as Map<String, dynamic>;
    final iv = encrypt.IV.fromBase64(parsed['iv'] as String);
    final ciphertext = parsed['ct'] as String;
    final encrypter = encrypt.Encrypter(encrypt.AES(key, mode: encrypt.AESMode.gcm));
    return encrypter.decrypt64(ciphertext, iv: iv);
  }

  /// Lock/unlock state.
  bool get isUnlocked => _currentKey != null;
  String? get currentUserId => _currentUserId;

  void lock() {
    _currentKey = null;
  }

  void _ensureUnlocked() {
    if (_currentKey == null) {
      throw StateError('Encryption service is locked. Call unlock() first.');
    }
  }

  /// Derive a 256-bit key from password and salt using PBKDF2.
  encrypt.Key _deriveKey(String password, List<int> salt) {
    final pbkdf2 = pc.PBKDF2KeyDerivator(pc.HMac(pc.SHA256Digest(), 64));
    final saltBytes = Uint8List.fromList(salt);
    pbkdf2.init(pc.Pbkdf2Parameters(saltBytes, 210000, _keyLength));

    final passwordBytes = Uint8List.fromList(utf8.encode(password));
    final derived = pbkdf2.process(passwordBytes);
    return encrypt.Key(Uint8List.fromList(derived as List<int>));
  }

  /// Generate a random 32-byte salt.
  List<int> _generateSalt() {
    final rng = Random.secure();
    return List<int>.generate(32, (_) => rng.nextInt(256));
  }
}
