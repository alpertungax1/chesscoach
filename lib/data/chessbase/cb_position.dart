/// A small chess position model with the ChessBase "encoding lists".
///
/// Besides the board it keeps, for every side and piece type, a list of squares
/// whose *order* is meaningful: the format addresses a piece by its slot index
/// in that list, and the list order is the order in which the pieces appeared
/// (file-major initial scan, then promotion order). Pawns occupy eight slots and
/// keep their slot for the whole game.
library;

import 'dart:typed_data';

import 'package:chesscoach/data/chessbase/cb_tables.dart';

const String cbStartFen =
    'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

const Map<String, int> _charToPiece = <String, int>{
  'p': cbPawn,
  'n': cbKnight,
  'b': cbBishop,
  'r': cbRook,
  'q': cbQueen,
  'k': cbKing,
};

const Map<int, String> _pieceToChar = <int, String>{
  cbPawn: 'p',
  cbKnight: 'n',
  cbBishop: 'b',
  cbRook: 'r',
  cbQueen: 'q',
  cbKing: 'k',
};

int cbPieceType(int piece) => piece < 0 ? -piece : piece;
int cbPieceSide(int piece) => piece < 0 ? cbBlack : cbWhite;

String cbPieceChar(int piece) {
  if (piece == 0) {
    return '';
  }
  final char = _pieceToChar[cbPieceType(piece)]!;
  return piece > 0 ? char.toUpperCase() : char;
}

String cbSideName(int side) => side == cbWhite ? 'w' : 'b';

int cbFileOf(int square) => square & 7;
int cbRankOf(int square) => square >> 3;

String cbSquareName(int square) => square < 0
    ? '-'
    : '${String.fromCharCode(97 + (square & 7))}${1 + (square >> 3)}';

int cbSquareIndex(String name) =>
    (name.codeUnitAt(0) - 97) + (name.codeUnitAt(1) - 49) * 8;

const List<List<int>> _knightOffsets = <List<int>>[
  <int>[1, 2],
  <int>[2, 1],
  <int>[2, -1],
  <int>[1, -2],
  <int>[-1, -2],
  <int>[-2, -1],
  <int>[-2, 1],
  <int>[-1, 2],
];

const List<List<int>> _kingOffsets = <List<int>>[
  <int>[0, 1],
  <int>[1, 1],
  <int>[1, 0],
  <int>[1, -1],
  <int>[0, -1],
  <int>[-1, -1],
  <int>[-1, 0],
  <int>[-1, 1],
];

const List<List<int>> _rookDirections = <List<int>>[
  <int>[0, 1],
  <int>[1, 0],
  <int>[0, -1],
  <int>[-1, 0],
];

const List<List<int>> _bishopDirections = <List<int>>[
  <int>[1, 1],
  <int>[1, -1],
  <int>[-1, -1],
  <int>[-1, 1],
];

/// A processed move. `promo` is one of the piece constants or 0.
class CbMove {
  const CbMove({
    required this.from,
    required this.to,
    this.promo = 0,
    this.rookFrom,
    this.rookTo,
    this.nullMove = false,
  });

  const CbMove.nullMove()
      : from = -1,
        to = -1,
        promo = 0,
        rookFrom = null,
        rookTo = null,
        nullMove = true;

  final int from;
  final int to;
  final int promo;
  final int? rookFrom;
  final int? rookTo;
  final bool nullMove;

  String get uci => nullMove
      ? '0000'
      : cbSquareName(from) +
          cbSquareName(to) +
          (promo == 0 ? '' : cbPieceChar(promo).toLowerCase());
}

class _SideLists {
  List<int> king = <int>[];
  List<int> queen = <int>[];
  List<int> rook = <int>[];
  List<int> bishop = <int>[];
  List<int> knight = <int>[];
  List<int> pawns = List<int>.filled(8, -1);

  void clear() {
    king = <int>[];
    queen = <int>[];
    rook = <int>[];
    bishop = <int>[];
    knight = <int>[];
    pawns = List<int>.filled(8, -1);
  }

  List<int> forType(int type) {
    switch (type) {
      case cbKing:
        return king;
      case cbQueen:
        return queen;
      case cbRook:
        return rook;
      case cbBishop:
        return bishop;
      case cbKnight:
        return knight;
      case cbPawn:
        return pawns;
      default:
        return const <int>[];
    }
  }
}

class CbPosition {
  CbPosition([String fen = cbStartFen]) {
    fromFen(fen);
  }

  final Int8List board = Int8List(64);
  int turn = cbWhite;
  int ep = -1;
  int fullMove = 1;
  bool whiteKingSide = false;
  bool whiteQueenSide = false;
  bool blackKingSide = false;
  bool blackQueenSide = false;

  final _SideLists _white = _SideLists();
  final _SideLists _black = _SideLists();

  _SideLists _lists(int side) => side == cbWhite ? _white : _black;

  List<int> slots(int side, int type) => _lists(side).forType(type);

  int slotSquare(int side, int type, int slot) {
    final list = _lists(side).forType(type);
    if (slot < 0 || slot >= list.length) {
      return -1;
    }
    final square = list[slot];
    return square < 0 ? -1 : square;
  }

  int pawnSlot(int square) {
    final piece = board[square];
    if (piece == 0) {
      return -1;
    }
    return _lists(cbPieceSide(piece)).pawns.indexOf(square);
  }

  CbPosition copy() {
    final other = CbPosition.__empty();
    other.board.setAll(0, board);
    other.turn = turn;
    other.ep = ep;
    other.fullMove = fullMove;
    other.whiteKingSide = whiteKingSide;
    other.whiteQueenSide = whiteQueenSide;
    other.blackKingSide = blackKingSide;
    other.blackQueenSide = blackQueenSide;
    other._white.king = List<int>.of(_white.king);
    other._white.queen = List<int>.of(_white.queen);
    other._white.rook = List<int>.of(_white.rook);
    other._white.bishop = List<int>.of(_white.bishop);
    other._white.knight = List<int>.of(_white.knight);
    other._white.pawns = List<int>.of(_white.pawns);
    other._black.king = List<int>.of(_black.king);
    other._black.queen = List<int>.of(_black.queen);
    other._black.rook = List<int>.of(_black.rook);
    other._black.bishop = List<int>.of(_black.bishop);
    other._black.knight = List<int>.of(_black.knight);
    other._black.pawns = List<int>.of(_black.pawns);
    return other;
  }

  CbPosition.__empty();

  void fromFen(String fen) {
    final fields = fen.trim().split(RegExp(r'\s+'));
    final placement = fields.isNotEmpty ? fields[0] : '';
    final side = fields.length > 1 ? fields[1] : 'w';
    final castling = fields.length > 2 ? fields[2] : '-';
    final epField = fields.length > 3 ? fields[3] : '-';
    final fullMoveField = fields.length > 5 ? fields[5] : '1';

    board.fillRange(0, 64, cbEmpty);
    _white.clear();
    _black.clear();

    var rank = 7;
    var file = 0;
    for (final char in placement.split('')) {
      if (char == '/') {
        rank--;
        file = 0;
        continue;
      }
      final digit = int.tryParse(char);
      if (digit != null) {
        file += digit;
        continue;
      }
      final lower = char.toLowerCase();
      final type = _charToPiece[lower];
      if (type == null) {
        throw FormatException('bad FEN piece $char');
      }
      final piece = char == lower ? -type : type;
      board[rank * 8 + file] = piece;
      file++;
    }

    // Encoding lists: file-major scan, exactly the order CBase16 uses.
    for (var f = 0; f < 8; f++) {
      for (var r = 0; r < 8; r++) {
        final square = r * 8 + f;
        final piece = board[square];
        if (piece != 0) {
          _addToLists(cbPieceSide(piece), cbPieceType(piece), square);
        }
      }
    }

    turn = side == 'b' ? cbBlack : cbWhite;
    whiteKingSide = castling.contains('K');
    whiteQueenSide = castling.contains('Q');
    blackKingSide = castling.contains('k');
    blackQueenSide = castling.contains('q');
    ep = epField == '-' ? -1 : cbSquareIndex(epField);
    fullMove = int.tryParse(fullMoveField) ?? 1;
  }

  void _addToLists(int side, int type, int square) {
    final lists = _lists(side);
    if (type == cbPawn) {
      final free = lists.pawns.indexOf(-1);
      if (free >= 0) {
        lists.pawns[free] = square;
      }
      return;
    }
    lists.forType(type).add(square);
  }

  void _removeFromLists(int side, int type, int square) {
    final list = _lists(side).forType(type);
    final index = list.indexOf(square);
    if (index < 0) {
      return;
    }
    if (type == cbPawn) {
      list[index] = -1;
    } else {
      list.removeAt(index);
    }
  }

  String fen() {
    final rows = <String>[];
    for (var rank = 7; rank >= 0; rank--) {
      final row = StringBuffer();
      var empty = 0;
      for (var file = 0; file < 8; file++) {
        final piece = board[rank * 8 + file];
        if (piece == 0) {
          empty++;
          continue;
        }
        if (empty > 0) {
          row.write(empty);
          empty = 0;
        }
        row.write(cbPieceChar(piece));
      }
      if (empty > 0) {
        row.write(empty);
      }
      rows.add(row.toString());
    }
    final castling = <String>[
      if (whiteKingSide) 'K',
      if (whiteQueenSide) 'Q',
      if (blackKingSide) 'k',
      if (blackQueenSide) 'q',
    ].join();
    return '${rows.join('/')} ${cbSideName(turn)} '
        '${castling.isEmpty ? '-' : castling} '
        '${ep < 0 ? '-' : cbSquareName(ep)} 0 $fullMove';
  }

  int kingSquare(int side) {
    for (var square = 0; square < 64; square++) {
      if (board[square] == side * cbKing) {
        return square;
      }
    }
    return -1;
  }

  /// Is [square] attacked by pieces of [by]?
  bool attacked(int square, int by) {
    final f0 = cbFileOf(square);
    final r0 = cbRankOf(square);

    final pawnRank = by == cbWhite ? r0 - 1 : r0 + 1;
    if (pawnRank >= 0 && pawnRank < 8) {
      for (final df in const <int>[-1, 1]) {
        final f = f0 + df;
        if (f < 0 || f > 7) {
          continue;
        }
        if (board[pawnRank * 8 + f] == by * cbPawn) {
          return true;
        }
      }
    }

    for (final offset in _knightOffsets) {
      final f = f0 + offset[0];
      final r = r0 + offset[1];
      if (f < 0 || f > 7 || r < 0 || r > 7) {
        continue;
      }
      if (board[r * 8 + f] == by * cbKnight) {
        return true;
      }
    }

    for (final offset in _kingOffsets) {
      final f = f0 + offset[0];
      final r = r0 + offset[1];
      if (f < 0 || f > 7 || r < 0 || r > 7) {
        continue;
      }
      if (board[r * 8 + f] == by * cbKing) {
        return true;
      }
    }

    for (final direction in _rookDirections) {
      var f = f0 + direction[0];
      var r = r0 + direction[1];
      while (f >= 0 && f < 8 && r >= 0 && r < 8) {
        final piece = board[r * 8 + f];
        if (piece != 0) {
          if (cbPieceSide(piece) == by) {
            final type = cbPieceType(piece);
            if (type == cbRook || type == cbQueen) {
              return true;
            }
          }
          break;
        }
        f += direction[0];
        r += direction[1];
      }
    }

    for (final direction in _bishopDirections) {
      var f = f0 + direction[0];
      var r = r0 + direction[1];
      while (f >= 0 && f < 8 && r >= 0 && r < 8) {
        final piece = board[r * 8 + f];
        if (piece != 0) {
          if (cbPieceSide(piece) == by) {
            final type = cbPieceType(piece);
            if (type == cbBishop || type == cbQueen) {
              return true;
            }
          }
          break;
        }
        f += direction[0];
        r += direction[1];
      }
    }
    return false;
  }

  bool inCheck([int? side]) {
    final checkedSide = side ?? turn;
    final king = kingSquare(checkedSide);
    return king >= 0 && attacked(king, -checkedSide);
  }

  bool pathClear(int from, int to) {
    final f0 = cbFileOf(from);
    final r0 = cbRankOf(from);
    final f1 = cbFileOf(to);
    final r1 = cbRankOf(to);
    final df = (f1 - f0).sign;
    final dr = (r1 - r0).sign;
    if (df == 0 && dr == 0) {
      return true;
    }
    var f = f0 + df;
    var r = r0 + dr;
    while (f != f1 || r != r1) {
      if (board[r * 8 + f] != 0) {
        return false;
      }
      f += df;
      r += dr;
    }
    return true;
  }

  bool canReach(int type, int from, int to) {
    if (from == to) {
      return false;
    }
    final df = cbFileOf(to) - cbFileOf(from);
    final dr = cbRankOf(to) - cbRankOf(from);
    switch (type) {
      case cbKnight:
        return (df.abs() == 1 && dr.abs() == 2) ||
            (df.abs() == 2 && dr.abs() == 1);
      case cbKing:
        return df.abs() <= 1 && dr.abs() <= 1;
      case cbBishop:
        return df.abs() == dr.abs() && pathClear(from, to);
      case cbRook:
        return (df == 0 || dr == 0) && pathClear(from, to);
      case cbQueen:
        return (df == 0 || dr == 0 || df.abs() == dr.abs()) &&
            pathClear(from, to);
      default:
        return false;
    }
  }

  /// Apply a move. Returns the captured piece code (0 if none).
  int apply(CbMove move) {
    final from = move.from;
    final to = move.to;
    final promo = move.promo;
    final piece = board[from];
    if (piece == 0) {
      throw StateError('no piece on ${cbSquareName(from)}');
    }
    final side = cbPieceSide(piece);
    final type = cbPieceType(piece);
    final lists = _lists(side);
    final isPawn = type == cbPawn;
    final movingList = lists.forType(type);
    final slot = movingList.indexOf(from);

    var capturedSquare = -1;
    var capturedPiece = 0;
    final isEnPassant =
        isPawn && board[to] == 0 && cbFileOf(from) != cbFileOf(to);
    if (isEnPassant) {
      capturedSquare = to - 8 * side;
      capturedPiece = board[capturedSquare];
    } else if (board[to] != 0) {
      capturedSquare = to;
      capturedPiece = board[to];
    }

    if (capturedPiece != 0) {
      _removeFromLists(
        cbPieceSide(capturedPiece),
        cbPieceType(capturedPiece),
        capturedSquare,
      );
      board[capturedSquare] = cbEmpty;
    }

    board[from] = cbEmpty;
    if (promo != 0) {
      board[to] = side * promo;
      if (slot >= 0) {
        movingList[slot] = -1;
      }
      lists.forType(promo).add(to);
    } else {
      board[to] = piece;
      if (slot >= 0) {
        movingList[slot] = to;
      } else {
        movingList.add(to);
      }
    }

    if (type == cbKing) {
      var rookFrom = move.rookFrom;
      var rookTo = move.rookTo;
      if (rookFrom == null &&
          rookTo == null &&
          (cbFileOf(to) - cbFileOf(from)).abs() == 2) {
        final kingSide = to > from;
        rookFrom = kingSide ? from + 3 : from - 4;
        rookTo = from + (kingSide ? 1 : -1);
      }
      if (rookFrom != null && rookTo != null && board[rookFrom] != 0) {
        final rook = board[rookFrom];
        board[rookFrom] = cbEmpty;
        board[rookTo] = rook;
        final rookList = lists.rook;
        final rookIndex = rookList.indexOf(rookFrom);
        if (rookIndex >= 0) {
          rookList[rookIndex] = rookTo;
        }
      }
    }

    if (type == cbKing) {
      if (side == cbWhite) {
        whiteKingSide = false;
        whiteQueenSide = false;
      } else {
        blackKingSide = false;
        blackQueenSide = false;
      }
    }
    if (type == cbRook) {
      if (from == 0) {
        whiteQueenSide = false;
      } else if (from == 7) {
        whiteKingSide = false;
      } else if (from == 56) {
        blackQueenSide = false;
      } else if (from == 63) {
        blackKingSide = false;
      }
    }
    if (capturedSquare == 0) {
      whiteQueenSide = false;
    } else if (capturedSquare == 7) {
      whiteKingSide = false;
    } else if (capturedSquare == 56) {
      blackQueenSide = false;
    } else if (capturedSquare == 63) {
      blackKingSide = false;
    }

    ep = isPawn && (to - from).abs() == 16 ? (from + to) ~/ 2 : -1;
    if (side == cbBlack) {
      fullMove++;
    }
    turn = -side;
    return capturedPiece;
  }

  List<CbMove> legalMoves() => _legalMoves(firstOnly: false);

  bool hasLegalMove() => _legalMoves(firstOnly: true).isNotEmpty;

  List<CbMove> _legalMoves({required bool firstOnly}) {
    final out = <CbMove>[];
    final side = turn;
    for (var from = 0; from < 64; from++) {
      final piece = board[from];
      if (piece == 0 || cbPieceSide(piece) != side) {
        continue;
      }
      final type = cbPieceType(piece);
      final f0 = cbFileOf(from);
      final r0 = cbRankOf(from);

      if (type == cbPawn) {
        final direction = side;
        final one = from + 8 * direction;
        if (one >= 0 && one < 64 && board[one] == 0) {
          _pushPawnMoves(out, from, one, side);
          if (firstOnly && out.isNotEmpty) {
            return out;
          }
          final startRank = side == cbWhite ? 1 : 6;
          final two = from + 16 * direction;
          if (r0 == startRank && board[two] == 0) {
            final move = CbMove(from: from, to: two);
            if (isLegal(move)) {
              out.add(move);
              if (firstOnly) {
                return out;
              }
            }
          }
        }
        for (final df in const <int>[-1, 1]) {
          final f = f0 + df;
          final r = r0 + direction;
          if (f < 0 || f > 7 || r < 0 || r > 7) {
            continue;
          }
          final to = r * 8 + f;
          final target = board[to];
          if (target != 0 && cbPieceSide(target) != side) {
            _pushPawnMoves(out, from, to, side);
          } else if (target == 0 && to == ep) {
            final move = CbMove(from: from, to: to);
            if (isLegal(move)) {
              out.add(move);
            }
          }
          if (firstOnly && out.isNotEmpty) {
            return out;
          }
        }
        continue;
      }

      if (type == cbKnight || type == cbKing) {
        final offsets = type == cbKnight ? _knightOffsets : _kingOffsets;
        for (final offset in offsets) {
          final f = f0 + offset[0];
          final r = r0 + offset[1];
          if (f < 0 || f > 7 || r < 0 || r > 7) {
            continue;
          }
          final to = r * 8 + f;
          final target = board[to];
          if (target != 0 && cbPieceSide(target) == side) {
            continue;
          }
          final move = CbMove(from: from, to: to);
          if (isLegal(move)) {
            out.add(move);
            if (firstOnly) {
              return out;
            }
          }
        }
        continue;
      }

      final directions = type == cbBishop
          ? _bishopDirections
          : type == cbRook
              ? _rookDirections
              : <List<int>>[..._rookDirections, ..._bishopDirections];
      for (final direction in directions) {
        var f = f0 + direction[0];
        var r = r0 + direction[1];
        while (f >= 0 && f < 8 && r >= 0 && r < 8) {
          final to = r * 8 + f;
          final target = board[to];
          if (target != 0) {
            if (cbPieceSide(target) != side) {
              final move = CbMove(from: from, to: to);
              if (isLegal(move)) {
                out.add(move);
                if (firstOnly) {
                  return out;
                }
              }
            }
            break;
          }
          final move = CbMove(from: from, to: to);
          if (isLegal(move)) {
            out.add(move);
            if (firstOnly) {
              return out;
            }
          }
          f += direction[0];
          r += direction[1];
        }
      }
    }

    // Castling (classical geometry; ChessBase start positions can still be
    // decoded because the token carries the actual rook squares).
    final home = side == cbWhite ? 4 : 60;
    if (board[home] == side * cbKing && !attacked(home, -side)) {
      final kingRight = side == cbWhite ? whiteKingSide : blackKingSide;
      final queenRight = side == cbWhite ? whiteQueenSide : blackQueenSide;
      if (kingRight &&
          board[home + 3] == side * cbRook &&
          board[home + 1] == 0 &&
          board[home + 2] == 0 &&
          !attacked(home + 1, -side) &&
          !attacked(home + 2, -side)) {
        out.add(CbMove(from: home, to: home + 2));
        if (firstOnly) {
          return out;
        }
      }
      if (queenRight &&
          board[home - 4] == side * cbRook &&
          board[home - 1] == 0 &&
          board[home - 2] == 0 &&
          board[home - 3] == 0 &&
          !attacked(home - 1, -side) &&
          !attacked(home - 2, -side)) {
        out.add(CbMove(from: home, to: home - 2));
        if (firstOnly) {
          return out;
        }
      }
    }
    return out;
  }

  void _pushPawnMoves(
    List<CbMove> out,
    int from,
    int to,
    int side,
  ) {
    final lastRank = side == cbWhite ? 7 : 0;
    if (cbRankOf(to) == lastRank) {
      for (final promo in const <int>[
        cbQueen,
        cbRook,
        cbBishop,
        cbKnight,
      ]) {
        final move = CbMove(from: from, to: to, promo: promo);
        if (isLegal(move)) {
          out.add(move);
        }
      }
    } else {
      final move = CbMove(from: from, to: to);
      if (isLegal(move)) {
        out.add(move);
      }
    }
  }

  bool isLegal(CbMove move) {
    final side = turn;
    final test = copy();
    test.apply(move);
    return !test.inCheck(side);
  }

  bool canLegallyMove(int from, int to) {
    final piece = board[from];
    if (piece == 0 || cbPieceSide(piece) != turn) {
      return false;
    }
    final type = cbPieceType(piece);
    if (type == cbPawn) {
      final direction = turn;
      final df = cbFileOf(to) - cbFileOf(from);
      final dr = cbRankOf(to) - cbRankOf(from);
      final target = board[to];
      if (df == 0 && dr == direction && target == 0) {
        return isLegal(CbMove(from: from, to: to));
      }
      if (df == 0 &&
          dr == 2 * direction &&
          target == 0 &&
          board[from + 8 * direction] == 0 &&
          cbRankOf(from) == (turn == cbWhite ? 1 : 6)) {
        return isLegal(CbMove(from: from, to: to));
      }
      if (df.abs() == 1 &&
          dr == direction &&
          ((target != 0 && cbPieceSide(target) != turn) || to == ep)) {
        return isLegal(CbMove(from: from, to: to));
      }
      return false;
    }
    if (!canReach(type, from, to)) {
      return false;
    }
    final target = board[to];
    if (target != 0 && cbPieceSide(target) == turn) {
      return false;
    }
    return isLegal(CbMove(from: from, to: to));
  }

  /// SAN for [move] in the current position (does not apply the move).
  String toSan(CbMove move, {bool withSuffix = true}) {
    final from = move.from;
    final to = move.to;
    final promo = move.promo;
    final piece = board[from];
    if (piece == 0) {
      throw StateError('SAN: empty square ${cbSquareName(from)}');
    }
    final type = cbPieceType(piece);
    final target = board[to];
    final isEnPassant =
        type == cbPawn && cbFileOf(from) != cbFileOf(to) && target == 0;
    final capture = target != 0 || isEnPassant;

    String san;
    if (type == cbKing && (cbFileOf(to) - cbFileOf(from)).abs() == 2) {
      san = to > from ? 'O-O' : 'O-O-O';
    } else if (type == cbPawn) {
      final prefix =
          capture ? '${String.fromCharCode(97 + cbFileOf(from))}x' : '';
      san = '$prefix${cbSquareName(to)}';
      if (promo != 0) {
        san += '=${cbPieceChar(promo).toUpperCase()}';
      }
    } else {
      var disambiguation = '';
      var sameFile = false;
      var sameRank = false;
      var others = 0;
      for (var square = 0; square < 64; square++) {
        if (square == from) {
          continue;
        }
        final other = board[square];
        if (other == 0 ||
            cbPieceType(other) != type ||
            cbPieceSide(other) != turn) {
          continue;
        }
        if (!canLegallyMove(square, to)) {
          continue;
        }
        others++;
        if (cbFileOf(square) == cbFileOf(from)) {
          sameFile = true;
        }
        if (cbRankOf(square) == cbRankOf(from)) {
          sameRank = true;
        }
      }
      if (others > 0) {
        if (!sameFile) {
          disambiguation = String.fromCharCode(97 + cbFileOf(from));
        } else if (!sameRank) {
          disambiguation = '${1 + cbRankOf(from)}';
        } else {
          disambiguation = cbSquareName(from);
        }
      }
      san = cbPieceChar(piece).toUpperCase() +
          disambiguation +
          (capture ? 'x' : '') +
          cbSquareName(to);
    }

    if (withSuffix) {
      final next = copy();
      next.apply(move);
      if (next.inCheck(next.turn)) {
        san += next.hasLegalMove() ? '+' : '#';
      }
    }
    return san;
  }
}

/// Convenience helpers for UCI strings.
String cbMoveToUci(CbMove move) => move.uci;

CbMove cbUciToMove(String uci) {
  final promo = uci.length > 4 ? _charToPiece[uci[4].toLowerCase()] ?? 0 : 0;
  return CbMove(
    from: cbSquareIndex(uci.substring(0, 2)),
    to: cbSquareIndex(uci.substring(2, 4)),
    promo: promo,
  );
}
