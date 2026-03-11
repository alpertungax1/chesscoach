import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/domain/services/pgn_service.dart';

void main() {
  const service = PgnImportService();

  test('bos pgn icin kullanici dostu hata verir', () {
    expect(
      () => service.importSingleGame('   '),
      throwsA(
        isA<PgnImportException>().having(
          (error) => error.message,
          'message',
          contains('bos'),
        ),
      ),
    );
  });

  test('hamlesiz pgn icin hata verir', () {
    expect(
      () => service.importSingleGame('[Event "Test"]'),
      throwsA(
        isA<PgnImportException>().having(
          (error) => error.message,
          'message',
          contains('hamle'),
        ),
      ),
    );
  });
}
