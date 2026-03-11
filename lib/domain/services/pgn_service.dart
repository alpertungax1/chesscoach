import 'package:dartchess/dartchess.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';

class PgnImportService {
  const PgnImportService();

  StoredGame importSingleGame(String rawPgn) {
    final game = PgnGame.parsePgn(rawPgn);
    var position = PgnGame.startingPosition(game.headers);
    final moves = <ParsedMove>[];
    var ply = 1;

    for (final node in game.moves.mainline()) {
      final move = position.parseSan(node.san);
      if (move == null) {
        throw FormatException('Gecersiz SAN hamlesi: ${node.san}');
      }

      final fenBefore = position.fen;
      final next = position.play(move);
      moves.add(
        ParsedMove(
          ply: ply,
          san: node.san,
          uci: move.uci,
          fenBefore: fenBefore,
          fenAfter: next.fen,
          whiteMove: position.turn == Side.white,
        ),
      );
      position = next;
      ply++;
    }

    final headers = <String, String>{};
    for (final entry in game.headers.entries) {
      headers[entry.key] = entry.value;
    }

    final title = '${headers['White'] ?? 'White'} vs ${headers['Black'] ?? 'Black'}';

    return StoredGame(
      id: null,
      title: title,
      pgn: rawPgn,
      moves: moves,
      headers: headers,
      result: headers['Result'],
    );
  }
}

