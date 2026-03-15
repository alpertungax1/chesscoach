import 'dart:async';

import 'package:chesscoach/domain/models/analysis_models.dart';

abstract class ChessEngine {
  Stream<PositionAnalysis> get analysisStream;

  Future<void> start();

  Future<void> stop();

  Future<void> newGame();

  Future<void> setPosition(
      {String? fen, List<String> moves = const <String>[]});

  Future<PositionAnalysis> analyze({int depth = 18, int multiPv = 3});

  Future<void> cancelAnalysis();
}
