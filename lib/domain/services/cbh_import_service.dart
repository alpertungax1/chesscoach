import 'dart:io';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:chesscoach/util/text_encoding_utils.dart';

class CbhImportService {
  const CbhImportService();

  static const List<String> expectedCompanionExtensions = <String>[
    'cbh',
    'cbg',
    'cba',
    'cbp',
    'cbt',
    'cbc',
    'cbs',
  ];

  Future<CbhImportResult> convertToPgn(String cbhPath) async {
    final inputFile = File(cbhPath);
    if (!await inputFile.exists()) {
      throw const CbhImportException('Secilen CBH dosyasi bulunamadi.');
    }
    if (!cbhPath.toLowerCase().endsWith('.cbh')) {
      throw const CbhImportException(
          'CBH ice aktarma icin .cbh dosyasi secin.');
    }

    final databaseFamily = await inspectDatabaseFamily(inputFile.path);
    _validateDatabaseFamily(databaseFamily);

    final scriptFile = await _prepareToolFile('cbh2pgn.py');
    final toolDirectory = scriptFile.parent;

    await _ensurePythonAvailable();
    await _ensurePythonDependencies();

    final outputFile = File(
      cbhPath.replaceFirst(RegExp(r'\.cbh$', caseSensitive: false), '.pgn'),
    );

    final result = await Process.run(
      _pythonExecutable,
      <String>[
        scriptFile.path,
        '-i',
        inputFile.path,
        '-o',
        outputFile.path,
      ],
      workingDirectory: toolDirectory.path,
      runInShell: true,
    );

    if (result.exitCode != 0) {
      final message = '${result.stderr}'.trim();
      throw CbhImportException(
        message.isEmpty
            ? 'CBH dosyasi PGN bicimine donusturulemedi.'
            : 'CBH donusumu basarisiz oldu: $message',
      );
    }

    if (!await outputFile.exists()) {
      throw const CbhImportException(
        'CBH donusumu tamamlandi ancak PGN cikti dosyasi olusmadi.',
      );
    }

    await _normalizePgn(outputFile);

    final rawPgn = decodeChessTextBytes(await outputFile.readAsBytes());
    if (rawPgn.trim().isEmpty) {
      throw const CbhImportException(
        'CBH dosyasi okundu ancak aktarilabilir oyun bulunamadi.',
      );
    }
    final structuredGames = await _extractStructuredGames(outputFile);
    if (structuredGames.isEmpty) {
      throw const CbhImportException(
        'CBH donusumu tamamlandi ancak oynanmis hamle iceren oyun bulunamadi.',
      );
    }
    return CbhImportResult(
      rawPgn: rawPgn,
      exportedPgnPath: outputFile.path,
      games: structuredGames,
    );
  }

  Future<CbhImportResult> convertCbvToPgn(String cbvPath) async {
    final inputFile = File(cbvPath);
    if (!await inputFile.exists()) {
      throw const CbhImportException('Secilen CBV dosyasi bulunamadi.');
    }
    if (!cbvPath.toLowerCase().endsWith('.cbv')) {
      throw const CbhImportException(
        'CBV ice aktarma icin .cbv dosyasi secin.',
      );
    }

    final inspection = await inspectCbvArchive(inputFile.path);
    final extractionDirectory = Directory(inspection.extractionDirectoryPath);
    final cbhFiles = await extractionDirectory
        .list(recursive: true)
        .where((entity) => entity is File)
        .cast<File>()
        .where((file) => file.path.toLowerCase().endsWith('.cbh'))
        .toList();

    if (cbhFiles.isEmpty) {
      throw const CbhImportException(
        'CBV arsivi acildi ancak icinde bir CBH veritabani bulunamadi.',
      );
    }

    cbhFiles.sort((a, b) => a.path.compareTo(b.path));
    return convertToPgn(cbhFiles.first.path);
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
    final filename = cbhFile.uri.pathSegments.isEmpty
        ? cbhFile.path
        : cbhFile.uri.pathSegments.last;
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
    );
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

  Future<void> _ensurePythonAvailable() async {
    final result = await Process.run(
      _pythonExecutable,
      const <String>['--version'],
      runInShell: true,
    );
    if (result.exitCode != 0) {
      throw const CbhImportException(
        'CBH ice aktarma icin Python bulunamadi. Lutfen Python kurun.',
      );
    }
  }

  Future<void> _ensurePythonDependencies() async {
    const dependencies = <({
      String importName,
      String packageName,
    })>[
      (importName: 'chess', packageName: 'python-chess'),
      (importName: 'tqdm', packageName: 'tqdm'),
    ];

    for (final dependency in dependencies) {
      final probe = await Process.run(
        _pythonExecutable,
        <String>['-c', 'import ${dependency.importName}'],
        runInShell: true,
      );
      if (probe.exitCode == 0) {
        continue;
      }

      final install = await Process.run(
        _pythonExecutable,
        <String>['-m', 'pip', 'install', dependency.packageName],
        runInShell: true,
      );
      if (install.exitCode != 0) {
        final message = '${install.stderr}'.trim();
        throw CbhImportException(
          message.isEmpty
              ? '${dependency.packageName} bagimliligi yuklenemedi.'
              : '${dependency.packageName} yuklenemedi: $message',
        );
      }
    }
  }

  Future<void> _normalizePgn(File outputFile) async {
    final result = await Process.run(
      _pythonExecutable,
      <String>[
        '-c',
        '''
import io
import sys
import chess.pgn

path = sys.argv[1]
games = []
with open(path, "r", encoding="utf-8", errors="ignore") as source:
    while True:
        game = chess.pgn.read_game(source)
        if game is None:
            break
        if game.end().move is None:
            continue
        exporter = chess.pgn.StringExporter(headers=True, variations=False, comments=False)
        games.append(game.accept(exporter).strip())

with open(path, "w", encoding="utf-8", newline="\\n") as target:
    if games:
        target.write("\\n\\n".join(games))
        target.write("\\n")
''',
        outputFile.path,
      ],
      runInShell: true,
    );

    if (result.exitCode != 0) {
      final message = '${result.stderr}'.trim();
      throw CbhImportException(
        message.isEmpty
            ? 'CBH sonrasi PGN normalizasyonu basarisiz oldu.'
            : 'CBH sonrasi PGN normalizasyonu basarisiz oldu: $message',
      );
    }
  }

  Future<List<CbhStructuredGame>> _extractStructuredGames(
      File outputFile) async {
    final result = await Process.run(
      _pythonExecutable,
      <String>[
        '-c',
        '''
import json
import sys
import chess.pgn

path = sys.argv[1]
with open(path, "r", encoding="utf-8", errors="ignore") as source:
    while True:
        game = chess.pgn.read_game(source)
        if game is None:
            break
        moves = [str(move) for move in game.mainline_moves()]
        if not moves:
            continue
        exporter = chess.pgn.StringExporter(headers=True, variations=False, comments=False)
        payload = {
            "headers": dict(game.headers),
            "uciMoves": moves,
            "pgn": game.accept(exporter).strip(),
        }
        print(json.dumps(payload, ensure_ascii=False))
''',
        outputFile.path,
      ],
      runInShell: true,
    );

    if (result.exitCode != 0) {
      final message = '${result.stderr}'.trim();
      throw CbhImportException(
        message.isEmpty
            ? 'CBH sonrasi hamle cikartma basarisiz oldu.'
            : 'CBH sonrasi hamle cikartma basarisiz oldu: $message',
      );
    }

    final stdout = '${result.stdout}';
    final games = <CbhStructuredGame>[];
    for (final rawLine in const LineSplitter().convert(stdout)) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }
      final json = jsonDecode(line);
      if (json is! Map<String, dynamic>) {
        continue;
      }
      games.add(
        CbhStructuredGame(
          headers: Map<String, String>.from(json['headers'] as Map),
          uciMoves: List<String>.from(json['uciMoves'] as List<dynamic>),
          pgn: json['pgn'] as String,
        ),
      );
    }
    return games;
  }

  Future<File> _prepareToolFile(String filename) async {
    const toolFiles = <String>[
      'cbh2pgn.py',
      'game.py',
      'header.py',
      'player.py',
      'tournament.py',
    ];

    final toolDirectory = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}chesscoach_cbh2pgn',
    );
    if (!await toolDirectory.exists()) {
      await toolDirectory.create(recursive: true);
    }

    for (final toolFile in toolFiles) {
      final destination = File(
        '${toolDirectory.path}${Platform.pathSeparator}$toolFile',
      );

      final assetPath = 'third_party/cbh2pgn/$toolFile';
      try {
        final bytes = await rootBundle.load(assetPath);
        await destination.writeAsBytes(
          bytes.buffer.asUint8List(),
          flush: true,
        );
      } catch (_) {
        throw CbhImportException(
          'CBH donusturucu araci yuklenemedi: $assetPath bulunamadi.',
        );
      }
    }

    final scriptFile = File(
      '${toolDirectory.path}${Platform.pathSeparator}$filename',
    );
    if (!await scriptFile.exists()) {
      throw const CbhImportException(
        'CBH donusturucu araci hazirlanamadi.',
      );
    }
    return scriptFile;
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
      '${Directory.systemTemp.path}${Platform.pathSeparator}chesscoach_cbv${Platform.pathSeparator}${cbvFile.uri.pathSegments.last.replaceAll('.', '_')}',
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

      final outputPath =
          '${extractionDirectory.path}${Platform.pathSeparator}${normalizedName.replaceAll('/', Platform.pathSeparator)}';
      if (entry.isFile) {
        final outputFile = File(outputPath);
        await outputFile.parent.create(recursive: true);
        await outputFile.writeAsBytes(entry.content as List<int>, flush: true);
      } else {
        await Directory(outputPath).create(recursive: true);
      }
    }

    return extractionDirectory;
  }

  String get _pythonExecutable => Platform.isWindows ? 'py' : 'python3';
}

class CbhImportException implements Exception {
  const CbhImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CbhImportResult {
  const CbhImportResult({
    required this.rawPgn,
    required this.exportedPgnPath,
    required this.games,
  });

  final String rawPgn;
  final String exportedPgnPath;
  final List<CbhStructuredGame> games;
}

class CbhStructuredGame {
  const CbhStructuredGame({
    required this.headers,
    required this.uciMoves,
    required this.pgn,
  });

  final Map<String, String> headers;
  final List<String> uciMoves;
  final String pgn;
}

class CbhDatabaseFamily {
  const CbhDatabaseFamily({
    required this.basename,
    required this.directoryPath,
    required this.relatedFiles,
    required this.existingExtensions,
    required this.missingExtensions,
  });

  final String basename;
  final String directoryPath;
  final List<String> relatedFiles;
  final List<String> existingExtensions;
  final List<String> missingExtensions;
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
