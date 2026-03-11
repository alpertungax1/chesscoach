import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/coach_service.dart';

void main() {
  test('blunder iceren oyunda koçluk ozeti uretir', () {
    const service = RuleBasedCoachService();
    const game = StoredGame(
      id: 1,
      title: 'Test',
      pgn: '*',
      moves: <ParsedMove>[
        ParsedMove(
          ply: 1,
          san: 'e4',
          uci: 'e2e4',
          fenBefore: kStartFen,
          fenAfter: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
          whiteMove: true,
        ),
      ],
      headers: <String, String>{},
    );

    final summary = service.buildSummary(
      game: game,
      annotations: const <MoveAnnotation>[
        MoveAnnotation(
          ply: 1,
          san: 'e4',
          uci: 'e2e4',
          phase: GamePhase.opening,
          severity: AnnotationSeverity.blunder,
          evalBefore: 110,
          evalAfter: -210,
          centipawnLoss: 320,
          note: 'kritik kayip',
        ),
      ],
      opening: const OpeningMatch(
        name: 'Italian Game',
        variation: 'Giuoco Piano',
        eco: 'C50',
        moveDepth: 6,
      ),
    );

    expect(summary.summary, isNotEmpty);
    expect(summary.insights, isNotEmpty);
    expect(summary.trainingFocus, isNotEmpty);
  });
}
