import 'dart:io';

import 'package:flutter/services.dart';

class CbhImportService {
  const CbhImportService();

  Future<CbhImportResult> convertToPgn(String cbhPath) async {
    final inputFile = File(cbhPath);
    if (!await inputFile.exists()) {
      throw const CbhImportException('Secilen CBH dosyasi bulunamadi.');
    }
    if (!cbhPath.toLowerCase().endsWith('.cbh')) {
      throw const CbhImportException(
          'CBH ice aktarma icin .cbh dosyasi secin.');
    }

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

    final rawPgn = await outputFile.readAsString();
    if (rawPgn.trim().isEmpty) {
      throw const CbhImportException(
        'CBH dosyasi okundu ancak aktarilabilir oyun bulunamadi.',
      );
    }
    return CbhImportResult(
      rawPgn: rawPgn,
      exportedPgnPath: outputFile.path,
    );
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
  });

  final String rawPgn;
  final String exportedPgnPath;
}
