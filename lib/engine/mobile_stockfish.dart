import 'dart:async';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/engine/chess_engine.dart';
import 'package:chesscoach/engine/desktop_stockfish.dart'
    show AnalysisCancelledException;
import 'package:chesscoach/engine/uci_parser.dart';
import 'package:stockfish/stockfish.dart';

class MobileStockfish implements ChessEngine {
  MobileStockfish();

  final UciParser _parser = UciParser();
  final StreamController<PositionAnalysis> _analysisController =
      StreamController<PositionAnalysis>.broadcast();
  final Map<int, ParsedInfoLine> _pendingLines = <int, ParsedInfoLine>{};

  Stockfish? _engine;
  StreamSubscription<String>? _stdoutSubscription;
  Completer<void>? _readyCompleter;
  Completer<PositionAnalysis>? _analysisCompleter;
  String _currentFen = kStartFen;

  @override
  Stream<PositionAnalysis> get analysisStream => _analysisController.stream;

  @override
  Future<PositionAnalysis> analyze({int depth = 18, int multiPv = 3}) async {
    await start();
    _pendingLines.clear();
    _completeAnalysisWithCancellation();
    _analysisCompleter = Completer<PositionAnalysis>();
    _send('setoption name MultiPV value $multiPv');
    _send('go depth $depth');
    return _analysisCompleter!.future.timeout(const Duration(seconds: 120));
  }

  @override
  Future<void> cancelAnalysis() async {
    if (_analysisCompleter == null) {
      return;
    }
    _send('stop');
    _completeAnalysisWithCancellation();
  }

  @override
  Future<void> newGame() async {
    await start();
    _send('ucinewgame');
    _send('isready');
  }

  @override
  Future<void> setPosition({
    String? fen,
    List<String> moves = const <String>[],
  }) async {
    await start();
    _currentFen = fen ?? kStartFen;
    final suffix = moves.isEmpty ? '' : ' moves ${moves.join(' ')}';
    if (_currentFen == kStartFen) {
      _send('position startpos$suffix');
      return;
    }
    _send('position fen $_currentFen$suffix');
  }

  @override
  Future<void> start() async {
    if (_engine != null) {
      return;
    }

    _engine = await stockfishAsync();
    _stdoutSubscription = _engine!.stdout.listen(_handleLine);

    _readyCompleter = Completer<void>();
    _send('uci');
    _send('isready');
    await _readyCompleter!.future.timeout(const Duration(seconds: 20));
    _send('setoption name Threads value 1');
    _send('setoption name Hash value 32');
    _readyCompleter = Completer<void>();
    _send('isready');
    await _readyCompleter!.future.timeout(const Duration(seconds: 20));
  }

  @override
  Future<void> stop() async {
    if (_engine == null) {
      return;
    }
    _completeAnalysisWithCancellation();
    await _stdoutSubscription?.cancel();
    _engine?.dispose();
    _engine = null;
  }

  void _handleLine(String line) {
    if (line == 'readyok') {
      if (_readyCompleter != null && !_readyCompleter!.isCompleted) {
        _readyCompleter!.complete();
      }
      return;
    }

    final info = _parser.parseInfo(line);
    if (info != null) {
      _pendingLines[info.multiPv] = info;
      return;
    }

    final bestMove = _parser.parseBestMove(line);
    if (bestMove == null || _analysisCompleter == null) {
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

    _analysisController.add(analysis);
    if (_analysisCompleter != null && !_analysisCompleter!.isCompleted) {
      _analysisCompleter!.complete(analysis);
    }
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

  void _send(String command) {
    final engine = _engine;
    if (engine == null) {
      return;
    }
    engine.stdin = command;
  }
}
