import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/engine/uci_parser.dart';

void main() {
  test('uci info satiri ayrisir', () {
    final parser = UciParser();
    final result =
        parser.parseInfo('info depth 18 seldepth 21 multipv 2 score cp 34 pv e2e4 e7e5 g1f3');

    expect(result, isNotNull);
    expect(result!.depth, 18);
    expect(result.multiPv, 2);
    expect(result.score.centipawns, 34);
    expect(result.pv.first, 'e2e4');
  });

  test('bestmove ayrisir', () {
    final parser = UciParser();
    expect(parser.parseBestMove('bestmove e2e4 ponder e7e5'), 'e2e4');
  });

  test('lowerbound skor satirini yok sayar', () {
    final parser = UciParser();
    final result = parser.parseInfo(
      'info depth 18 multipv 1 score cp 40 lowerbound pv e2e4',
    );
    expect(result, isNull);
  });
}

