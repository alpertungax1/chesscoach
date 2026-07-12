import 'package:chesscoach/domain/models/analysis_models.dart';

/// Filters annotations to the user's side of the board using PGN headers.
class PlayerSideFilter {
  const PlayerSideFilter._();

  /// Returns annotations played by [playerUsername] when the side can be
  /// resolved from White/Black headers. If ambiguous, returns all annotations.
  static List<MoveAnnotation> filterAnnotations({
    required StoredGame game,
    required List<MoveAnnotation> annotations,
    String? playerUsername,
  }) {
    final side = resolvePlayerIsWhite(game, playerUsername);
    if (side == null) {
      return annotations;
    }

    final moveByPly = <int, ParsedMove>{
      for (final move in game.moves) move.ply: move,
    };

    return annotations.where((annotation) {
      final move = moveByPly[annotation.ply];
      if (move == null) {
        return false;
      }
      return move.whiteMove == side;
    }).toList();
  }

  /// `true` if user is White, `false` if Black, `null` if unknown/both/none.
  static bool? resolvePlayerIsWhite(StoredGame game, String? playerUsername) {
    final user = playerUsername?.trim().toLowerCase();
    if (user == null || user.isEmpty) {
      return null;
    }

    final white = (game.headers['White'] ?? '').trim().toLowerCase();
    final black = (game.headers['Black'] ?? '').trim().toLowerCase();
    final playsWhite = white.isNotEmpty && _matches(white, user);
    final playsBlack = black.isNotEmpty && _matches(black, user);
    if (playsWhite && !playsBlack) {
      return true;
    }
    if (playsBlack && !playsWhite) {
      return false;
    }
    return null;
  }

  static bool _matches(String headerName, String user) {
    if (headerName == user) {
      return true;
    }
    // Chess.com / Lichess often use bare usernames.
    return headerName.contains(user) || user.contains(headerName);
  }
}
