import 'package:dartchess/dartchess.dart' show PieceKind;
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/widgets.dart';
import 'package:chessground/chessground.dart' show PieceAssets;

const PieceAssets centeredCburnettPieceAssets = IMapConst({
  PieceKind.blackRook: AssetImage('assets/piece_sets/cburnett_centered/bR.png'),
  PieceKind.blackPawn: AssetImage('assets/piece_sets/cburnett_centered/bP.png'),
  PieceKind.blackKnight:
      AssetImage('assets/piece_sets/cburnett_centered/bN.png'),
  PieceKind.blackBishop:
      AssetImage('assets/piece_sets/cburnett_centered/bB.png'),
  PieceKind.blackQueen:
      AssetImage('assets/piece_sets/cburnett_centered/bQ.png'),
  PieceKind.blackKing: AssetImage('assets/piece_sets/cburnett_centered/bK.png'),
  PieceKind.whiteRook: AssetImage('assets/piece_sets/cburnett_centered/wR.png'),
  PieceKind.whitePawn: AssetImage('assets/piece_sets/cburnett_centered/wP.png'),
  PieceKind.whiteKnight:
      AssetImage('assets/piece_sets/cburnett_centered/wN.png'),
  PieceKind.whiteBishop:
      AssetImage('assets/piece_sets/cburnett_centered/wB.png'),
  PieceKind.whiteQueen:
      AssetImage('assets/piece_sets/cburnett_centered/wQ.png'),
  PieceKind.whiteKing: AssetImage('assets/piece_sets/cburnett_centered/wK.png'),
});
