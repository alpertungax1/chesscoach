import 'package:chesscoach/domain/models/analysis_models.dart';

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
      final line = analysis.primaryLine;
      final bestMove = line?.principalVariation.firstOrNull;
      if (bestMove == null || bestMove.trim().isEmpty) {
        continue;
      }
      final note = annotationByPly[move.ply]?.note;
      memories.add(
        LearnedPositionMemory(
          fen: move.fenBefore,
          phase: _phaseForMove(move.ply, move.fenBefore),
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

  GamePhase _phaseForMove(int ply, String fen) {
    if (ply <= 16) {
      return GamePhase.opening;
    }
    final pieceCount =
        fen.split(' ').first.replaceAll(RegExp(r'[^pnbrqkPNBRQK]'), '').length;
    if (pieceCount <= 10) {
      return GamePhase.endgame;
    }
    return GamePhase.middlegame;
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
