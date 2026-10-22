/// Read-only view of a ChessBase database on disk.
///
/// A database is a base name plus sibling files:
///
///   `<base>.cbh`  46-byte game headers (one per game)
///   `<base>.cbg`  game records (move streams)
///   `<base>.cba`  annotation text blocks (partially decoded)
///   `<base>.cbp`  player name table
///   `<base>.cbt`  tournament name table
///   `<base>.cbe`  place/source name table
///
/// The decoder is the Dart port of the verified `chessbase-format` library.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:chesscoach/data/chessbase/cb_annotations.dart';
import 'package:chesscoach/data/chessbase/cb_game.dart';
import 'package:chesscoach/data/chessbase/cb_names.dart';
import 'package:chesscoach/data/chessbase/cb_pgn.dart';
import 'package:chesscoach/data/chessbase/cb_position.dart';

const List<String> cbKnownExtensions = <String>[
  '.cbh',
  '.cbg',
  '.cba',
  '.cbp',
  '.cbt',
  '.cbe',
  '.cbj',
  '.cib',
  '.cib2',
  '.cko',
  '.cbm',
  '.cbtt',
];

String cbNormalizeBasePath(String path) {
  final lower = path.toLowerCase();
  for (final extension in cbKnownExtensions) {
    if (lower.endsWith(extension)) {
      return path.substring(0, path.length - extension.length);
    }
  }
  return path;
}

class CbDatabaseInfo {
  const CbDatabaseInfo({
    required this.basePath,
    required this.games,
    required this.headerBytes,
    required this.gameFileBytes,
    required this.dbHeader,
    required this.players,
    required this.tournaments,
    required this.places,
    required this.files,
  });

  final String basePath;
  final int games;
  final int headerBytes;
  final int gameFileBytes;
  final List<int> dbHeader;
  final int players;
  final int tournaments;
  final int places;
  final Map<String, int> files;
}

class CbGame {
  const CbGame({
    required this.index,
    required this.ok,
    required this.header,
    required this.white,
    required this.black,
    required this.tournament,
    required this.place,
    required this.annotator,
    required this.source,
    required this.result,
    required this.size,
    required this.consumed,
    required this.plies,
    required this.mainPlies,
    required this.recovered,
    required this.startFen,
    required this.startCastling,
    required this.moves,
    required this.nodes,
    this.reason,
  });

  final int index;
  final bool ok;
  final String? reason;
  final CbGameHeader header;
  final String white;
  final String black;
  final String tournament;
  final String place;
  final String annotator;
  final String source;
  final String result;
  final int size;
  final int consumed;
  final int plies;
  final int mainPlies;
  final bool recovered;
  final String startFen;
  final CbCastling960? startCastling;
  final List<CbMoveNode>? moves;
  final int nodes;

  bool get isChess960 => startCastling != null;
  bool get hasCustomStart => startFen != cbStartFen;
}

class CbDatabase {
  CbDatabase._(
    this.basePath,
    this.cbh,
    this.cbg, {
    required this.recover,
    required this.maxNodes,
  }) : count = cbGameCount(cbh);

  factory CbDatabase.open(
    String path, {
    bool recover = true,
    int maxNodes = 300000,
  }) {
    final basePath = cbNormalizeBasePath(path);
    final headerFile = File('$basePath.cbh');
    final gameFile = File('$basePath.cbg');
    if (!headerFile.existsSync()) {
      throw FileSystemException(
        'not a ChessBase database (missing ${headerFile.path})',
        headerFile.path,
      );
    }
    if (!gameFile.existsSync()) {
      throw FileSystemException(
        'not a ChessBase database (missing ${gameFile.path})',
        gameFile.path,
      );
    }
    return CbDatabase._(
      basePath,
      headerFile.readAsBytesSync(),
      gameFile.readAsBytesSync(),
      recover: recover,
      maxNodes: maxNodes,
    );
  }

  final String basePath;
  final Uint8List cbh;
  final Uint8List cbg;
  final bool recover;
  final int maxNodes;
  final int count;

  _CbNames? _names;
  Uint8List? _annotations;
  List<int>? _annotationOffsets;

  static CbDatabase fromBytes({
    required Uint8List cbh,
    required Uint8List cbg,
    String basePath = '',
    bool recover = true,
    int maxNodes = 300000,
  }) =>
      CbDatabase._(
        basePath,
        cbh,
        cbg,
        recover: recover,
        maxNodes: maxNodes,
      );

  CbGameHeader header(int index) => cbReadHeader(cbh, index);

  _CbNames _loadNames() {
    if (_names != null) {
      return _names!;
    }
    CbNameTable? load(String extension) {
      if (basePath.isEmpty) {
        return null;
      }
      final file = File('$basePath$extension');
      if (!file.existsSync()) {
        return null;
      }
      try {
        return readCbNameTable(file.readAsBytesSync(), extension);
      } catch (_) {
        return null;
      }
    }

    _names = _CbNames(
      players: load('.cbp'),
      tournaments: load('.cbt'),
      places: load('.cbe'),
    );
    return _names!;
  }

  String playerName(int index) {
    final table = _loadNames().players;
    if (table == null || index < 0 || index >= table.records.length) {
      return '';
    }
    return cbPlayerName(table.records[index]);
  }

  String tournamentName(int index) {
    final table = _loadNames().tournaments;
    if (table == null || index < 0 || index >= table.records.length) {
      return '';
    }
    return table.records[index].tournament;
  }

  String placeName(int index) {
    final table = _loadNames().tournaments;
    if (table == null || index < 0 || index >= table.records.length) {
      return '';
    }
    return table.records[index].place;
  }

  String sourceName(int index) {
    final table = _loadNames().places;
    if (table == null || index < 0 || index >= table.records.length) {
      return '';
    }
    return table.records[index].place;
  }

  CbGame game(int index) {
    final header = this.header(index);
    final decoded = cbDecodeGameRecord(
      cbg,
      header.gameOffset,
      recover: recover,
      maxNodes: maxNodes,
    );
    return CbGame(
      index: index,
      ok: decoded.ok,
      reason: decoded.reason,
      header: header,
      white: playerName(header.white),
      black: playerName(header.black),
      tournament: tournamentName(header.tournament),
      place: placeName(header.tournament),
      annotator: playerName(header.annotator),
      source: sourceName(header.source),
      result: header.result,
      size: decoded.size,
      consumed: decoded.consumed,
      plies: decoded.plies,
      mainPlies: decoded.mainPlies,
      recovered: decoded.recovered,
      startFen: decoded.startFen,
      startCastling: decoded.startCastling,
      moves: decoded.moves,
      nodes: decoded.nodes,
    );
  }

  String pgn(int index) {
    final game = this.game(index);
    return pgnForGame(game);
  }

  String pgnForGame(CbGame game) {
    final header = game.header;
    final tags = <MapEntry<String, String>>[
      MapEntry('Event', game.tournament.isEmpty ? '?' : game.tournament),
      MapEntry('Site', game.place.isEmpty ? '?' : game.place),
      MapEntry('Date', cbFormatDate(header.date)),
      MapEntry('Round', cbFormatRound(header)),
      MapEntry('White', game.white.isEmpty ? '?' : game.white),
      MapEntry('Black', game.black.isEmpty ? '?' : game.black),
      MapEntry('Result', game.result.isEmpty ? '*' : game.result),
    ];
    if (header.eco.code != '?') {
      tags.add(MapEntry('ECO', header.eco.code));
    }
    if (header.whiteElo != 0) {
      tags.add(MapEntry('WhiteElo', '${header.whiteElo}'));
    }
    if (header.blackElo != 0) {
      tags.add(MapEntry('BlackElo', '${header.blackElo}'));
    }
    if (game.annotator.isNotEmpty) {
      tags.add(MapEntry('Annotator', game.annotator));
    }
    if (game.source.isNotEmpty) {
      tags.add(MapEntry('Source', game.source));
    }
    if (game.plies > 0) {
      tags.add(MapEntry('PlyCount', '${game.plies}'));
    }
    if (game.isChess960) {
      tags.add(const MapEntry('Variant', 'Chess960'));
    }
    if (game.hasCustomStart) {
      tags.add(const MapEntry('SetUp', '1'));
      tags.add(MapEntry('FEN', game.startFen));
    }
    tags.add(MapEntry('GameIndex', '${game.index}'));
    return cbBuildPgn(
      tags: tags,
      moves: game.moves,
      result: game.result.isEmpty ? '*' : game.result,
    );
  }

  Uint8List? _loadAnnotations() {
    if (_annotations != null) {
      return _annotations;
    }
    if (basePath.isEmpty) {
      return null;
    }
    final file = File('$basePath.cba');
    if (!file.existsSync()) {
      return null;
    }
    try {
      _annotations = file.readAsBytesSync();
      return _annotations;
    } catch (_) {
      return null;
    }
  }

  int _nextAnnotationOffset(int index) {
    final current = header(index).annotationOffset;
    final offsets = _annotationOffsets ??= () {
      final list = <int>[];
      for (var game = 0; game < count; game++) {
        final offset = header(game).annotationOffset;
        if (offset != 0) {
          list.add(offset);
        }
      }
      list.sort();
      return list;
    }();
    var low = 0;
    var high = offsets.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (offsets[middle] <= current) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    if (low < offsets.length) {
      return offsets[low];
    }
    return _loadAnnotations()?.length ?? 0;
  }

  List<CbAnnotationText> annotations(int index) {
    final offset = header(index).annotationOffset;
    if (offset == 0) {
      return const <CbAnnotationText>[];
    }
    final cba = _loadAnnotations();
    if (cba == null) {
      return const <CbAnnotationText>[];
    }
    return readCbAnnotationText(cba, offset, _nextAnnotationOffset(index));
  }

  Iterable<CbGame> games({int from = 0, int? limit}) sync* {
    final end =
        limit == null ? count : (from + limit < count ? from + limit : count);
    for (var index = from; index < end; index++) {
      yield game(index);
    }
  }

  CbDatabaseInfo info() {
    final files = <String, int>{};
    for (final extension in cbKnownExtensions) {
      if (basePath.isEmpty) {
        break;
      }
      final file = File('$basePath$extension');
      if (file.existsSync()) {
        files[extension] = file.lengthSync();
      }
    }
    final names = _loadNames();
    return CbDatabaseInfo(
      basePath: basePath,
      games: count,
      headerBytes: cbh.length,
      gameFileBytes: cbg.length,
      dbHeader: cbh.sublist(0, cbh.length < 46 ? cbh.length : 46),
      players: names.players?.count ?? 0,
      tournaments: names.tournaments?.count ?? 0,
      places: names.places?.count ?? 0,
      files: files,
    );
  }
}

class _CbNames {
  const _CbNames({
    required this.players,
    required this.tournaments,
    required this.places,
  });

  final CbNameTable? players;
  final CbNameTable? tournaments;
  final CbNameTable? places;
}
