import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/engine/chess_engine.dart';
import 'package:chesscoach/engine/uci_parser.dart';

class DesktopStockfish implements ChessEngine {
  DesktopStockfish({required this.enginePath});

  final String enginePath;
  final UciParser _parser = UciParser();
  final StreamController<PositionAnalysis> _analysisController =
      StreamController<PositionAnalysis>.broadcast();
  final Map<int, ParsedInfoLine> _pendingLines = <int, ParsedInfoLine>{};

  Process? _process;
  StreamSubscription<String>? _stdoutSubscription;
  StreamSubscription<String>? _stderrSubscription;
  StreamSubscription<int>? _exitSubscription;
  Completer<void>? _readyCompleter;
  Completer<PositionAnalysis>? _analysisCompleter;
  Completer<void>? _searchIdleCompleter;
  String _currentFen = kStartFen;
  int _searchGeneration = 0;
  bool _awaitingBestmove = false;

  @override
  Stream<PositionAnalysis> get analysisStream => _analysisController.stream;

  @override
  Future<void> start() async {
    if (_process != null) {
      return;
    }

    final binary = File(enginePath);
    if (!binary.existsSync()) {
      throw StateError('Stockfish dosyasi bulunamadi: $enginePath');
    }

    _process = await Process.start(enginePath, <String>[]);
    _stdoutSubscription = _process!.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(_handleLine);

    _stderrSubscription = _process!.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((_) {});

    _exitSubscription = _process!.exitCode.asStream().listen((_) {
      _onProcessExited();
    });

    _readyCompleter = Completer<void>();
    _send('uci');
    _send('isready');
    await _readyCompleter!.future.timeout(const Duration(seconds: 10));
    _send('setoption name Threads value 1');
    _send('setoption name Hash value 64');
    _readyCompleter = Completer<void>();
    _send('isready');
    await _readyCompleter!.future.timeout(const Duration(seconds: 10));
  }

  @override
  Future<void> stop() async {
    if (_process == null) {
      return;
    }
    _completeAnalysisWithCancellation();
    _send('quit');
    await _stdoutSubscription?.cancel();
    await _stderrSubscription?.cancel();
    await _exitSubscription?.cancel();
    _stdoutSubscription = null;
    _stderrSubscription = null;
    _exitSubscription = null;
    _process?.kill();
    _process = null;
    _awaitingBestmove = false;
    _completeSearchIdle();
    if (!_analysisController.isClosed) {
      // Keep stream usable across restarts by not closing broadcast permanently
      // if consumers are still attached; only cancel active analysis.
    }
  }

  @override
  Future<void> newGame() async {
    await start();
    await _waitForSearchIdle();
    _send('ucinewgame');
    _readyCompleter = Completer<void>();
    _send('isready');
    await _readyCompleter!.future.timeout(const Duration(seconds: 10));
  }

  @override
  Future<void> setPosition({
    String? fen,
    List<String> moves = const <String>[],
  }) async {
    await start();
    await _waitForSearchIdle();
    _currentFen = fen ?? kStartFen;
    final suffix = moves.isEmpty ? '' : ' moves ${moves.join(' ')}';
    if (_currentFen == kStartFen) {
      _send('position startpos$suffix');
    } else {
      _send('position fen $_currentFen$suffix');
    }
  }

  @override
  Future<PositionAnalysis> analyze({int depth = 18, int multiPv = 3}) async {
    await start();
    await _waitForSearchIdle();
    _pendingLines.clear();
    _completeAnalysisWithCancellation();
    final generation = ++_searchGeneration;
    _analysisCompleter = Completer<PositionAnalysis>();
    _awaitingBestmove = true;
    _searchIdleCompleter = Completer<void>();
    _send('setoption name MultiPV value $multiPv');
    _send('go depth $depth');
    try {
      final result = await _analysisCompleter!.future.timeout(
        const Duration(seconds: 30),
      );
      if (generation != _searchGeneration) {
        throw const AnalysisCancelledException();
      }
      return result.copyWith(source: result.source ?? 'local-engine');
    } on TimeoutException {
      _send('stop');
      _completeAnalysisWithCancellation();
      rethrow;
    }
  }

  @override
  Future<void> cancelAnalysis() async {
    if (_analysisCompleter == null && !_awaitingBestmove) {
      return;
    }
    _send('stop');
    _completeAnalysisWithCancellation();
    // Keep _awaitingBestmove true until bestmove arrives so the next go waits.
  }

  Future<void> _waitForSearchIdle() async {
    if (!_awaitingBestmove) {
      return;
    }
    final idle = _searchIdleCompleter;
    if (idle == null) {
      _awaitingBestmove = false;
      return;
    }
    try {
      await idle.future.timeout(const Duration(seconds: 5));
    } on TimeoutException {
      _awaitingBestmove = false;
      _completeSearchIdle();
    }
  }

  void _handleLine(String line) {
    if (line == 'readyok') {
      final ready = _readyCompleter;
      if (ready != null && !ready.isCompleted) {
        ready.complete();
      }
      return;
    }

    final info = _parser.parseInfo(line);
    if (info != null) {
      _pendingLines[info.multiPv] = info;
      return;
    }

    final bestMove = _parser.parseBestMove(line);
    if (bestMove == null) {
      return;
    }

    // Always clear search-busy state on bestmove (including after cancel).
    _awaitingBestmove = false;
    _completeSearchIdle();

    final completer = _analysisCompleter;
    if (completer == null || completer.isCompleted) {
      return;
    }

    final lines = _pendingLines.values.toList()
      ..sort((a, b) => a.multiPv.compareTo(b.multiPv));

    final analysis = PositionAnalysis(
      fen: _currentFen,
      depth: lines.fold<int>(
        0,
        (current, item) => item.depth > current ? item.depth : current,
      ),
      bestMove: bestMove,
      source: 'local-engine',
      lines: lines
          .map(
            (item) => EngineLine(
              multiPv: item.multiPv,
              depth: item.depth,
              score: item.score,
              principalVariation: item.pv,
            ),
          )
          .toList(),
    );

    if (!_analysisController.isClosed) {
      _analysisController.add(analysis);
    }
    completer.complete(analysis);
    _analysisCompleter = null;
  }

  void _completeAnalysisWithCancellation() {
    if (_analysisCompleter == null || _analysisCompleter!.isCompleted) {
      return;
    }
    _analysisCompleter!.completeError(
      const AnalysisCancelledException(),
      StackTrace.current,
    );
    _analysisCompleter = null;
  }

  void _completeSearchIdle() {
    final idle = _searchIdleCompleter;
    if (idle != null && !idle.isCompleted) {
      idle.complete();
    }
    _searchIdleCompleter = null;
  }

  void _onProcessExited() {
    _process = null;
    _awaitingBestmove = false;
    _completeSearchIdle();
    if (_analysisCompleter != null && !_analysisCompleter!.isCompleted) {
      _analysisCompleter!.completeError(
        StateError('Stockfish process exited unexpectedly.'),
        StackTrace.current,
      );
      _analysisCompleter = null;
    }
    if (_readyCompleter != null && !_readyCompleter!.isCompleted) {
      _readyCompleter!.completeError(
        StateError('Stockfish process exited unexpectedly.'),
        StackTrace.current,
      );
      _readyCompleter = null;
    }
  }

  void _send(String command) {
    _process?.stdin.writeln(command);
  }
}

class AnalysisCancelledException implements Exception {
  const AnalysisCancelledException();

  @override
  String toString() => 'Analysis cancelled';
}
