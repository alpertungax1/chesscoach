import 'dart:async';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/engine/chess_engine.dart';
import 'package:chesscoach/engine/uci_parser.dart';

class MobileStockfish implements ChessEngine {
  MobileStockfish();

  @override
  Stream<PositionAnalysis> get analysisStream =>
      const Stream<PositionAnalysis>.empty();

  @override
  Future<PositionAnalysis> analyze({int depth = 18, int multiPv = 3}) {
    throw UnimplementedError(
      'Mobil Stockfish implementasyonu sonraki fazda tamamlanacak.',
    );
  }

  @override
  Future<void> cancelAnalysis() async {}

  @override
  Future<void> newGame() async {}

  @override
  Future<void> setPosition({
    String? fen,
    List<String> moves = const <String>[],
  }) async {}

  @override
  Future<void> start() async {
    UciParser();
  }

  @override
  Future<void> stop() async {}
}
