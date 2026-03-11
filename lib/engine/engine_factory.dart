import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:chesscoach/engine/chess_engine.dart';
import 'package:chesscoach/engine/desktop_stockfish.dart';
import 'package:chesscoach/engine/mobile_stockfish.dart';
import 'package:chesscoach/engine/stockfish_locator.dart';

class EngineFactory {
  static ChessEngine create() {
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return MobileStockfish();
    }

    if (Platform.isWindows) {
      final location = StockfishLocator.locate();
      return DesktopStockfish(
        enginePath: location.resolvedPath ?? location.expectedRelativePath,
      );
    }

    if (Platform.isLinux) {
      final location = StockfishLocator.locate();
      return DesktopStockfish(
        enginePath: location.resolvedPath ?? location.expectedRelativePath,
      );
    }

    if (Platform.isMacOS) {
      final location = StockfishLocator.locate();
      return DesktopStockfish(
        enginePath: location.resolvedPath ?? location.expectedRelativePath,
      );
    }

    throw UnsupportedError('Bu platform desteklenmiyor.');
  }
}
