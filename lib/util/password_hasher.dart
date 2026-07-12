import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Salted iterative SHA-256 password hashing (v1 scheme).
///
/// Format: `v1$<salt_b64>$<hash_b64>`
class PasswordHasher {
  const PasswordHasher();

  static const _prefix = 'v1';
  static const _iterations = 12000;
  static const _saltBytes = 16;

  String hash(String password) {
    final salt = _randomSalt();
    final digest = _derive(password, salt);
    return '$_prefix\$${base64Url.encode(salt)}\$${base64Url.encode(digest)}';
  }

  bool verify(String password, String? stored) {
    if (stored == null || stored.isEmpty) {
      return false;
    }
    if (!stored.startsWith('$_prefix\$')) {
      // Legacy plaintext (migrated on successful login).
      return stored == password;
    }
    final parts = stored.split('\$');
    if (parts.length != 3) {
      return false;
    }
    try {
      final salt = base64Url.decode(parts[1]);
      final expected = base64Url.decode(parts[2]);
      final actual = _derive(password, salt);
      if (actual.length != expected.length) {
        return false;
      }
      var diff = 0;
      for (var i = 0; i < actual.length; i++) {
        diff |= actual[i] ^ expected[i];
      }
      return diff == 0;
    } catch (_) {
      return false;
    }
  }

  bool isHashed(String? stored) {
    return stored != null && stored.startsWith('$_prefix\$');
  }

  List<int> _derive(String password, List<int> salt) {
    var current = utf8.encode(password) + salt;
    for (var i = 0; i < _iterations; i++) {
      current = sha256.convert(current).bytes;
    }
    return current;
  }

  List<int> _randomSalt() {
    final random = Random.secure();
    return List<int>.generate(_saltBytes, (_) => random.nextInt(256));
  }
}
