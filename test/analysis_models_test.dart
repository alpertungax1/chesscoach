import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';

void main() {
  test('stored game roundtrip json korur', () {
    const game = StoredGame(
      id: 7,
      title: 'Roundtrip',
      pgn: '[Event "Test"]',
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
      headers: <String, String>{'White': 'A', 'Black': 'B'},
      result: '1-0',
      opening: OpeningMatch(
        name: 'Italian Game',
        variation: 'Giuoco Piano',
        eco: 'C50',
        moveDepth: 6,
      ),
      summary: GameAnalysisSummary(
        summary: 'Test',
        insights: <CoachingInsight>[
          CoachingInsight(title: 'T1', body: 'B1', priority: 1),
        ],
        nextGameRules: <String>['Rule'],
        trainingFocus: <String>['Focus'],
        confidenceNote: 'Note',
      ),
    );

    final decoded = StoredGame.fromJson(game.toJson());
    expect(decoded.id, game.id);
    expect(decoded.moves.first.uci, 'e2e4');
    expect(decoded.summary?.insights.first.title, 'T1');
    expect(decoded.opening?.eco, 'C50');
  });
}
