import 'package:dartchess/dartchess.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/cbh_import_service.dart';

/// Converts one decoded ChessBase game into the app's stored-game model.
///
/// Throws [CbhImportException] when a UCI move is empty, malformed or illegal
/// for the position. Call [storedGamesFromCbhGames] to import a batch while
/// skipping such games.
StoredGame storedGameFromCbhGame(CbhStructuredGame game) {
  final headers = Map<String, String>.from(game.headers);
  final setup = headers['FEN'] != null
      ? Setup.parseFen(headers['FEN']!)
      : Setup.parseFen(kStartFen);
  Position position = Chess.fromSetup(setup);
  final moves = <ParsedMove>[];

  for (var index = 0; index < game.uciMoves.length; index++) {
    final uci = game.uciMoves[index].trim();
    if (uci.isEmpty) {
      throw CbhImportException(
        'CBH oyunu ${index + 1}. hamlede bos UCI iceriyor.',
      );
    }
    final Move move;
    try {
      move = NormalMove.fromUci(uci);
    } catch (_) {
      throw CbhImportException(
        'CBH oyunu ${index + 1}. hamlede gecersiz UCI: $uci',
      );
    }
    if (!position.isLegal(move)) {
      throw CbhImportException(
        'CBH oyunu ${index + 1}. hamlede yasadisi UCI: $uci',
      );
    }
    final fenBefore = position.fen;
    final (nextPosition, san) = position.makeSan(move);
    moves.add(
      ParsedMove(
        ply: index + 1,
        san: san,
        uci: uci,
        fenBefore: fenBefore,
        fenAfter: nextPosition.fen,
        whiteMove: position.turn == Side.white,
      ),
    );
    position = nextPosition;
  }

  return StoredGame(
    id: null,
    title: '${headers['White'] ?? 'Beyaz'} - ${headers['Black'] ?? 'Siyah'}',
    pgn: game.pgn,
    moves: moves,
    headers: headers,
    result: headers['Result'],
  );
}

/// Maps decoded games, skipping games the app cannot replay.
///
/// A single malformed game must not abort an otherwise valid database import.
/// Every skipped game is described in [debugLines] (when provided). If no game
/// at all can be replayed, a [CbhImportException] is thrown.
List<StoredGame> storedGamesFromCbhGames(
  List<CbhStructuredGame> games, {
  List<String>? debugLines,
}) {
  final stored = <StoredGame>[];
  for (final game in games) {
    try {
      stored.add(storedGameFromCbhGame(game));
    } on CbhImportException catch (error) {
      debugLines?.add('CBH oyun #${game.index} atlandi: ${error.message}');
    } catch (error) {
      debugLines?.add('CBH oyun #${game.index} atlandi: $error');
    }
  }
  if (stored.isEmpty) {
    throw const CbhImportException(
      'CBH oyunlari okundu ancak dartchess tarafindan gecerli bulunan '
      'oyun olmadi. Ayrintilar icin import gunlugune bakin.',
    );
  }
  if (stored.length != games.length) {
    debugLines?.add(
      'CBH: ${games.length - stored.length} oyun uygulama tarafinda atlandi.',
    );
  }
  return stored;
}
