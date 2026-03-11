import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:chesscoach/engine/chess_engine.dart';
import 'package:chesscoach/engine/desktop_stockfish.dart';
import 'package:chesscoach/engine/mobile_stockfish.dart';

class EngineFactory {
  static ChessEngine create() {
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return MobileStockfish();
    }

    if (Platform.isWindows) {
      return DesktopStockfish(
        enginePath: 'stockfish/stockfish-windows-x86-64-avx2.exe',
      );
    }

    if (Platform.isLinux) {
      return DesktopStockfish(enginePath: 'stockfish/stockfish-linux-x86-64');
    }

    if (Platform.isMacOS) {
      return DesktopStockfish(enginePath: 'stockfish/stockfish-macos');
    }

    throw UnsupportedError('Bu platform desteklenmiyor.');
  }
}

