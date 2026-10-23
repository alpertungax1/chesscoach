import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chesscoach/data/chessbase/cb_database.dart';
import 'package:chesscoach/data/chessbase/cb_game.dart';
import 'package:chesscoach/data/chessbase/cb_names.dart';
import 'package:chesscoach/data/chessbase/cb_pgn.dart';
import 'package:chesscoach/data/chessbase/cb_position.dart';
import 'package:chesscoach/data/chessbase/cb_tables.dart';
import 'package:chesscoach/domain/services/cbh_catalog.dart';
import 'package:chesscoach/domain/services/cbh_game_mapper.dart';
import 'package:chesscoach/domain/services/cbh_import_service.dart';
import 'package:chesscoach/domain/services/pgn_variation_tree.dart';
import 'package:dartchess/dartchess.dart' as chess;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixtureDirectory = Directory('test/fixtures/chessbase');
  final fixtureBase = '${fixtureDirectory.path}/fixture';
  late Map<String, dynamic> expected;

  setUpAll(() {
    expected = jsonDecode(
      File('${fixtureDirectory.path}/expected.json').readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  group('ChessBase native decoder', () {
    test('reads the fixture database and name tables', () {
      final database = CbDatabase.open(fixtureBase);
      final info = database.info();

      expect(info.games, 4);
      expect(info.players, 8);
      expect(info.tournaments, 4);
      expect(info.places, 4);
      expect(database.playerName(0), isNotEmpty);
      expect(database.tournamentName(0), isNotEmpty);
    });

    test('matches the reference decoder for all fixture games', () {
      final database = CbDatabase.open(fixtureBase);
      final expectedGames =
          (expected['games'] as List<dynamic>).cast<Map<String, dynamic>>();

      for (final item in expectedGames) {
        final index = item['fixtureIndex'] as int;
        final game = database.game(index);

        expect(game.ok, isTrue, reason: 'game $index');
        expect(game.white, item['white']);
        expect(game.black, item['black']);
        expect(game.tournament, item['tournament']);
        expect(game.place, item['place']);
        expect(game.annotator, item['annotator']);
        expect(game.source, item['source']);
        expect(game.result, item['result']);
        expect(game.size, item['size']);
        expect(game.consumed, item['consumed']);
        expect(game.plies, item['plies']);
        expect(game.mainPlies, item['mainPlies']);
        expect(game.startFen, item['startFen']);
        expect(game.header.variationCount, item['variationCount']);
        expect(game.header.eco.code, item['eco']);

        final moves = game.moves!;
        final uciLines = cbToUciLines(moves);
        expect(
          uciLines.first.moves,
          (item['uciMoves'] as List<dynamic>).cast<String>(),
          reason: 'main line of game $index',
        );
        final variationLines = uciLines.skip(1).toList();
        final expectedVariations = (item['variationLines'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        expect(variationLines.length, expectedVariations.length);
        for (var i = 0; i < variationLines.length; i++) {
          expect(variationLines[i].startPly, expectedVariations[i]['startPly']);
          expect(
            variationLines[i].moves,
            (expectedVariations[i]['moves'] as List<dynamic>).cast<String>(),
          );
        }

        // The reference starts numbering custom positions at 1. Preserve the
        // reference's SAN/tree golden while correcting that numbering from FEN.
        var expectedPgn = item['pgn'] as String;
        if (game.hasCustomStart) {
          final parts = expectedPgn.split('\n\n');
          final start = CbPosition(game.startFen);
          final body = parts[1].replaceAllMapped(
            RegExp(r'\b(\d+)(\.{1,3})'),
            (match) =>
                '${int.parse(match[1]!) + start.fullMove - 1}${match[2]}',
          );
          expectedPgn =
              '${parts[0]}\n\n${cbWrap(body.replaceAll('\n', ' ').trim())}\n';
        }
        expect(
          database.pgn(index),
          expectedPgn,
          reason: 'PGN of game $index',
        );
      }
    });

    test('dartchess can replay every imported main line', () {
      final database = CbDatabase.open(fixtureBase);
      final expectedGames =
          (expected['games'] as List<dynamic>).cast<Map<String, dynamic>>();

      for (final item in expectedGames) {
        final index = item['fixtureIndex'] as int;
        final game = database.game(index);
        final setup = chess.Setup.parseFen(game.startFen);
        chess.Position position = chess.Chess.fromSetup(setup);
        final uciMoves = cbMovesToUci(game.moves!);
        for (var ply = 0; ply < uciMoves.length; ply++) {
          final move = chess.NormalMove.fromUci(uciMoves[ply]);
          expect(
            position.isLegal(move),
            isTrue,
            reason: 'game $index ply $ply (${uciMoves[ply]})',
          );
          position = position.play(move);
        }
      }
    });

    test('decodes an explicit non-standard start position', () {
      final database = CbDatabase.open(fixtureBase);
      final game = database.game(2);

      expect(game.ok, isTrue);
      expect(game.hasCustomStart, isTrue);
      expect(game.startFen, contains(' w - - 0 47'));
      expect(game.startFen, isNot(cbStartFen));
      expect(game.plies, 76);
      expect(game.mainPlies, 34);
      expect(database.pgn(2).split('\n\n').last, startsWith('47.'));
    });

    test('PGN numbers a black-to-move start and its variation from FEN', () {
      final before = CbPosition(
        'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 47',
      );
      final move = CbMoveNode(
        move: const CbMove(from: 52, to: 36),
        before: before,
        ply: 0,
        streamOffset: 0,
        hasVariations: true,
      );
      move.variations = <CbMoveNode>[
        CbMoveNode(
          move: const CbMove(from: 50, to: 34),
          before: before,
          ply: 99, // Stream offset must not affect move numbering.
          streamOffset: 1,
          hasVariations: false,
        ),
      ];
      final pgn = cbBuildPgn(
        tags: const <MapEntry<String, String>>[],
        moves: <CbMoveNode>[move],
        result: '*',
      );
      expect(pgn.trim(), '47... e5 (47... c5) *');
    });

    test('slot order is file-major and pawn slots are stable', () {
      final position = CbPosition(cbStartFen);

      expect(position.slotSquare(cbWhite, cbRook, 0), 0); // a1
      expect(position.slotSquare(cbWhite, cbKnight, 0), 1); // b1
      expect(position.slotSquare(cbWhite, cbBishop, 0), 2); // c1
      expect(position.slotSquare(cbWhite, cbQueen, 0), 3); // d1
      expect(position.slotSquare(cbWhite, cbKing, 0), 4); // e1
      expect(position.slotSquare(cbWhite, cbPawn, 0), 8); // a2
      expect(position.slotSquare(cbWhite, cbPawn, 5), 13); // f2
      expect(position.slotSquare(cbWhite, cbPawn, 6), 14); // g2
      expect(position.slotSquare(cbBlack, cbPawn, 0), 48); // a7

      final afterE4 = position.copy()..apply(const CbMove(from: 12, to: 28));
      expect(afterE4.pawnSlot(28), 4);
      expect(afterE4.pawnSlot(12), -1);
      expect(afterE4.fen(), contains('4P3'));
    });

    test('SAN and castling follow standard rules', () {
      final opening = CbPosition(cbStartFen);
      expect(
        opening.toSan(const CbMove(from: 12, to: 28)),
        'e4',
      );

      final castling = CbPosition(
        'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1',
      );
      expect(castling.toSan(const CbMove(from: 4, to: 6)), 'O-O');
      expect(castling.toSan(const CbMove(from: 4, to: 2)), 'O-O-O');
    });

    test('Chess960 start block exposes rooks, kings and rights', () {
      const fen = 'bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w KQkq - 0 1';
      final board = _packBoard(fen.split(' ').first);
      final block = Uint8List(36);
      block[0] = 0; // kind: packed 24-byte board
      block[1] = 0; // white to move, no en-passant file
      block[2] = 0x0F; // Q K q k
      block[3] = 1; // move number low byte
      block.setRange(4, 28, board);
      block[28] = 6; // white king g1
      block[29] = 62; // black king g8
      block[30] = 7; // white king-side rook h1
      block[31] = 1; // white queen-side rook b1
      block[32] = 63; // black king-side rook h8
      block[33] = 57; // black queen-side rook b8
      block[34] = 0xFF;
      block[35] = 0xFF;

      final start = cbStartPositionFromRecord(block, 0, block.length);
      expect(start, isNotNull);
      expect(start!.fen, fen);
      expect(start.castling960, isNotNull);
      expect(start.castling960!.whiteKing, 6);
      expect(start.castling960!.blackKing, 62);
      expect(start.castling960!.whiteKingSideRook, 7);
      expect(start.castling960!.whiteQueenSideRook, 1);
      expect(start.castling960!.rights, 0xFFFF);
    });

    test('decodes Windows-1252 player names', () {
      final bytes = Uint8List(32 + 9 + 58);
      _writeLe32(bytes, 0, 1);
      _writeLe32(bytes, 4, 1);
      _writeLe32(bytes, 8, 0x499602D2);
      _writeLe32(bytes, 12, 58);
      bytes.setRange(32 + 9, 32 + 9 + 6, latin1.encode('Müller'));
      bytes.fillRange(32 + 9 + 6, 32 + 9 + 30, 0xFE);
      bytes.setRange(32 + 9 + 30, 32 + 9 + 30 + 4, utf8.encode('Hans'));
      bytes.fillRange(32 + 9 + 34, 32 + 9 + 58, 0xFE);

      final table = readCbNameTable(bytes, '.cbp');
      expect(table.magicOk, isTrue);
      expect(table.records, hasLength(1));
      expect(table.records.first.surname, 'Müller');
      expect(table.records.first.firstName, 'Hans');
      expect(cbPlayerName(table.records.first), 'Müller, Hans');
    });
  });

  group('CbhImportService', () {
    test('reads final, shared and out-of-order annotation blocks in both modes',
        () async {
      final temp = _annotatedFixture(fixtureDirectory);
      try {
        final base = '${temp.path}/sample';
        for (final database in <CbDatabase>[
          CbDatabase.open(base),
          CbDatabase.openIndex(base),
        ]) {
          expect(database.annotations(1), isEmpty);
          expect(database.annotations(2).single.text, 'Earlier comment');
          for (final index in <int>[0, 3]) {
            final annotation = database.annotations(index).single;
            expect(annotation.text, 'Final {comment}');
            expect(annotation.offset, 65);
          }
        }
        File('$base.cba').deleteSync();
        expect(CbDatabase.openIndex(base).annotations(3), isEmpty);
      } finally {
        await _deleteTemp(temp);
      }
    });

    test('preserves annotations consistently in batch and full PGN exports',
        () async {
      final temp = _annotatedFixture(fixtureDirectory);
      try {
        const service = CbhImportService();
        final path = '${temp.path}/sample.cbh';
        final result =
            await service.convertToPgn(path, includeAnnotations: true);
        final batch = await service.readGames(
          path,
          const <int>[0, 1, 2, 3],
          includeAnnotations: true,
        );
        expect(result.stats.annotationBlocks, 3);
        for (var index = 0; index < 4; index++) {
          expect(result.games[index].pgn, batch.games[index].pgn);
          expect(result.games[index].annotationTexts,
              batch.games[index].annotationTexts);
        }
        expect(result.rawPgn, contains('{ Final comment }'));
        expect(File(result.exportedPgnPath).readAsStringSync(), result.rawPgn);
        final parsed = chess.PgnGame.parsePgn(result.games.last.pgn);
        expect(parsed.moves.children, isNotEmpty);
        final withoutNotes = await service.convertToPgn(path);
        expect(withoutNotes.stats.annotationBlocks, 0);
        expect(withoutNotes.rawPgn, isNot(contains('Final comment')));
      } finally {
        await _deleteTemp(temp);
      }
    });

    test('skips a broken disk record and continues exporting later games',
        () async {
      final temp = _annotatedFixture(fixtureDirectory);
      try {
        final headerFile = File('${temp.path}/sample.cbh');
        final bytes = headerFile.readAsBytesSync();
        ByteData.sublistView(bytes).setUint32(47, 0x3fffffff);
        headerFile.writeAsBytesSync(bytes);
        final result =
            await const CbhImportService().convertToPgn(headerFile.path);
        expect(result.games.map((game) => game.index), <int>[1, 2, 3]);
        expect(result.stats.skippedGames, 1);
        expect(result.warnings.single, contains('#0 okunamadi'));
        expect(File(result.exportedPgnPath).readAsStringSync(),
            contains('[GameIndex "3"]'));
      } finally {
        await _deleteTemp(temp);
      }
    });

    test('imports the fixture natively and writes a PGN file', () async {
      final temp = Directory.systemTemp.createTempSync('chesscoach_cb_');
      try {
        for (final extension in <String>['cbh', 'cbg', 'cbp', 'cbt', 'cbe']) {
          File('${fixtureDirectory.path}/fixture.$extension').copySync(
            '${temp.path}/sample.$extension',
          );
        }

        const service = CbhImportService();
        final family = await service.inspectDatabaseFamily(
          '${temp.path}/sample.cbh',
        );
        expect(family.existingExtensions, contains('cbg'));
        expect(family.missingExtensions, isNot(contains('cbg')));
        expect(family.gameCount, 4);

        final limited = await service.convertToPgn(
          '${temp.path}/sample.cbh',
          maxGames: 2,
        );
        expect(limited.games, hasLength(2));
        expect(limited.stats.totalGames, 4);
        expect(limited.stats.importedGames, 2);

        final result = await service.convertToPgn('${temp.path}/sample.cbh');
        expect(result.games, hasLength(4));
        expect(result.rawPgnOmitted, isFalse);
        expect(result.rawPgn, contains('[Event "London2"]'));
        expect(result.stats.importedGames, 4);
        expect(result.stats.skippedGames, 0);
        expect(result.stats.recoveredGames, 0);
        expect(result.stats.chess960Games, 0);
        expect(result.stats.mainPlies, 87 + 72 + 34 + 61);
        expect(result.stats.totalPlies, 87 + 246 + 76 + 61);
        expect(File(result.exportedPgnPath).existsSync(), isTrue);
        expect(
          File(result.exportedPgnPath).readAsStringSync(),
          contains('[GameIndex "3"]'),
        );

        final variationGame = result.games[1];
        expect(variationGame.uciMoves, hasLength(72));
        expect(variationGame.variations, isNotEmpty);
        expect(variationGame.plyCount, 246);
        expect(variationGame.mainPlyCount, 72);
      } finally {
        await _deleteTemp(temp);
      }
    });

    test('reports a missing .cbg companion', () async {
      final temp = Directory.systemTemp.createTempSync('chesscoach_cb_');
      try {
        File('${fixtureDirectory.path}/fixture.cbh')
            .copySync('${temp.path}/lonely.cbh');

        const service = CbhImportService();
        final family = await service.inspectDatabaseFamily(
          '${temp.path}/lonely.cbh',
        );
        expect(family.existingExtensions, contains('cbh'));
        expect(family.missingExtensions, contains('cbg'));
        await expectLater(
          service.convertToPgn('${temp.path}/lonely.cbh'),
          throwsA(isA<CbhImportException>()),
        );
      } finally {
        await _deleteTemp(temp);
      }
    });
  });

  group('ChessBase catalog', () {
    test('lists headers and filters without decoding every move', () async {
      final page = readCbCatalogSync(
        cbhPath: '$fixtureBase.cbh',
        pageSize: 10,
      );
      expect(page.gameCount, 4);
      expect(page.matchCount, 4);
      expect(page.entries, hasLength(4));
      expect(page.entries.first.white, 'Bird, Henry Edward');
      expect(page.entries.first.eco, 'C66');
      expect(page.entries.first.fullMoves, greaterThan(0));

      final filtered = readCbCatalogSync(
        cbhPath: '$fixtureBase.cbh',
        query: 'Anderssen',
        result: '1-0',
      );
      expect(filtered.matchCount, 1);
      expect(filtered.entries.single.black, 'Anderssen, Adolf');

      final eco = readCbCatalogSync(
        cbhPath: '$fixtureBase.cbh',
        eco: 'B',
      );
      expect(eco.entries, isNotEmpty);
      expect(
        eco.entries.every((entry) => entry.eco.startsWith('B')),
        isTrue,
      );
    });

    test('reads one record from disk and keeps the main line', () async {
      final indexed = CbDatabase.openIndex('$fixtureBase.cbh');
      final full = CbDatabase.open('$fixtureBase.cbh');
      final fromDisk = indexed.game(1);
      final fromMemory = full.game(1);
      expect(fromDisk.ok, isTrue);
      expect(fromDisk.plies, fromMemory.plies);
      expect(fromDisk.mainPlies, fromMemory.mainPlies);
      expect(
        cbMovesToUci(fromDisk.moves!),
        cbMovesToUci(fromMemory.moves!),
      );

      const service = CbhImportService();
      final batch = await service.readGames(
        '$fixtureBase.cbh',
        const <int>[1],
        includeAnnotations: true,
      );
      expect(batch.games, hasLength(1));
      expect(batch.games.single.uciMoves, hasLength(72));
      expect(batch.games.single.variations, isNotEmpty);
      expect(File(batch.exportedPgnPath).existsSync(), isTrue);
    });

    test('builds a variation tree from the decoded PGN', () {
      final database = CbDatabase.open('$fixtureBase.cbh');
      final tree = variationTreeFromPgn(database.pgn(1));
      expect(tree, isNotEmpty);
      expect(
        tree.values.every((nodes) => nodes.isNotEmpty),
        isTrue,
      );
      final flat = tree.values.expand((nodes) => nodes).first.move;
      expect(flat.san, isNotEmpty);
      expect(flat.uci, isNotEmpty);
    });
  });

  group('CBH game mapper', () {
    const valid = CbhStructuredGame(
      headers: <String, String>{
        'White': 'A',
        'Black': 'B',
        'Result': '1-0',
        'PlyCount': '2',
      },
      uciMoves: <String>['e2e4', 'e7e5'],
      pgn: '[Event "T"]\n\n1. e4 e5 1-0\n',
      plyCount: 2,
      mainPlyCount: 2,
      index: 3,
    );
    const invalid = CbhStructuredGame(
      headers: <String, String>{'White': 'C', 'Black': 'D'},
      uciMoves: <String>['e2e5'],
      pgn: '[Event "Bad"]\n\n1. e5 0-1\n',
      index: 4,
    );

    test('maps legal moves and skips one malformed game', () {
      final debugLines = <String>[];
      final stored = storedGamesFromCbhGames(
        const <CbhStructuredGame>[valid, invalid],
        debugLines: debugLines,
      );

      expect(stored, hasLength(1));
      expect(stored.single.title, 'A - B');
      expect(stored.single.moves.map((move) => move.san), <String>['e4', 'e5']);
      expect(stored.single.moves.first.ply, 1);
      expect(stored.single.moves.first.whiteMove, isTrue);
      expect(stored.single.moves.last.whiteMove, isFalse);
      expect(debugLines.join('\n'), contains('#4 atlandi'));
      expect(debugLines.join('\n'), contains('1 oyun uygulama tarafinda'));
    });

    test('throws when every game is malformed', () {
      expect(
        () => storedGamesFromCbhGames(const <CbhStructuredGame>[invalid]),
        throwsA(isA<CbhImportException>()),
      );
    });
  });
}

Future<void> _deleteTemp(Directory directory) async {
  for (var attempt = 0; attempt < 5; attempt++) {
    try {
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
      return;
    } on FileSystemException {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}

Directory _annotatedFixture(Directory fixtures) {
  final temp = Directory.systemTemp.createTempSync('chesscoach_cba_');
  for (final extension in <String>['cbh', 'cbg', 'cbp', 'cbt', 'cbe']) {
    File('${fixtures.path}/fixture.$extension')
        .copySync('${temp.path}/sample.$extension');
  }
  final headerFile = File('${temp.path}/sample.cbh');
  final headers = headerFile.readAsBytesSync();
  final data = ByteData.sublistView(headers);
  const offsets = <int>[64, 0, 16, 64];
  for (var index = 0; index < offsets.length; index++) {
    data.setUint32(
        cbDatabaseHeaderSize + index * cbRecordSize + 5, offsets[index]);
  }
  headerFile.writeAsBytesSync(headers);
  final annotations = Uint8List(96);
  final earlier = latin1.encode('Earlier comment');
  final last = latin1.encode('Final {comment}');
  annotations.setRange(17, 17 + earlier.length, earlier);
  annotations.setRange(65, 65 + last.length, last);
  File('${temp.path}/sample.cba').writeAsBytesSync(annotations);
  return temp;
}

Uint8List _packBoard(String placement) {
  final squares = List<int>.filled(64, 0);
  var rank = 7;
  var file = 0;
  for (final char in placement.split('')) {
    if (char == '/') {
      rank--;
      file = 0;
      continue;
    }
    final digit = int.tryParse(char);
    if (digit != null) {
      file += digit;
      continue;
    }
    final lower = char.toLowerCase();
    final type = <String, int>{
      'p': 6,
      'n': 3,
      'b': 4,
      'r': 5,
      'q': 2,
      'k': 1,
    }[lower]!;
    squares[file * 8 + rank] = char == lower ? type + 8 : type;
    file++;
  }

  final out = Uint8List(24);
  var bit = 0;
  for (final code in squares) {
    void writeBit(int value) {
      final byte = bit >> 3;
      final offset = 7 - (bit & 7);
      if (value != 0) {
        out[byte] |= 1 << offset;
      }
      bit++;
    }

    if (code == 0) {
      writeBit(0);
      continue;
    }
    writeBit(1);
    for (var i = 3; i >= 0; i--) {
      writeBit((code >> i) & 1);
    }
  }
  return out;
}

void _writeLe32(Uint8List bytes, int offset, int value) {
  bytes[offset] = value & 0xFF;
  bytes[offset + 1] = (value >> 8) & 0xFF;
  bytes[offset + 2] = (value >> 16) & 0xFF;
  bytes[offset + 3] = (value >> 24) & 0xFF;
}
