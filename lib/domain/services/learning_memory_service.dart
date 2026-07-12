import 'package:collection/collection.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/util/centipawn_loss.dart';
import 'package:chesscoach/util/chess_phase.dart';

class LearningMemoryService {
  const LearningMemoryService();

  List<LearnedPositionMemory> buildMemories({
    required List<ParsedMove> moves,
    required List<PositionAnalysis> analyses,
    required List<MoveAnnotation> annotations,
    required String source,
  }) {
    final annotationByPly = <int, MoveAnnotation>{
      for (final annotation in annotations) annotation.ply: annotation,
    };
    final memories = <LearnedPositionMemory>[];
    for (var index = 0;
        index < moves.length && index < analyses.length;
        index++) {
      final move = moves[index];
      final analysis = analyses[index];
      // Do not learn from book/theory fake scores.
      if (CentipawnLoss.isBookOrTheorySource(analysis.source)) {
        continue;
      }
      final line = analysis.primaryLine;
      final bestMove = line?.principalVariation.firstOrNull;
      if (bestMove == null || bestMove.trim().isEmpty) {
        continue;
      }
      // Prefer positions with real engine/cloud depth.
      if (analysis.depth < 8 && analysis.source != 'tablebase') {
        continue;
      }
      final note = annotationByPly[move.ply]?.note;
      memories.add(
        LearnedPositionMemory(
          fen: move.fenBefore,
          phase: ChessPhase.detect(fen: move.fenBefore, ply: move.ply),
          bestMove: bestMove,
          scoreCp: _scoreCp(line?.score),
          source: source,
          hitCount: 1,
          lastSeenAt: DateTime.now(),
          note: note,
        ),
      );
    }
    return memories;
  }

  int _scoreCp(EngineScore? score) {
    if (score == null) {
      return 0;
    }
    if (score.mate != null) {
      return score.mate!.isNegative ? -100000 : 100000;
    }
    return score.centipawns ?? 0;
  }
}
