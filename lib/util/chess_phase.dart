import 'package:chesscoach/domain/models/analysis_models.dart';

/// Shared phase detection for annotations, memory, puzzles, and progress.
class ChessPhase {
  const ChessPhase._();

  /// Prefer material + queens when FEN is available; otherwise fall back to ply.
  static GamePhase detect({String? fen, int? ply}) {
    if (fen != null && fen.trim().isNotEmpty) {
      final fromFen = _fromMaterial(fen);
      if (fromFen != null) {
        return fromFen;
      }
    }
    if (ply != null) {
      if (ply <= 16) {
        return GamePhase.opening;
      }
      if (ply <= 60) {
        return GamePhase.middlegame;
      }
      return GamePhase.endgame;
    }
    return GamePhase.middlegame;
  }

  static GamePhase? _fromMaterial(String fen) {
    final board = fen.split(' ').first;
    if (board.isEmpty) {
      return null;
    }
    var nonKingPieces = 0;
    var hasQueen = false;
    for (final code in board.codeUnits) {
      final ch = String.fromCharCode(code);
      if (ch == 'k' || ch == 'K' || ch == '/' || (code >= 48 && code <= 57)) {
        continue;
      }
      if (ch == 'q' || ch == 'Q') {
        hasQueen = true;
      }
      nonKingPieces++;
    }
    // Early game: many pieces still on board and queens present.
    if (nonKingPieces >= 24 && hasQueen) {
      return GamePhase.opening;
    }
    if (nonKingPieces <= 10 || !hasQueen && nonKingPieces <= 14) {
      return GamePhase.endgame;
    }
    return GamePhase.middlegame;
  }

  static int moveStepFromPly(int ply) => (ply + 1) ~/ 2;
}
