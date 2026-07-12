import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/util/player_side_filter.dart';

void main() {
  StoredGame game({
    required String white,
    required String black,
  }) {
    return StoredGame(
      id: 1,
      title: '$white - $black',
      pgn: '',
      moves: <ParsedMove>[
        const ParsedMove(
          ply: 1,
          san: 'e4',
          uci: 'e2e4',
          fenBefore: kStartFen,
          fenAfter: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
          whiteMove: true,
        ),
        const ParsedMove(
          ply: 2,
          san: 'e5',
          uci: 'e7e5',
          fenBefore:
              'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
          fenAfter:
              'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
          whiteMove: false,
        ),
      ],
      headers: <String, String>{
        'White': white,
        'Black': black,
      },
    );
  }

  const annotations = <MoveAnnotation>[
    MoveAnnotation(
      ply: 1,
      san: 'e4',
      uci: 'e2e4',
      phase: GamePhase.opening,
      severity: AnnotationSeverity.good,
      evalBefore: 0,
      evalAfter: 20,
      centipawnLoss: 0,
      note: 'w',
    ),
    MoveAnnotation(
      ply: 2,
      san: 'e5',
      uci: 'e7e5',
      phase: GamePhase.opening,
      severity: AnnotationSeverity.mistake,
      evalBefore: 20,
      evalAfter: 40,
      centipawnLoss: 80,
      note: 'b',
    ),
  ];

  test('filters to white player moves', () {
    final filtered = PlayerSideFilter.filterAnnotations(
      game: game(white: 'alice', black: 'bob'),
      annotations: annotations,
      playerUsername: 'alice',
    );
    expect(filtered.length, 1);
    expect(filtered.single.ply, 1);
  });

  test('filters to black player moves', () {
    final filtered = PlayerSideFilter.filterAnnotations(
      game: game(white: 'alice', black: 'bob'),
      annotations: annotations,
      playerUsername: 'bob',
    );
    expect(filtered.length, 1);
    expect(filtered.single.ply, 2);
  });

  test('unknown player keeps all annotations', () {
    final filtered = PlayerSideFilter.filterAnnotations(
      game: game(white: 'alice', black: 'bob'),
      annotations: annotations,
      playerUsername: 'carol',
    );
    expect(filtered.length, 2);
  });
}
