import 'dart:io';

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

    final scriptFile = await _findToolFile('cbh2pgn.py');
    final toolDirectory = scriptFile.parent;

    await _ensurePythonAvailable();
    await _ensurePythonChessInstalled();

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

  Future<void> _ensurePythonChessInstalled() async {
    final probe = await Process.run(
      _pythonExecutable,
      const <String>['-c', 'import chess'],
      runInShell: true,
    );
    if (probe.exitCode == 0) {
      return;
    }

    final install = await Process.run(
      _pythonExecutable,
      const <String>['-m', 'pip', 'install', 'python-chess'],
      runInShell: true,
    );
    if (install.exitCode != 0) {
      final message = '${install.stderr}'.trim();
      throw CbhImportException(
        message.isEmpty
            ? 'python-chess bagimliligi yuklenemedi.'
            : 'python-chess yuklenemedi: $message',
      );
    }
  }

  Future<File> _findToolFile(String filename) async {
    final baseDirectories = <String>{
      Directory.current.path,
      File(Platform.resolvedExecutable).parent.path,
    };

    for (final baseDirectory in baseDirectories) {
      final file = File(
        '$baseDirectory${Platform.pathSeparator}third_party${Platform.pathSeparator}cbh2pgn${Platform.pathSeparator}$filename',
      );
      if (await file.exists()) {
        return file;
      }
    }

    throw const CbhImportException(
      'CBH donusturucu araci bulunamadi. third_party/cbh2pgn eksik gorunuyor.',
    );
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
