import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:chesscoach/engine/chess_engine.dart';
import 'package:chesscoach/engine/desktop_stockfish.dart';
import 'package:chesscoach/engine/mobile_stockfish.dart';
import 'package:chesscoach/engine/stockfish_locator.dart';

class EngineFactory {
  static bool _useEmbeddedMobileEngine = true;
  static String? _mobileCustomEnginePath;

  static bool get useEmbeddedMobileEngine => _useEmbeddedMobileEngine;
  static String? get mobileCustomEnginePath => _mobileCustomEnginePath;

  static void configureMobileEngine({
    required bool useEmbedded,
    String? customPath,
  }) {
    _useEmbeddedMobileEngine = useEmbedded;
    _mobileCustomEnginePath =
        customPath?.trim().isEmpty == true ? null : customPath?.trim();
  }

  static ChessEngine create() {
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      if (!_useEmbeddedMobileEngine &&
          _mobileCustomEnginePath != null &&
          File(_mobileCustomEnginePath!).existsSync()) {
        return DesktopStockfish(enginePath: _mobileCustomEnginePath!);
      }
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
