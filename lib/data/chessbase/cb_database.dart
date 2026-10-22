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

/// Header fields needed to list a game without decoding its moves.
class CbCatalogEntry {
  const CbCatalogEntry({
    required this.index,
    required this.white,
    required this.black,
    required this.event,
    required this.site,
    required this.result,
    required this.date,
    required this.eco,
    required this.whiteElo,
    required this.blackElo,
    required this.round,
    required this.fullMoves,
    required this.variationCount,
    required this.hasAnnotation,
  });

  final int index;
  final String white;
  final String black;
  final String event;
  final String site;
  final String result;
  final String date;
  final String eco;
  final int whiteElo;
  final int blackElo;
  final String round;
  final int fullMoves;
  final int variationCount;
  final bool hasAnnotation;

  String get title {
    final left = white.isEmpty ? '?' : white;
    final right = black.isEmpty ? '?' : black;
    return '$left - $right';
  }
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
    final opened = CbDatabase.openIndex(
      path,
      recover: recover,
      maxNodes: maxNodes,
    );
    final gameFile = File('${opened.basePath}.cbg');
    return CbDatabase._(
      opened.basePath,
      opened.cbh,
      gameFile.readAsBytesSync(),
      recover: recover,
      maxNodes: maxNodes,
    );
  }

  /// Opens the header and name tables only.
  ///
  /// Game records are read from `.cbg` one at a time. This is the path used by
  /// the database browser so a million-game file is not copied into memory.
  factory CbDatabase.openIndex(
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
      null,
      recover: recover,
      maxNodes: maxNodes,
    );
  }

  final String basePath;
  final Uint8List cbh;

  /// Null when the database was opened with [CbDatabase.openIndex].
  final Uint8List? cbg;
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

  /// One header row, without decoding the move record.
  CbCatalogEntry catalogEntry(int index) {
    final header = this.header(index);
    return CbCatalogEntry(
      index: index,
      white: playerName(header.white),
      black: playerName(header.black),
      event: tournamentName(header.tournament),
      site: placeName(header.tournament),
      result: header.result,
      date: cbFormatDate(header.date),
      eco: header.eco.code,
      whiteElo: header.whiteElo,
      blackElo: header.blackElo,
      round: cbFormatRound(header),
      fullMoves: header.moveCount,
      variationCount: header.variationCount,
      hasAnnotation: header.annotationOffset != 0,
    );
  }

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
    final storedMoves = cbg;
    final Uint8List buffer;
    final int offset;
    if (storedMoves == null) {
      buffer = _readGameRecord(header.gameOffset);
      offset = 0;
    } else {
      buffer = storedMoves;
      offset = header.gameOffset;
    }
    final decoded = cbDecodeGameRecord(
      buffer,
      offset,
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

  Uint8List _readGameRecord(int gameOffset) {
    final file = File('$basePath.cbg');
    final handle = file.openSync();
    try {
      if (gameOffset < 0 || gameOffset + 4 > handle.lengthSync()) {
        throw FormatException('CBG kayit ofseti gecersiz: $gameOffset');
      }
      handle.setPositionSync(gameOffset);
      final wordBytes = handle.readSync(4);
      if (wordBytes.length < 4) {
        throw const FormatException('CBG kayit basligi okunamadi.');
      }
      final word = (wordBytes[0] << 24) |
          (wordBytes[1] << 16) |
          (wordBytes[2] << 8) |
          wordBytes[3];
      final size = word & 0x3FFFFFFF;
      if (size < 4 || size > 4 * 1024 * 1024) {
        throw FormatException('CBG kayit boyu gecersiz: $size');
      }
      handle.setPositionSync(gameOffset);
      final record = handle.readSync(size);
      if (record.length != size) {
        throw FormatException(
          'CBG kaydi kisa: ${record.length}/$size bayt',
        );
      }
      return Uint8List.fromList(record);
    } finally {
      handle.closeSync();
    }
  }

  Uint8List? _loadAnnotations() {
    if (_annotations != null) {
      return _annotations;
    }
    if (basePath.isEmpty || cbg == null) {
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

  List<CbAnnotationText> _annotationsFromRange(int index) {
    final offset = header(index).annotationOffset;
    if (offset == 0 || basePath.isEmpty) {
      return const <CbAnnotationText>[];
    }
    final end = _nextAnnotationOffset(index);
    if (end <= offset) {
      return const <CbAnnotationText>[];
    }
    final file = File('$basePath.cba');
    if (!file.existsSync()) {
      return const <CbAnnotationText>[];
    }
    final length = end - offset;
    if (length > 1024 * 1024) {
      return const <CbAnnotationText>[];
    }
    RandomAccessFile? handle;
    try {
      handle = file.openSync();
      if (offset + length > handle.lengthSync()) {
        return const <CbAnnotationText>[];
      }
      handle.setPositionSync(offset);
      final slice = handle.readSync(length);
      final padded = Uint8List(slice.length + 1);
      padded.setRange(1, padded.length, slice);
      return readCbAnnotationText(padded, 1, padded.length);
    } catch (_) {
      return const <CbAnnotationText>[];
    } finally {
      handle?.closeSync();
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
    if (cbg == null) {
      return _annotationsFromRange(index);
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
      gameFileBytes: cbg?.length ??
          (basePath.isEmpty
              ? 0
              : File('$basePath.cbg').lengthSync()),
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
