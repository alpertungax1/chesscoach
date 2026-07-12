import 'package:dartchess/dartchess.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';

class PgnImportException implements Exception {
  const PgnImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PgnImportService {
  const PgnImportService();

  static const String samplePgn = '''
[Event "ChessCoach Ornek Oyun"]
[Site "Yerel"]
[Date "2026.03.11"]
[Round "-"]
[White "Ornek Beyaz"]
[Black "Ornek Siyah"]
[Result "1-0"]
[WhiteElo "1450"]
[BlackElo "1480"]

1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. c3 Nf6 5. d3 d6 6. O-O O-O 7. Re1 a6 8. Bb3
Ba7 9. Nbd2 h6 10. Nf1 Re8 11. h3 Be6 12. Ng3 d5 13. exd5 Bxd5 14. Bxd5 Qxd5
15. Nh4 Rad8 16. Nhf5 Qxd3 17. Qxd3 Rxd3 18. Bxh6 gxh6 19. Nxh6+ Kf8 20. Nhf5
Rd2 21. Re2 Red8 22. Rae1 Rxe2 23. Rxe2 Rd1+ 24. Kh2 Nd5 25. Nh5 Nf4 26. Nxf4
exf4 27. h4 Rf1 28. h5 Rxf2 29. Rxf2 Bxf2 30. h6 Kg8 31. Kh3 Kh7 32. Kg4 Be3
33. Kg5 f3+ 34. Nxe3 f2 35. Kf6 Kxh6 36. Kxf7 Ne5+ 37. Ke6 Nc4 38. Nf1 Nxb2
39. g4 Kg5 40. Kd7 c5 41. Kc7 b5 42. Kb6 Na4+ 43. Kxa6 Nxc3 44. a3 b4 45. axb4
cxb4 46. Ka5 b3 47. Kb4 b2 48. Nd2 Ne4 49. Nxe4+ Kxg4 50. Nxf2+ 1-0
''';

  StoredGame importSingleGame(String rawPgn) {
    final normalized = rawPgn.trim();
    if (normalized.isEmpty) {
      throw const PgnImportException('PGN dosyasi bos görünüyor.');
    }

    final game = PgnGame.parsePgn(rawPgn);
    var position = PgnGame.startingPosition(game.headers);
    final moves = <ParsedMove>[];
    var ply = 1;

    for (final node in game.moves.mainline()) {
      final move = position.parseSan(node.san);
      if (move == null) {
        throw PgnImportException(
          'PGN ayrıştırılamadi. `${node.san}` hamlesi gecersiz veya eksik görünüyor.',
        );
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

    final title =
        '${headers['White'] ?? 'Beyaz'} - ${headers['Black'] ?? 'Siyah'}';

    if (moves.isEmpty) {
      throw const PgnImportException(
        'PGN okundu ama oynanmis hamle bulunamadi. Analiz icin en az bir hamle gerekli.',
      );
    }

    return StoredGame(
      id: null,
      title: title,
      pgn: rawPgn,
      moves: moves,
      headers: headers,
      result: headers['Result'],
    );
  }

  PgnImportBatchResult importGamesWithReport(String rawPgn) {
    final normalized = rawPgn.replaceAll('\r\n', '\n').trim();
    if (normalized.isEmpty) {
      throw const PgnImportException('PGN dosyasi bos görünüyor.');
    }

    final chunks = _splitMultiGamePgn(normalized);
    if (chunks.length <= 1) {
      return PgnImportBatchResult(
        games: <StoredGame>[importSingleGame(rawPgn)],
        detectedChunks: 1,
        skippedChunks: 0,
      );
    }

    final games = <StoredGame>[];
    var skippedChunks = 0;
    for (final chunk in chunks) {
      if (chunk.isEmpty) {
        continue;
      }
      try {
        games.add(importSingleGame(chunk));
      } on PgnImportException {
        skippedChunks++;
      }
    }

    if (games.isEmpty) {
      throw const PgnImportException(
        'PGN icinde ice aktarilabilir oyun bulunamadi.',
      );
    }

    return PgnImportBatchResult(
      games: games,
      detectedChunks: chunks.length,
      skippedChunks: skippedChunks,
    );
  }

  /// Split multi-game PGN: prefer `[Event "`, else blank-line + tag blocks.
  List<String> _splitMultiGamePgn(String normalized) {
    final eventMatches = RegExp(
      r'^\[Event\s+"',
      multiLine: true,
    ).allMatches(normalized).toList();

    if (eventMatches.length > 1) {
      final chunks = <String>[];
      for (var index = 0; index < eventMatches.length; index++) {
        final start = eventMatches[index].start;
        final end = index + 1 < eventMatches.length
            ? eventMatches[index + 1].start
            : normalized.length;
        final chunk = normalized.substring(start, end).trim();
        if (chunk.isNotEmpty) {
          chunks.add(chunk);
        }
      }
      return chunks;
    }

    // No/multiple Event tags: split on blank lines before a tag block.
    final blankSplit = normalized
        .split(RegExp(r'\n[ \t]*\n(?=\[)'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty && part.startsWith('['))
        .toList();
    if (blankSplit.length > 1) {
      return blankSplit;
    }

    return <String>[normalized];
  }

  List<StoredGame> importGames(String rawPgn) {
    return importGamesWithReport(rawPgn).games;
  }
}

class PgnImportBatchResult {
  const PgnImportBatchResult({
    required this.games,
    required this.detectedChunks,
    required this.skippedChunks,
  });

  final List<StoredGame> games;
  final int detectedChunks;
  final int skippedChunks;
}
