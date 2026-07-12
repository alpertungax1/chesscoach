import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/util/password_hasher.dart';

void main() {
  test('hash and verify roundtrip', () {
    const hasher = PasswordHasher();
    final hashed = hasher.hash('secret-password');
    expect(hasher.isHashed(hashed), isTrue);
    expect(hasher.verify('secret-password', hashed), isTrue);
    expect(hasher.verify('wrong', hashed), isFalse);
  });

  test('legacy plaintext still verifies and is not marked hashed', () {
    const hasher = PasswordHasher();
    expect(hasher.isHashed('plaintext'), isFalse);
    expect(hasher.verify('plaintext', 'plaintext'), isTrue);
    expect(hasher.verify('other', 'plaintext'), isFalse);
  });
}
