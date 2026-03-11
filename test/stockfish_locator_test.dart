import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/engine/stockfish_locator.dart';

void main() {
  test('locator platform icin goreli yol uretir', () {
    final location = StockfishLocator.locate();
    expect(location.expectedRelativePath, contains('stockfish'));
    expect(location.candidates, isNotEmpty);
  });
}
