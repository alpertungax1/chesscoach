import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:chesscoach/data/chessbase/cb_database.dart';
import 'package:chesscoach/data/chessbase/cb_game.dart';
import 'package:chesscoach/data/chessbase/cb_pgn.dart';
import 'package:chesscoach/domain/services/cbh_catalog.dart';

/// Native ChessBase (`.cbh` + `.cbg`) importer.
///
/// The decoder is a Dart port of the reverse-engineered format. It replaces the
/// old Python/`python-chess` pipeline, so importing a database no longer needs
/// Python, `pip`, or network access.
class CbhImportService {
  const CbhImportService();

  static const List<String> expectedCompanionExtensions = <String>[
    'cbh',
    'cbg',
    'cba',
    'cbp',
    'cbt',
    'cbe',
    'cbj',
    'cib',
    'cib2',
    'cko',
    'cbm',
    'cbtt',
  ];

  /// Convert a `.cbh`/`.cbg` pair to PGN and structured games.
  ///
  /// [maxGames] is useful for previews and tests. [recover] keeps the decoder's
  /// fallback for records whose strict slot interpretation fails; the reference
  /// database needs no recovery, but malformed third-party files may.
  Future<CbhImportResult> convertToPgn(
    String cbhPath, {
    int? maxGames,
    bool recover = true,
    bool includeAnnotations = false,
  }) async {
    final inputFile = File(cbhPath);
    if (!await inputFile.exists()) {
      throw const CbhImportException('Secilen CBH dosyasi bulunamadi.');
    }
    if (!cbhPath.toLowerCase().endsWith('.cbh')) {
      throw const CbhImportException(
        'CBH ice aktarma icin .cbh dosyasi secin.',
      );
    }

    final family = await inspectDatabaseFamily(inputFile.path);
    _validateDatabaseFamily(family);

    try {
      return await Isolate.run(
        () => _convertCbhSync(
          cbhPath: inputFile.path,
          maxGames: maxGames,
          recover: recover,
          includeAnnotations: includeAnnotations,
        ),
      );
    } on CbhImportException {
      rethrow;
    } on FileSystemException catch (error) {
      throw CbhImportException(
        'CBH dosyasi okunamadi: ${error.message}',
      );
    } on FormatException catch (error) {
      throw CbhImportException(
        'CBH dosyasi gecersiz: ${error.message}',
      );
    } catch (error) {
      throw CbhImportException('CBH donusumu basarisiz oldu: $error');
    }
  }

  Future<CbhImportResult> convertCbvToPgn(String cbvPath) async {
    final selected = await locateCbhFile(cbvPath);
    return convertToPgn(selected);
  }

  /// Returns a `.cbh` that has a sibling `.cbg`.
  ///
  /// A `.cbv` archive is extracted first and the database with the most games
  /// is chosen. A plain `.cbh` is returned after the companion check.
  Future<String> locateCbhFile(String path) async {
    if (path.toLowerCase().endsWith('.cbv')) {
      final inputFile = File(path);
      if (!await inputFile.exists()) {
        throw const CbhImportException('Secilen CBV dosyasi bulunamadi.');
      }
      final inspection = await inspectCbvArchive(inputFile.path);
      final cbhFiles = inspection.extractedFiles
          .where((entry) => entry.toLowerCase().endsWith('.cbh'))
          .toList();
      if (cbhFiles.isEmpty) {
        throw const CbhImportException(
          'CBV arsivi acildi ancak icinde bir CBH veritabani bulunamadi.',
        );
      }
      final baseDirectory = Directory(inspection.extractionDirectoryPath);
      String? selected;
      var selectedGames = -1;
      for (final relative in cbhFiles) {
        final file = File(
          '${baseDirectory.path}${Platform.pathSeparator}'
          '${relative.replaceAll('/', Platform.pathSeparator)}',
        );
        final companion = File(
          '${file.path.substring(0, file.path.length - 4)}.cbg',
        );
        if (!companion.existsSync()) {
          continue;
        }
        final count =
            ((file.lengthSync() - cbDatabaseHeaderSize) ~/ cbRecordSize)
                .clamp(0, 1 << 30);
        if (count > selectedGames) {
          selectedGames = count;
          selected = file.path;
        }
      }
      if (selected == null) {
        throw const CbhImportException(
          'CBV arsivi icinde .cbg hamle dosyasi olan bir CBH bulunamadi.',
        );
      }
      return selected;
    }

    final family = await inspectDatabaseFamily(path);
    _validateDatabaseFamily(family);
    return path;
  }

  /// Header page for the database browser. Does not decode move records.
  Future<CbhCatalogPage> readCatalog(
    String cbhPath, {
    String query = '',
    String result = '',
    String eco = '',
    int page = 0,
    int pageSize = cbhBrowserPageSize,
  }) {
    return Isolate.run(
      () => readCbCatalogSync(
        cbhPath: cbhPath,
        query: query,
        result: result,
        eco: eco,
        page: page,
        pageSize: pageSize,
      ),
    );
  }

  /// First matching game indexes, capped so a large database cannot be
  /// imported by accident.
  Future<List<int>> findCatalogIndexes(
    String cbhPath, {
    String query = '',
    String result = '',
    String eco = '',
    int limit = cbhImportBatchLimit,
  }) {
    return Isolate.run(
      () => findCbCatalogIndexesSync(
        cbhPath: cbhPath,
        query: query,
        result: result,
        eco: eco,
        limit: limit,
      ),
    );
  }

  /// Decode only the requested games. Records are read one by one.
  Future<CbhGameBatch> readGames(
    String cbhPath,
    List<int> indexes, {
    bool includeAnnotations = false,
  }) {
    final unique = indexes.toSet().toList()..sort();
    return Isolate.run(
      () => _readGamesSync(
        cbhPath: cbhPath,
        indexes: unique,
        includeAnnotations: includeAnnotations,
      ),
    );
  }

  Future<CbvArchiveInspection> inspectCbvArchive(String cbvPath) async {
    final inputFile = File(cbvPath);
    if (!await inputFile.exists()) {
      throw const CbhImportException('Secilen CBV dosyasi bulunamadi.');
    }
    if (!cbvPath.toLowerCase().endsWith('.cbv')) {
      throw const CbhImportException(
        'CBV inceleme icin .cbv dosyasi secin.',
      );
    }

    final extractionDirectory = await _extractCbvArchive(inputFile);
    final extractedFiles = await extractionDirectory
        .list(recursive: true)
        .where((entity) => entity is File)
        .cast<File>()
        .map((file) => file.path.substring(extractionDirectory.path.length + 1))
        .toList();
    extractedFiles.sort();

    final extractedExtensions = extractedFiles
        .map((path) =>
            path.contains('.') ? path.split('.').last.toLowerCase() : '')
        .where((extension) => extension.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return CbvArchiveInspection(
      extractionDirectoryPath: extractionDirectory.path,
      extractedFiles: extractedFiles,
      extractedExtensions: extractedExtensions,
    );
  }

  Future<CbhDatabaseFamily> inspectDatabaseFamily(String cbhPath) async {
    final cbhFile = File(cbhPath);
    final directory = cbhFile.parent;
    final filename = cbhFile.uri.pathSegments.last;
    final dotIndex = filename.lastIndexOf('.');
    final basename =
        dotIndex == -1 ? filename : filename.substring(0, dotIndex);

    final siblingFiles = await directory
        .list()
        .where((entity) => entity is File)
        .map((entity) => entity.uri.pathSegments.last)
        .where((name) =>
            name.toLowerCase().startsWith('${basename.toLowerCase()}.'))
        .toList();

    siblingFiles.sort();
    final existingExtensions = siblingFiles
        .map((name) => name.substring(name.lastIndexOf('.') + 1).toLowerCase())
        .toSet();

    final missingExtensions = expectedCompanionExtensions
        .where((extension) => !existingExtensions.contains(extension))
        .toList(growable: false);

    return CbhDatabaseFamily(
      basename: basename,
      directoryPath: directory.path,
      relatedFiles: siblingFiles,
      existingExtensions: existingExtensions.toList()..sort(),
      missingExtensions: missingExtensions,
      gameCount: _cbhGameCount(cbhFile),
    );
  }

  int _cbhGameCount(File cbhFile) {
    try {
      final length = cbhFile.lengthSync();
      return length >= 46 ? (length - 46) ~/ 46 : 0;
    } on FileSystemException {
      return 0;
    }
  }

  void _validateDatabaseFamily(CbhDatabaseFamily family) {
    if (!family.existingExtensions.contains('cbg')) {
      final foundLabel = family.existingExtensions.isEmpty
          ? 'yalnizca .cbh'
          : family.existingExtensions.join(', ');
      throw CbhImportException(
        'CBH veritabani eksik gorunuyor. Hamleler icin ayni klasorde '
        '`${family.basename}.cbg` dosyasi da gerekli. Bulunan uzantilar: $foundLabel',
      );
    }
  }

  Future<Directory> _extractCbvArchive(File cbvFile) async {
    final bytes = await cbvFile.readAsBytes();
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } catch (_) {
      throw const CbhImportException(
        'CBV arsivi standart ZIP olarak acilamadi. Lutfen ChessBase icinden PGN veya CBH ailesi olarak disa aktarın.',
      );
    }

    final extractionDirectory = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}chesscoach_cbv'
      '${Platform.pathSeparator}${Uri.file(cbvFile.path).pathSegments.last.replaceAll('.', '_')}',
    );
    if (await extractionDirectory.exists()) {
      await extractionDirectory.delete(recursive: true);
    }
    await extractionDirectory.create(recursive: true);

    for (final entry in archive) {
      final normalizedName = entry.name.replaceAll('\\', '/');
      if (normalizedName.isEmpty) {
        continue;
      }
      final segments = normalizedName
          .split('/')
          .where((segment) =>
              segment.isNotEmpty && segment != '.' && segment != '..')
          .toList();
      if (segments.isEmpty) {
        continue;
      }
      final outputPath = <String>[
        extractionDirectory.path,
        ...segments,
      ].join(Platform.pathSeparator);
      if (entry.isFile) {
        final outputFile = File(outputPath);
        await outputFile.parent.create(recursive: true);
        await outputFile.writeAsBytes(
          entry.content as List<int>,
          flush: true,
        );
      } else {
        await Directory(outputPath).create(recursive: true);
      }
    }

    return extractionDirectory;
  }
}

class CbhImportException implements Exception {
  const CbhImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CbhVariationLine {
  const CbhVariationLine({
    required this.startPly,
    required this.uciMoves,
  });

  final int startPly;
  final List<String> uciMoves;
}

class CbhStructuredGame {
  const CbhStructuredGame({
    required this.headers,
    required this.uciMoves,
    required this.pgn,
    this.variations = const <CbhVariationLine>[],
    this.annotationTexts = const <String>[],
    this.startFen,
    this.chess960 = false,
    this.plyCount = 0,
    this.mainPlyCount = 0,
    this.recovered = false,
    this.index = 0,
  });

  final Map<String, String> headers;
  final List<String> uciMoves;
  final String pgn;
  final List<CbhVariationLine> variations;
  final List<String> annotationTexts;
  final String? startFen;
  final bool chess960;
  final int plyCount;
  final int mainPlyCount;
  final bool recovered;
  final int index;
}

class CbhImportStats {
  const CbhImportStats({
    required this.totalGames,
    required this.importedGames,
    required this.skippedGames,
    required this.recoveredGames,
    required this.chess960Games,
    required this.gamesWithVariations,
    required this.annotationBlocks,
    required this.totalPlies,
    required this.mainPlies,
    required this.elapsedMs,
    required this.outputBytes,
    required this.sourceBasePath,
    required this.outputPgnPath,
    required this.rawPgnOmitted,
  });

  final int totalGames;
  final int importedGames;
  final int skippedGames;
  final int recoveredGames;
  final int chess960Games;
  final int gamesWithVariations;
  final int annotationBlocks;
  final int totalPlies;
  final int mainPlies;
  final int elapsedMs;
  final int outputBytes;
  final String sourceBasePath;
  final String outputPgnPath;
  final bool rawPgnOmitted;

  double get gamesPerSecond {
    if (elapsedMs <= 0) {
      return 0;
    }
    return importedGames / (elapsedMs / 1000);
  }

  String get summary {
    final skipped = skippedGames == 0 ? '' : ', $skippedGames kayit atlandi';
    final recovery = recoveredGames == 0 ? '' : ', $recoveredGames kurtarildi';
    return '$importedGames/$totalGames oyun, $totalPlies ply, '
        '${elapsedMs}ms$skipped$recovery';
  }
}

class CbhImportResult {
  const CbhImportResult({
    required this.rawPgn,
    required this.exportedPgnPath,
    required this.games,
    required this.stats,
    this.warnings = const <String>[],
    this.rawPgnOmitted = false,
  });

  /// Concatenated PGN. For very large databases this is capped (see
  /// [rawPgnOmitted]); [exportedPgnPath] always contains the complete file.
  final String rawPgn;
  final String exportedPgnPath;
  final List<CbhStructuredGame> games;
  final CbhImportStats stats;
  final List<String> warnings;
  final bool rawPgnOmitted;
}

class CbhDatabaseFamily {
  const CbhDatabaseFamily({
    required this.basename,
    required this.directoryPath,
    required this.relatedFiles,
    required this.existingExtensions,
    required this.missingExtensions,
    required this.gameCount,
  });

  final String basename;
  final String directoryPath;
  final List<String> relatedFiles;
  final List<String> existingExtensions;
  final List<String> missingExtensions;

  /// Estimated number of records from the `.cbh` file length.
  final int gameCount;
}

class CbhGameBatch {
  const CbhGameBatch({
    required this.games,
    required this.warnings,
    required this.exportedPgnPath,
    required this.skippedGames,
  });

  final List<CbhStructuredGame> games;
  final List<String> warnings;
  final String exportedPgnPath;
  final int skippedGames;
}

class CbvArchiveInspection {
  const CbvArchiveInspection({
    required this.extractionDirectoryPath,
    required this.extractedFiles,
    required this.extractedExtensions,
  });

  final String extractionDirectoryPath;
  final List<String> extractedFiles;
  final List<String> extractedExtensions;
}

const int _rawPgnLimit = 4 * 1024 * 1024;

CbhGameBatch _readGamesSync({
  required String cbhPath,
  required List<int> indexes,
  required bool includeAnnotations,
}) {
  final database = CbDatabase.openIndex(cbhPath);
  final games = <CbhStructuredGame>[];
  final warnings = <String>[];
  final pgn = StringBuffer();
  var skipped = 0;

  for (final index in indexes) {
    if (index < 0 || index >= database.count) {
      skipped++;
      if (warnings.length < 20) {
        warnings.add('#$index aralik disi');
      }
      continue;
    }
    final structured = _tryStructuredGame(
      database,
      index,
      includeAnnotations: includeAnnotations,
      warnings: warnings,
    );
    if (structured == null) {
      skipped++;
      continue;
    }
    games.add(structured);
    pgn.write(structured.pgn);
    pgn.write('\n');
  }

  if (games.isEmpty) {
    throw CbhImportException(
      'Secilen CBH oyunlari okunamadi.'
      '${warnings.isEmpty ? '' : ' ${warnings.first}'}',
    );
  }

  final directory = Directory(
    '${Directory.systemTemp.path}${Platform.pathSeparator}chesscoach_exports',
  )..createSync(recursive: true);
  final name = Uri.file(database.basePath)
      .pathSegments
      .last
      .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  final output = File(
    '${directory.path}${Platform.pathSeparator}'
    '${name}_${DateTime.now().millisecondsSinceEpoch}.pgn',
  );
  output.writeAsStringSync(pgn.toString(), flush: true);
  return CbhGameBatch(
    games: games,
    warnings: warnings,
    exportedPgnPath: output.path,
    skippedGames: skipped,
  );
}

CbhStructuredGame? _tryStructuredGame(
  CbDatabase database,
  int index, {
  required bool includeAnnotations,
  required List<String> warnings,
}) {
  final CbGame game;
  try {
    game = database.game(index);
  } catch (error) {
    if (warnings.length < 20) {
      warnings.add('#$index okunamadi: $error');
    }
    return null;
  }
  if (!game.ok || game.moves == null || game.moves!.isEmpty) {
    if (warnings.length < 20) {
      warnings.add(
        '#$index cozulemedi: ${game.reason ?? 'hamle yok'}',
      );
    }
    return null;
  }

  var pgn = database.pgnForGame(game);
  final annotationTexts = includeAnnotations
      ? database
          .annotations(index)
          .map((annotation) => annotation.text)
          .where((text) => text.trim().isNotEmpty)
          .toList(growable: false)
      : const <String>[];
  if (annotationTexts.isNotEmpty) {
    final note = annotationTexts
        .map((text) => text.replaceAll(RegExp(r'[{}]'), ''))
        .join('\n\n');
    pgn = pgn.replaceFirst('\n\n', '\n\n{ $note }\n');
  }
  final uciLines = cbToUciLines(game.moves!);
  return CbhStructuredGame(
    headers: _headersFor(game),
    uciMoves: uciLines.isEmpty ? const <String>[] : uciLines.first.moves,
    pgn: pgn,
    variations: <CbhVariationLine>[
      for (final line in uciLines.skip(1))
        CbhVariationLine(startPly: line.startPly, uciMoves: line.moves),
    ],
    annotationTexts: annotationTexts,
    startFen: game.hasCustomStart ? game.startFen : null,
    chess960: game.isChess960,
    plyCount: game.plies,
    mainPlyCount: game.mainPlies,
    recovered: game.recovered,
    index: index,
  );
}

CbhImportResult _convertCbhSync({
  required String cbhPath,
  int? maxGames,
  required bool recover,
  required bool includeAnnotations,
}) {
  final stopwatch = Stopwatch()..start();
  final database = CbDatabase.open(cbhPath, recover: recover);
  final info = database.info();
  final outputPath = _chooseOutputPath(database.basePath);
  final outputFile = File(outputPath);
  outputFile.parent.createSync(recursive: true);

  final games = <CbhStructuredGame>[];
  final warnings = <String>[];
  final rawPgn = StringBuffer();
  final writeBuffer = StringBuffer();
  var firstWrite = true;
  var rawPgnOmitted = false;
  var imported = 0;
  var skipped = 0;
  var recovered = 0;
  var chess960 = 0;
  var withVariations = 0;
  var annotationBlocks = 0;
  var totalPlies = 0;
  var mainPlies = 0;

  void flushWrites() {
    if (writeBuffer.isEmpty) {
      return;
    }
    outputFile.writeAsStringSync(
      writeBuffer.toString(),
      mode: firstWrite ? FileMode.write : FileMode.append,
      flush: true,
    );
    writeBuffer.clear();
    firstWrite = false;
  }

  final total = info.games;
  final limit =
      maxGames == null ? total : (maxGames < total ? maxGames : total);

  try {
    for (var index = 0; index < limit; index++) {
      CbGame game;
      try {
        game = database.game(index);
      } catch (error) {
        skipped++;
        if (warnings.length < 20) {
          warnings.add('#$index okunamadi: $error');
        }
        continue;
      }
      if (!game.ok) {
        skipped++;
        if (warnings.length < 20) {
          warnings.add('#$index cozulemedi: ${game.reason ?? 'bilinmeyen'}');
        }
        continue;
      }
      final moves = game.moves;
      if (moves == null || moves.isEmpty) {
        skipped++;
        if (warnings.length < 20) {
          warnings.add('#$index hamle icermiyor');
        }
        continue;
      }

      final pgn = database.pgnForGame(game);
      writeBuffer.write(pgn);
      writeBuffer.write('\n');
      if (writeBuffer.length >= 2 * 1024 * 1024) {
        flushWrites();
      }

      final headers = _headersFor(game);
      final uciLines = cbToUciLines(moves);
      final variationLines = <CbhVariationLine>[
        for (final line in uciLines.skip(1))
          CbhVariationLine(
            startPly: line.startPly,
            uciMoves: line.moves,
          ),
      ];
      final annotationTexts = includeAnnotations
          ? database
              .annotations(index)
              .map((annotation) => annotation.text)
              .toList(growable: false)
          : const <String>[];

      games.add(CbhStructuredGame(
        headers: headers,
        uciMoves: uciLines.isEmpty ? const <String>[] : uciLines.first.moves,
        pgn: pgn,
        variations: variationLines,
        annotationTexts: annotationTexts,
        startFen: game.hasCustomStart ? game.startFen : null,
        chess960: game.isChess960,
        plyCount: game.plies,
        mainPlyCount: game.mainPlies,
        recovered: game.recovered,
        index: index,
      ));

      imported++;
      if (game.recovered) {
        recovered++;
      }
      if (game.isChess960) {
        chess960++;
      }
      if (variationLines.isNotEmpty || game.header.variationCount > 0) {
        withVariations++;
      }
      annotationBlocks += annotationTexts.length;
      totalPlies += game.plies;
      mainPlies += game.mainPlies;

      if (!rawPgnOmitted) {
        if (rawPgn.length + pgn.length > _rawPgnLimit) {
          rawPgnOmitted = true;
        } else {
          rawPgn.write(pgn);
          rawPgn.write('\n');
        }
      }
    }
  } finally {
    flushWrites();
  }

  stopwatch.stop();
  final outputBytes = outputFile.existsSync() ? outputFile.lengthSync() : 0;
  if (imported == 0) {
    throw CbhImportException(
      'CBH dosyasi okundu ancak aktarilabilir oyun bulunamadi.'
      '${warnings.isEmpty ? '' : ' ${warnings.first}'}',
    );
  }

  return CbhImportResult(
    rawPgn: rawPgn.toString(),
    exportedPgnPath: outputPath,
    games: games,
    warnings: warnings,
    rawPgnOmitted: rawPgnOmitted,
    stats: CbhImportStats(
      totalGames: total,
      importedGames: imported,
      skippedGames: skipped,
      recoveredGames: recovered,
      chess960Games: chess960,
      gamesWithVariations: withVariations,
      annotationBlocks: annotationBlocks,
      totalPlies: totalPlies,
      mainPlies: mainPlies,
      elapsedMs: stopwatch.elapsedMilliseconds,
      outputBytes: outputBytes,
      sourceBasePath: database.basePath,
      outputPgnPath: outputPath,
      rawPgnOmitted: rawPgnOmitted,
    ),
  );
}

Map<String, String> _headersFor(CbGame game) {
  final header = game.header;
  final headers = <String, String>{
    'Event': game.tournament.isEmpty ? '?' : game.tournament,
    'Site': game.place.isEmpty ? '?' : game.place,
    'Date': cbFormatDate(header.date),
    'Round': cbFormatRound(header),
    'White': game.white.isEmpty ? '?' : game.white,
    'Black': game.black.isEmpty ? '?' : game.black,
    'Result': game.result.isEmpty ? '*' : game.result,
  };
  if (header.eco.code != '?') {
    headers['ECO'] = header.eco.code;
  }
  if (header.whiteElo != 0) {
    headers['WhiteElo'] = '${header.whiteElo}';
  }
  if (header.blackElo != 0) {
    headers['BlackElo'] = '${header.blackElo}';
  }
  if (game.annotator.isNotEmpty) {
    headers['Annotator'] = game.annotator;
  }
  if (game.source.isNotEmpty) {
    headers['Source'] = game.source;
  }
  headers['PlyCount'] = '${game.plies}';
  headers['GameIndex'] = '${game.index}';
  if (game.isChess960) {
    headers['Variant'] = 'Chess960';
  }
  if (game.hasCustomStart) {
    headers['SetUp'] = '1';
    headers['FEN'] = game.startFen;
  }
  return headers;
}

String _chooseOutputPath(String basePath) {
  final preferred = '$basePath.pgn';
  try {
    final file = File(preferred);
    if (file.existsSync()) {
      // Make sure the existing file is writable without losing its content on
      // platforms where opening a read-only file throws.
      file.writeAsStringSync('', mode: FileMode.append, flush: true);
    }
    return preferred;
  } catch (_) {
    final directory = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'chesscoach_exports',
    )..createSync(recursive: true);
    final name = Uri.file(basePath)
        .pathSegments
        .last
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return '${directory.path}${Platform.pathSeparator}'
        '${name}_${DateTime.now().millisecondsSinceEpoch}.pgn';
  }
}
