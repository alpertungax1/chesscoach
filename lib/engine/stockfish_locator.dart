import 'dart:io';

class StockfishLocation {
  const StockfishLocation({
    required this.expectedRelativePath,
    required this.candidates,
    this.resolvedPath,
  });

  final String expectedRelativePath;
  final List<String> candidates;
  final String? resolvedPath;

  bool get exists => resolvedPath != null;
}

class StockfishLocator {
  static StockfishLocation locate() {
    try {
      final customPathFile = File(
        _join(Directory.current.absolute.path, 'engine_path.txt'),
      );
      if (customPathFile.existsSync()) {
        final customPath = customPathFile.readAsStringSync().trim();
        if (customPath.isNotEmpty && File(customPath).existsSync()) {
          return StockfishLocation(
            expectedRelativePath: '(Ozel Secim) $customPath',
            candidates: [customPath],
            resolvedPath: customPath,
          );
        }
      }
    } catch (_) {
      // Ignore read errors
    }

    final relativePath = _relativePathForPlatform();
    final candidates = _candidateRoots()
        .map((root) => _join(root, relativePath))
        .toSet()
        .toList();

    for (final candidate in candidates) {
      if (File(candidate).existsSync()) {
        return StockfishLocation(
          expectedRelativePath: relativePath,
          candidates: candidates,
          resolvedPath: candidate,
        );
      }
    }

    return StockfishLocation(
      expectedRelativePath: relativePath,
      candidates: candidates,
    );
  }

  static String _relativePathForPlatform() {
    if (Platform.isWindows) {
      return _join('stockfish', 'stockfish-windows-x86-64-avx2.exe');
    }
    if (Platform.isLinux) {
      return _join('stockfish', 'stockfish-linux-x86-64');
    }
    if (Platform.isMacOS) {
      return _join('stockfish', 'stockfish-macos');
    }
    return _join('stockfish', 'stockfish');
  }

  static List<String> _candidateRoots() {
    final roots = <String>{
      Directory.current.absolute.path,
      File(Platform.resolvedExecutable).parent.absolute.path,
      File(Platform.resolvedExecutable).parent.parent.absolute.path,
    };

    for (final seed in roots.toList()) {
      roots.addAll(_walkUp(seed, depth: 8));
    }

    return roots.toList();
  }

  static Iterable<String> _walkUp(String start, {required int depth}) sync* {
    var current = Directory(start).absolute;
    for (var i = 0; i < depth; i++) {
      yield current.path;
      final parent = current.parent;
      if (parent.path == current.path) {
        break;
      }
      current = parent;
    }
  }

  static String _join(String left, String right) {
    final normalizedLeft = left.endsWith(Platform.pathSeparator)
        ? left.substring(0, left.length - 1)
        : left;
    final normalizedRight = right.startsWith(Platform.pathSeparator)
        ? right.substring(1)
        : right;
    return '$normalizedLeft${Platform.pathSeparator}$normalizedRight';
  }
}
