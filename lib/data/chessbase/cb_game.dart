/// Decoder for ChessBase game records (`.cbg`) and headers (`.cbh`).
///
/// This is a Dart port of the verified reference decoder. See
/// `docs/CB-FORMAT.md` in the `chessbase-format` project for the full format
/// description; the comments here focus on the invariants that matter for the
/// port.
library;

import 'dart:typed_data';

import 'package:chesscoach/data/chessbase/cb_position.dart';
import 'package:chesscoach/data/chessbase/cb_tables.dart';

const int cbDatabaseHeaderSize = 46;
const int cbRecordSize = 46;

const List<String> cbResultNames = <String>[
  '0-1',
  '1/2-1/2',
  '1-0',
];

String cbResultToPgn(int code) =>
    code >= 0 && code < cbResultNames.length ? cbResultNames[code] : '*';

int _be16(Uint8List bytes, int offset) =>
    (bytes[offset] << 8) | bytes[offset + 1];

int _be24(Uint8List bytes, int offset) =>
    (bytes[offset] << 16) | (bytes[offset + 1] << 8) | bytes[offset + 2];

int _be32(Uint8List bytes, int offset) =>
    (bytes[offset] << 24) |
    (bytes[offset + 1] << 16) |
    (bytes[offset + 2] << 8) |
    bytes[offset + 3];

int cbGameCount(Uint8List cbh) {
  final count = (cbh.length - cbDatabaseHeaderSize) ~/ cbRecordSize;
  return count < 0 ? 0 : count;
}

class CbDate {
  const CbDate({required this.year, required this.month, required this.day});

  final int year;
  final int month;
  final int day;
}

CbDate cbDecodeDate(int value) => CbDate(
      year: value >> 9,
      month: (value >> 5) & 0x0F,
      day: value & 0x1F,
    );

class CbEco {
  const CbEco({required this.index, required this.sub, required this.code});

  final int index;
  final int sub;
  final String code;
}

CbEco cbDecodeEco(int value) {
  final index = value >> 7;
  final sub = value & 0x7F;
  final letterIndex = index ~/ 100;
  final letter =
      letterIndex >= 0 && letterIndex < 5 ? 'ABCDE'[letterIndex] : '?';
  final number = index % 100;
  return CbEco(
    index: index,
    sub: sub,
    code: '$letter${number.toString().padLeft(2, '0')}',
  );
}

class CbGameHeader {
  const CbGameHeader({
    required this.index,
    required this.flags,
    required this.gameOffset,
    required this.annotationOffset,
    required this.white,
    required this.black,
    required this.tournament,
    required this.annotator,
    required this.source,
    required this.date,
    required this.resultCode,
    required this.result,
    required this.evaluation,
    required this.round,
    required this.subRound,
    required this.whiteElo,
    required this.blackElo,
    required this.eco,
    required this.medal,
    required this.flagBytes,
    required this.variationCount,
    required this.moveCount,
    required this.raw,
  });

  final int index;
  final int flags;
  final int gameOffset;
  final int annotationOffset;
  final int white;
  final int black;
  final int tournament;
  final int annotator;
  final int source;
  final CbDate date;
  final int resultCode;
  final String result;
  final int evaluation;
  final int round;
  final int subRound;
  final int whiteElo;
  final int blackElo;
  final CbEco eco;
  final int medal;
  final List<int> flagBytes;
  final int variationCount;
  final int moveCount;
  final Uint8List raw;
}

CbGameHeader cbReadHeader(Uint8List cbh, int index) {
  final offset = cbDatabaseHeaderSize + index * cbRecordSize;
  if (offset + cbRecordSize > cbh.length) {
    throw RangeError('game $index out of range');
  }
  final date = cbDecodeDate(_be24(cbh, offset + 24));
  final eco = cbDecodeEco(_be16(cbh, offset + 35));
  final resultCode = cbh[offset + 27];
  final evaluationByte = cbh[offset + 28];
  return CbGameHeader(
    index: index,
    flags: cbh[offset],
    gameOffset: _be32(cbh, offset + 1),
    annotationOffset: _be32(cbh, offset + 5),
    white: _be24(cbh, offset + 9),
    black: _be24(cbh, offset + 12),
    tournament: _be24(cbh, offset + 15),
    annotator: _be24(cbh, offset + 18),
    source: _be24(cbh, offset + 21),
    date: date,
    resultCode: resultCode,
    result: cbResultToPgn(resultCode),
    evaluation: evaluationByte >= 128 ? evaluationByte - 256 : evaluationByte,
    round: cbh[offset + 29],
    subRound: cbh[offset + 30],
    whiteElo: _be16(cbh, offset + 31),
    blackElo: _be16(cbh, offset + 33),
    eco: eco,
    medal: _be16(cbh, offset + 37),
    flagBytes: cbh.sublist(offset + 39, offset + 44),
    variationCount: cbh[offset + 44],
    moveCount: cbh[offset + 45],
    raw: Uint8List.sublistView(cbh, offset, offset + cbRecordSize),
  );
}

/// Piece alphabet of the 4-bit board codes.
const Map<int, String> cbStartPieces = <int, String>{
  1: 'K',
  2: 'Q',
  3: 'N',
  4: 'B',
  5: 'R',
  6: 'P',
  9: 'k',
  10: 'q',
  11: 'n',
  12: 'b',
  13: 'r',
  14: 'p',
};

class CbCastling960 {
  const CbCastling960({
    required this.whiteKing,
    required this.blackKing,
    required this.whiteKingSideRook,
    required this.whiteQueenSideRook,
    required this.blackKingSideRook,
    required this.blackQueenSideRook,
    required this.rights,
  });

  final int whiteKing;
  final int blackKing;
  final int whiteKingSideRook;
  final int whiteQueenSideRook;
  final int blackKingSideRook;
  final int blackQueenSideRook;
  final int rights;
}

class CbStartPosition {
  const CbStartPosition({
    required this.fen,
    required this.length,
    required this.lengths,
    required this.kind,
    required this.castling960,
  });

  final String fen;
  final int length;
  final List<int> lengths;
  final int kind;
  final CbCastling960? castling960;
}

List<int> _decodeStartBoard(Uint8List buffer, int offset, int kind) {
  final squares = List<int>.filled(64, 0);
  if (kind == 2) {
    for (var i = 0; i < 64; i++) {
      final byte = buffer[offset + 4 + (i >> 1)];
      squares[i] = (i & 1) == 1 ? (byte & 0x0F) : (byte >> 4);
    }
    return squares;
  }

  var pointer = offset + 4;
  var free = 8;
  for (var i = 0; i < 64; i++) {
    free -= 1;
    var code = 0;
    if (((buffer[pointer] >> free) & 1) != 0) {
      var high = buffer[pointer];
      var take = 4;
      var carry = 0;
      if (free < 4) {
        final current = buffer[pointer];
        pointer += 1;
        high = buffer[pointer];
        take = 4 - free;
        free = 8;
        carry = (current << take) & 0xFF;
      }
      free -= take;
      code = (carry | (high >> free)) & 0x0F;
    }
    squares[i] = code;
    if (free == 0) {
      free = 8;
      pointer += 1;
    }
  }
  return squares;
}

/// Read an explicit start position from the beginning of a `.cbg` record.
CbStartPosition? cbStartPositionFromRecord(
  Uint8List buffer,
  int offset,
  int size,
) {
  if (size < 28) {
    return null;
  }
  final kind = buffer[offset];
  if (kind > 2) {
    return null;
  }
  final boardBytes = kind == 2 ? 32 : 24;
  final lengths = kind == 2 ? const <int>[36, 44] : const <int>[28, 36];
  if (size < lengths[0]) {
    return null;
  }
  final squares = _decodeStartBoard(buffer, offset, kind);
  final rows = <String>[];
  for (var rank = 7; rank >= 0; rank--) {
    final row = StringBuffer();
    var empty = 0;
    for (var file = 0; file < 8; file++) {
      final char = cbStartPieces[squares[file * 8 + rank]];
      if (char != null) {
        if (empty > 0) {
          row.write(empty);
          empty = 0;
        }
        row.write(char);
      } else {
        empty++;
      }
    }
    if (empty > 0) {
      row.write(empty);
    }
    rows.add(row.toString());
  }

  final sideToMove = ((buffer[offset + 1] >> 4) & 1) != 0 ? 'b' : 'w';
  final epFile = buffer[offset + 1] & 0x0F;
  final enPassant = epFile == 0
      ? '-'
      : '${String.fromCharCode(96 + epFile)}${sideToMove == 'b' ? 3 : 6}';
  final rights = buffer[offset + 2] & 0x0F;
  final castling = <String>[
    if ((rights & 0x02) != 0) 'K',
    if ((rights & 0x01) != 0) 'Q',
    if ((rights & 0x08) != 0) 'k',
    if ((rights & 0x04) != 0) 'q',
  ].join();
  final moveNumber =
      (((buffer[offset + 2] & 0xF0) << 4) | buffer[offset + 3]) == 0
          ? 1
          : (((buffer[offset + 2] & 0xF0) << 4) | buffer[offset + 3]);
  final fen = '${rows.join('/')} $sideToMove '
      '${castling.isEmpty ? '-' : castling} $enPassant 0 $moveNumber';

  final tail = offset + 4 + boardBytes;
  final castling960 = size >= 4 + boardBytes + 8
      ? CbCastling960(
          whiteKing: buffer[tail] & 0x3F,
          blackKing: buffer[tail + 1] & 0x3F,
          whiteKingSideRook: buffer[tail + 2] & 0x3F,
          whiteQueenSideRook: buffer[tail + 3] & 0x3F,
          blackKingSideRook: buffer[tail + 4] & 0x3F,
          blackQueenSideRook: buffer[tail + 5] & 0x3F,
          rights: (buffer[tail + 6] << 8) | buffer[tail + 7],
        )
      : null;

  return CbStartPosition(
    fen: fen,
    length: lengths[0],
    lengths: lengths,
    kind: kind,
    castling960: castling960,
  );
}

class CbMoveNode {
  CbMoveNode({
    required this.move,
    required this.before,
    required this.ply,
    required this.streamOffset,
    required this.hasVariations,
    this.recovered = false,
    this.bruteToken = false,
    this.tokenBytes,
  });

  final CbMove move;
  final CbPosition before;
  final int ply;
  final int streamOffset;
  final bool hasVariations;
  final bool recovered;
  final bool bruteToken;
  final List<int>? tokenBytes;
  List<CbMoveNode>? variations;

  bool get nullMove => move.nullMove;
  int get from => move.from;
  int get to => move.to;
  int get promo => move.promo;
  int? get rookFrom => move.rookFrom;
  int? get rookTo => move.rookTo;
  String get uci => move.uci;
}

class CbFail {
  const CbFail({
    required this.ply,
    required this.index,
    required this.kind,
    required this.position,
    required this.streamOffset,
    required this.raw,
  });

  final int ply;
  final int index;
  final String kind;
  final CbPosition position;
  final int streamOffset;
  final int? raw;
}

class CbRecordFlags {
  const CbRecordFlags({required this.notEncoded, required this.hasPosition});

  final bool notEncoded;
  final bool hasPosition;
}

class CbDecodedRecord {
  const CbDecodedRecord({
    required this.ok,
    required this.size,
    required this.flags,
    required this.startFen,
    required this.startLength,
    required this.startCastling,
    this.reason,
    this.moves,
    this.plies = 0,
    this.mainPlies = 0,
    this.consumed = 0,
    this.nodes = 0,
    this.recovered = false,
    this.fail,
  });

  final bool ok;
  final String? reason;
  final int size;
  final CbRecordFlags flags;
  final String startFen;
  final int startLength;
  final CbCastling960? startCastling;
  final List<CbMoveNode>? moves;
  final int plies;
  final int mainPlies;
  final int consumed;
  final int nodes;
  final bool recovered;
  final CbFail? fail;
}

class _Candidate {
  const _Candidate({
    required this.from,
    required this.to,
    this.promo = 0,
    this.length = 1,
    this.rookFrom,
    this.rookTo,
    this.recovered = false,
    this.brute = false,
  }) : nullMove = false;

  const _Candidate.nullMove()
      : from = -1,
        to = -1,
        promo = 0,
        length = 1,
        nullMove = true,
        rookFrom = null,
        rookTo = null,
        recovered = false,
        brute = false;

  final int from;
  final int to;
  final int promo;
  final int length;
  final bool nullMove;
  final int? rookFrom;
  final int? rookTo;
  final bool recovered;
  final bool brute;
}

class _Context {
  _Context(this.buffer, this.end, this.maxNodes, this.recover);

  final Uint8List buffer;
  final int end;
  final int maxNodes;
  final bool recover;
  int nodes = 0;
  bool recovered = false;
  CbFail? fail;
}

const int _frameRoot = 0;
const int _frameContinue = 1;
const int _frameVariation = 2;

class _Frame {
  _Frame({
    required this.kind,
    required this.parent,
    required this.position,
    required this.ply,
    required this.streamOffset,
    required this.list,
    required this.push,
    required this.startLength,
  });

  final int kind;
  final _Frame? parent;
  CbPosition position;
  int ply;
  int streamOffset;
  final List<CbMoveNode> list;
  bool push;
  final int startLength;
  String mode = 'tokens';
  int raw = 0;
  int index = 0;
  List<_Candidate> alternatives = const <_Candidate>[];
  int alternativeIndex = 0;
  int variationIndex = -1;
  int markedIndex = -1;
  CbMoveNode? move;
}

int _fileMajorToSquare(int value) => ((value & 7) << 3) | (value >> 3);

final int _dummyCode = cbCodeTable[CbToken.dummy];

List<_Candidate> _pieceCandidates(
  _Context? context,
  CbPosition position,
  CbDescriptor descriptor,
) {
  final side = position.turn;
  final out = <_Candidate>[];

  if (descriptor.isPawn) {
    final slotSquares = <int>[];
    final primary = position.slotSquare(side, cbPawn, descriptor.file);
    if (primary >= 0) {
      slotSquares.add(primary);
    }
    if (context?.recover ?? false) {
      for (final square in position.slots(side, cbPawn)) {
        if (square >= 0 && square != primary) {
          slotSquares.add(square);
        }
      }
    }
    for (final square in slotSquares) {
      final direction = side;
      final captureDelta = (descriptor.kind == 'capPlus' ? 1 : -1) * side;
      final target = switch (descriptor.kind) {
        'push1' => square + 8 * direction,
        'push2' => square + 16 * direction,
        _ => square + 8 * direction + captureDelta,
      };
      if (target < 0 || target > 63) {
        continue;
      }
      if (descriptor.kind == 'push1') {
        if (position.board[target] != 0) {
          continue;
        }
      } else if (descriptor.kind == 'push2') {
        if (position.board[square + 8 * direction] != 0 ||
            position.board[target] != 0) {
          continue;
        }
        if (cbRankOf(square) != (side == cbWhite ? 1 : 6)) {
          continue;
        }
      } else {
        final occupant = position.board[target];
        if ((cbFileOf(target) - cbFileOf(square)).abs() != 1) {
          continue;
        }
        if (occupant == 0) {
          if (target != position.ep) {
            continue;
          }
        } else if (cbPieceSide(occupant) == side) {
          continue;
        }
      }
      final lastRank = side == cbWhite ? 7 : 0;
      if (cbRankOf(target) == lastRank) {
        for (final promotion in const <int>[
          cbQueen,
          cbRook,
          cbBishop,
          cbKnight,
        ]) {
          out.add(_Candidate(
            from: square,
            to: target,
            promo: promotion,
          ));
        }
      } else {
        out.add(_Candidate(from: square, to: target));
      }
    }
    return out;
  }

  final slotSquares = <int>[];
  final primary = position.slotSquare(side, descriptor.type, descriptor.slot);
  if (primary >= 0) {
    slotSquares.add(primary);
  }
  if (context?.recover ?? false) {
    for (final square in position.slots(side, descriptor.type)) {
      if (square >= 0 && square != primary) {
        slotSquares.add(square);
      }
    }
  }

  final exact = descriptor.type == cbKnight || descriptor.type == cbKing;
  final drs = exact ? <int>[descriptor.dr] : cbDeltaCandidates(descriptor.dr);
  final dfs = exact ? <int>[descriptor.df] : cbDeltaCandidates(descriptor.df);

  for (final source in slotSquares) {
    final piece = position.board[source];
    if (piece == 0 ||
        cbPieceSide(piece) != side ||
        cbPieceType(piece) != descriptor.type) {
      continue;
    }
    final seen = <int>{};
    for (final dr in drs) {
      for (final df in dfs) {
        final file = cbFileOf(source) + df;
        final rank = cbRankOf(source) + dr;
        if (file < 0 || file > 7 || rank < 0 || rank > 7) {
          continue;
        }
        final target = rank * 8 + file;
        if (!seen.add(target)) {
          continue;
        }
        final occupant = position.board[target];
        if (occupant != 0 && cbPieceSide(occupant) == side) {
          continue;
        }
        if (!position.canReach(descriptor.type, source, target)) {
          continue;
        }
        out.add(_Candidate(
          from: source,
          to: target,
          recovered: source != primary,
        ));
      }
    }
  }
  return out;
}

List<_Candidate> _multiCandidates(
  CbPosition position,
  int firstByte,
  int secondByte,
  int ply,
) {
  final out = <_Candidate>[];
  final seen = <String>{};

  void add(int packed, String tag) {
    final from = _fileMajorToSquare(packed & 0x3F);
    final to = _fileMajorToSquare((packed >> 6) & 0x3F);
    final promotionIndex = (packed >> 12) & 3;
    final promotions = <int>[];
    if (promotionIndex != 0) {
      promotions.add(cbPromotionOrder[promotionIndex]);
    }
    for (final promotion in const <int>[
      cbQueen,
      cbRook,
      cbBishop,
      cbKnight,
    ]) {
      if (!promotions.contains(promotion)) {
        promotions.add(promotion);
      }
    }
    promotions.add(0);
    for (final promotion in cbPromotionOrder) {
      if (!promotions.contains(promotion)) {
        promotions.add(promotion);
      }
    }
    for (final promotion in promotions) {
      final key = '$from:$to:$promotion:$tag';
      if (!seen.add(key)) {
        continue;
      }
      out.add(_Candidate(
        from: from,
        to: to,
        promo: promotion,
        length: 3,
        brute: false,
      ));
    }
  }

  final i1 = cbIndexOfCode[(firstByte - ply) & 0xFF];
  final i2 = cbIndexOfCode[(secondByte - ply) & 0xFF];
  add((i1 << 8) | i2, 'ply');
  add((firstByte << 8) | secondByte, 'raw');
  return out;
}

class _ParsedRecord {
  const _ParsedRecord({
    required this.moves,
    required this.position,
    required this.ply,
  });

  final List<CbMoveNode> moves;
  final int position;
  final int ply;
}

void _noteFail(
  _Context context,
  int ply,
  int index,
  String kind,
  CbPosition position,
  int streamOffset,
) {
  final raw = streamOffset >= 0 && streamOffset < context.buffer.length
      ? context.buffer[streamOffset]
      : null;
  final fail = CbFail(
    ply: ply,
    index: index,
    kind: kind,
    position: position,
    streamOffset: streamOffset,
    raw: raw,
  );
  final previous = context.fail;
  if (previous == null || ply > previous.ply) {
    context.fail = fail;
  }
}

List<_Candidate> _tokenAlternatives(_Context context, _Frame frame) {
  final position = frame.position;
  final index = frame.index;

  if (index == CbToken.nullMove) {
    return const <_Candidate>[_Candidate.nullMove()];
  }

  if (index == CbToken.castleKingSide || index == CbToken.castleQueenSide) {
    final side = position.turn;
    final kingSide = index == CbToken.castleKingSide;
    final backRank = side == cbWhite ? 0 : 7;
    final kingList = position.slots(side, cbKing);
    if (kingList.isEmpty) {
      return const <_Candidate>[];
    }
    final kingSquare = kingList[0];
    if (cbRankOf(kingSquare) != backRank) {
      return const <_Candidate>[];
    }
    final rooks = position
        .slots(side, cbRook)
        .where((square) =>
            square >= 0 &&
            cbRankOf(square) == backRank &&
            (kingSide
                ? cbFileOf(square) > cbFileOf(kingSquare)
                : cbFileOf(square) < cbFileOf(kingSquare)))
        .toList()
      ..sort((a, b) {
        final distance = (a - kingSquare).abs() - (b - kingSquare).abs();
        return distance != 0 ? distance : a - b;
      });
    if (rooks.isEmpty) {
      return const <_Candidate>[];
    }
    final rookFrom = rooks.first;
    final kingTo = backRank * 8 + (kingSide ? 6 : 2);
    final rookTo = backRank * 8 + (kingSide ? 5 : 3);

    bool betweenClear(int a, int b) {
      final low = a < b ? a : b;
      final high = a > b ? a : b;
      for (var square = low + 1; square < high; square++) {
        if (square != rookFrom && position.board[square] != 0) {
          return false;
        }
      }
      return true;
    }

    if (!betweenClear(kingSquare, rookFrom) ||
        !betweenClear(kingSquare, kingTo)) {
      return const <_Candidate>[];
    }
    if (rookTo != kingSquare &&
        rookTo != rookFrom &&
        position.board[rookTo] != 0) {
      return const <_Candidate>[];
    }
    return <_Candidate>[
      _Candidate(
        from: kingSquare,
        to: kingTo,
        rookFrom: rookFrom,
        rookTo: rookTo,
      ),
    ];
  }

  final candidates = index == CbToken.multi
      ? _multiCandidates(
          position,
          context.buffer[frame.streamOffset + 1],
          context.buffer[frame.streamOffset + 2],
          frame.ply,
        )
      : _pieceCandidates(context, position, cbDescriptors[index]!);

  final out = <_Candidate>[];
  final lastRank = position.turn == cbWhite ? 7 : 0;
  for (final candidate in candidates) {
    final moving = position.board[candidate.from];
    if (moving == 0 || cbPieceSide(moving) != position.turn) {
      continue;
    }
    final isPawn = cbPieceType(moving) == cbPawn;
    if (candidate.promo != 0) {
      if (!isPawn || cbRankOf(candidate.to) != lastRank) {
        continue;
      }
    } else if (isPawn && cbRankOf(candidate.to) == lastRank) {
      continue;
    }
    out.add(candidate);
  }
  return out;
}

_ParsedRecord? _parseRecord(
  _Context context,
  CbPosition start,
  int ply0,
  int streamOffset0,
) {
  final frames = <_Frame>[
    _Frame(
      kind: _frameRoot,
      parent: null,
      position: start,
      ply: ply0,
      streamOffset: streamOffset0,
      list: <CbMoveNode>[],
      push: false,
      startLength: 0,
    ),
  ];

  void fail() {
    while (frames.isNotEmpty) {
      final frame = frames.removeLast();
      frame.list.length = frame.startLength;
      if (frames.isEmpty) {
        return;
      }
      final parent = frames.last;
      if (parent.mode == 'choice' &&
          parent.alternativeIndex < parent.alternatives.length) {
        return;
      }
    }
  }

  for (;;) {
    if (frames.isEmpty) {
      return null;
    }
    final frame = frames.last;

    if (frame.mode == 'finished') {
      frames.removeLast();
      if (frame.kind == _frameRoot) {
        return _ParsedRecord(
          moves: frame.list,
          position: frame.streamOffset,
          ply: frame.ply,
        );
      }
      final parent = frame.parent!;
      if (frame.kind == _frameVariation) {
        parent.move!.variations = frame.list;
        parent.position = frame.position;
        parent.ply = frame.ply;
        parent.streamOffset = frame.streamOffset;
        parent.variationIndex = parent.markedIndex - 1;
        parent.mode = 'vars';
      } else {
        parent.position = frame.position;
        parent.ply = frame.ply;
        parent.streamOffset = frame.streamOffset;
        parent.mode = 'finished';
      }
      continue;
    }

    if (frame.mode == 'vars') {
      var index = frame.variationIndex;
      while (index >= 0 && !frame.list[index].hasVariations) {
        index--;
      }
      if (index < 0) {
        frame.mode = 'finished';
        continue;
      }
      frame.markedIndex = index;
      final move = frame.list[index];
      frame.move = move;
      frames.add(_Frame(
        kind: _frameVariation,
        parent: frame,
        position: move.before,
        ply: frame.ply,
        streamOffset: frame.streamOffset,
        list: <CbMoveNode>[],
        push: false,
        startLength: 0,
      ));
      continue;
    }

    if (frame.mode == 'choice') {
      if (frame.alternativeIndex >= frame.alternatives.length) {
        _noteFail(
          context,
          frame.ply,
          frame.index,
          'noMove',
          frame.position,
          frame.streamOffset,
        );
        fail();
        continue;
      }
      final alternative = frame.alternatives[frame.alternativeIndex++];
      frame.list.length = frame.startLength;

      final next = frame.position.copy();
      var applied = true;
      if (alternative.nullMove) {
        next.turn = -frame.position.turn;
        next.ep = -1;
      } else {
        try {
          next.apply(CbMove(
            from: alternative.from,
            to: alternative.to,
            promo: alternative.promo,
            rookFrom: alternative.rookFrom,
            rookTo: alternative.rookTo,
          ));
        } catch (_) {
          applied = false;
        }
        if (applied && next.inCheck(frame.position.turn)) {
          applied = false;
        }
      }
      if (!applied) {
        continue;
      }

      if (alternative.recovered) {
        context.recovered = true;
      }
      final move = CbMoveNode(
        move: CbMove(
          from: alternative.from,
          to: alternative.to,
          promo: alternative.promo,
          rookFrom: alternative.rookFrom,
          rookTo: alternative.rookTo,
          nullMove: alternative.nullMove,
        ),
        before: frame.position,
        ply: frame.ply,
        streamOffset: frame.streamOffset,
        hasVariations: frame.push,
        recovered: alternative.recovered,
        bruteToken: alternative.brute,
        tokenBytes: alternative.brute
            ? <int>[
                context.buffer[frame.streamOffset + 1],
                context.buffer[frame.streamOffset + 2],
              ]
            : null,
      );
      frame.list.add(move);

      final length = alternative.nullMove ? 1 : alternative.length;
      frames.add(_Frame(
        kind: _frameContinue,
        parent: frame,
        position: next,
        ply: frame.ply + 1,
        streamOffset: frame.streamOffset + length,
        list: frame.list,
        push: false,
        startLength: frame.list.length,
      ));
      continue;
    }

    // mode == 'tokens': skip tokens that carry no choice.
    for (;;) {
      if (frame.streamOffset >= context.end) {
        _noteFail(
          context,
          frame.ply,
          -1,
          'truncated',
          frame.position,
          -1,
        );
        fail();
        break;
      }
      context.nodes++;
      if (context.nodes > context.maxNodes) {
        _noteFail(
          context,
          frame.ply,
          -1,
          'nodeLimit',
          frame.position,
          -1,
        );
        fail();
        break;
      }

      final raw = context.buffer[frame.streamOffset];
      final index = cbIndexOfCode[(raw - frame.ply) & 0xFF];

      if (index == CbToken.push) {
        frame.push = true;
        frame.streamOffset++;
        continue;
      }
      if (cbIsIgnored(index)) {
        frame.streamOffset++;
        continue;
      }
      if (index == CbToken.end) {
        frame.streamOffset++;
        frame.mode = 'vars';
        frame.variationIndex = frame.list.length - 1;
        break;
      }

      frame.raw = raw;
      frame.index = index;
      frame.alternativeIndex = 0;
      frame.alternatives = _tokenAlternatives(context, frame);
      if (frame.alternatives.isEmpty) {
        if (((raw - frame.ply - 1) & 0xFF) == _dummyCode) {
          frame.streamOffset++;
          continue;
        }
        _noteFail(
          context,
          frame.ply,
          index,
          'noMove',
          frame.position,
          frame.streamOffset,
        );
        fail();
        break;
      }
      frame.mode = 'choice';
      break;
    }
  }
}

CbDecodedRecord _attempt(
  Uint8List buffer,
  int offset,
  int size,
  CbRecordFlags flags,
  _StartCandidate candidate,
  bool recover,
  int maxNodes,
) {
  final context = _Context(buffer, offset + size, maxNodes, recover);
  final start = CbPosition(candidate.fen);
  final parsed = _parseRecord(
    context,
    start,
    0,
    offset + 4 + candidate.length,
  );
  if (parsed == null) {
    return CbDecodedRecord(
      ok: false,
      reason: context.fail?.kind ?? 'undecodable',
      size: size,
      flags: flags,
      startFen: candidate.fen,
      startLength: candidate.length,
      startCastling: candidate.castling960,
      nodes: context.nodes,
      fail: context.fail,
      plies: context.fail?.ply ?? 0,
    );
  }
  return CbDecodedRecord(
    ok: true,
    size: size,
    flags: flags,
    startFen: candidate.fen,
    startLength: candidate.length,
    startCastling: candidate.castling960,
    moves: parsed.moves,
    plies: parsed.ply,
    mainPlies: parsed.moves.length,
    consumed: parsed.position - offset,
    nodes: context.nodes,
    recovered: recover && context.recovered,
  );
}

class _StartCandidate {
  const _StartCandidate({
    required this.fen,
    required this.length,
    this.castling960,
  });

  final String fen;
  final int length;
  final CbCastling960? castling960;
}

/// Decode one `.cbg` record.
CbDecodedRecord cbDecodeGameRecord(
  Uint8List buffer,
  int offset, {
  String? startFen,
  bool recover = true,
  int maxNodes = 300000,
}) {
  final word = _be32(buffer, offset);
  final size = word & 0x3FFFFFFF;
  final flags = CbRecordFlags(
    notEncoded: (word & 0x80000000) != 0,
    hasPosition: (word & 0x40000000) != 0,
  );
  if (flags.notEncoded) {
    return CbDecodedRecord(
      ok: false,
      reason: 'notEncoded',
      size: size,
      flags: flags,
      startFen: startFen ?? cbStartFen,
      startLength: 0,
      startCastling: null,
    );
  }
  if (size < 6 || offset + size > buffer.length) {
    return CbDecodedRecord(
      ok: false,
      reason: 'badSize',
      size: size,
      flags: flags,
      startFen: startFen ?? cbStartFen,
      startLength: 0,
      startCastling: null,
    );
  }

  final candidates = <_StartCandidate>[];
  if (flags.hasPosition) {
    final start = cbStartPositionFromRecord(buffer, offset + 4, size);
    if (start == null) {
      return CbDecodedRecord(
        ok: false,
        reason: 'badStartPosition',
        size: size,
        flags: flags,
        startFen: startFen ?? cbStartFen,
        startLength: 0,
        startCastling: null,
      );
    }
    for (final length in start.lengths) {
      if (length <= size) {
        candidates.add(_StartCandidate(
          fen: start.fen,
          length: length,
          castling960: length > start.lengths[0] ? start.castling960 : null,
        ));
      }
    }
  } else {
    candidates.add(_StartCandidate(
      fen: startFen ?? cbStartFen,
      length: 0,
    ));
  }

  CbDecodedRecord? firstFailure;
  for (final candidate in candidates) {
    final strict = _attempt(
      buffer,
      offset,
      size,
      flags,
      candidate,
      false,
      maxNodes,
    );
    if (strict.ok) {
      return strict;
    }
    firstFailure ??= strict;
    if (recover) {
      final loose = _attempt(
        buffer,
        offset,
        size,
        flags,
        candidate,
        true,
        maxNodes,
      );
      if (loose.ok) {
        return loose;
      }
    }
  }
  return firstFailure!;
}

void cbWalkMoves(
  List<CbMoveNode> moves,
  void Function(CbMoveNode move, int depth, List<CbMoveNode> parent) visit, [
  int depth = 0,
]) {
  for (final move in moves) {
    visit(move, depth, moves);
    final variations = move.variations;
    if (variations != null) {
      cbWalkMoves(variations, visit, depth + 1);
    }
  }
}

int cbCountMoves(List<CbMoveNode> moves) {
  var count = 0;
  cbWalkMoves(moves, (_, __, ___) => count++);
  return count;
}

CbPosition cbFinalPosition(
  List<CbMoveNode> moves, [
  String startFen = cbStartFen,
]) {
  final position = CbPosition(startFen);
  for (final move in moves) {
    if (move.nullMove) {
      position.turn = -position.turn;
      position.ep = -1;
    } else {
      position.apply(move.move);
    }
  }
  return position;
}

List<String> cbMovesToUci(List<CbMoveNode> moves) =>
    <String>[for (final move in moves) move.uci];

class CbUciLine {
  const CbUciLine({required this.startPly, required this.moves});

  final int startPly;
  final List<String> moves;
}

List<CbUciLine> cbToUciLines(List<CbMoveNode> moves) {
  final lines = <CbUciLine>[
    CbUciLine(startPly: 0, moves: cbMovesToUci(moves)),
  ];

  void visit(List<CbMoveNode> list, int startPly) {
    for (var index = 0; index < list.length; index++) {
      final move = list[index];
      final variations = move.variations;
      if (variations == null) {
        continue;
      }
      lines.add(CbUciLine(
        startPly: startPly + index,
        moves: cbMovesToUci(variations),
      ));
      visit(variations, startPly + index + 1);
    }
  }

  visit(moves, 0);
  return lines;
}
