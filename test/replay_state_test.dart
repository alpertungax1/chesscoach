import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/application/state/replay_timing.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

void main() {
  const first = ParsedMove(
    ply: 1,
    san: 'e4',
    uci: 'e2e4',
    fenBefore: kStartFen,
    fenAfter: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
    whiteMove: true,
  );
  const second = ParsedMove(
    ply: 2,
    san: 'e5',
    uci: 'e7e5',
    fenBefore: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
    fenAfter: 'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
    whiteMove: false,
  );
  const game = StoredGame(
    id: 1,
    title: 'Replay',
    pgn: '1. e4 e5',
    moves: <ParsedMove>[first, second],
    headers: <String, String>{},
  );

  test('replay cursor follows the main line', () {
    const state = AnalysisState(game: game, currentPly: 1);
    expect(state.replayPly, 1);
    expect(state.replayMaxPly, 2);
    expect(state.canReplayBackward, isTrue);
    expect(state.canReplayForward, isTrue);
    expect(state.isAtVariationEnd, isFalse);
    expect(state.replayProgress, 0.5);
  });

  test('variation cursor stops at the branch end instead of jumping back', () {
    const state = AnalysisState(
      game: game,
      currentPly: 1,
      manualLine: <ParsedMove>[second],
      currentManualPly: 1,
    );
    expect(state.replayPly, 2);
    expect(state.replayMaxPly, 2);
    expect(state.canReplayForward, isFalse);
    expect(state.isAtVariationEnd, isTrue);
    expect(state.replayProgress, 1);
  });

  test('replay speed mapping is bounded and cycles', () {
    expect(replayIntervalForSpeed(1), const Duration(milliseconds: 850));
    expect(replayIntervalForSpeed(2), const Duration(milliseconds: 425));
    expect(replayIntervalForSpeed(0), const Duration(milliseconds: 850));
    expect(replayIntervalForSpeed(100), const Duration(milliseconds: 120));
    expect(nextReplaySpeed(1), 1.5);
    expect(nextReplaySpeed(3), 0.5);
    expect(replaySpeedLabel(1), '1x');
    expect(replaySpeedLabel(1.5), '1.5x');
  });
}
