import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/util/user_facing_error.dart';

void main() {
  test('locked databases get an actionable message instead of raw SQL', () {
    final error = StateError(
      'SqliteException(5): while executing, database is locked, database is '
      'locked (code 5)\n'
      'Causing statement: CREATE TABLE IF NOT EXISTS profiles (...)',
    );
    final text = describeAuthError(error);
    expect(text, contains('Veritabani mesgul'));
    expect(text, isNot(contains('CREATE TABLE')));
    expect(text, isNot(contains('SqliteException')));
  });

  test('state errors lose the Bad state prefix', () {
    expect(
      describeAuthError(StateError('Sifre hatali.')),
      'Sifre hatali.',
    );
  });

  test('unknown errors keep their text and stay bounded', () {
    expect(
        describeAuthError(Exception('beklenmeyen')), contains('beklenmeyen'));
    final long = describeAuthError(Exception('x' * 900));
    expect(long.length, 303);
    expect(long.endsWith('...'), isTrue);
  });
}
