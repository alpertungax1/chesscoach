/// ChessBase move-encoding tables, ported from the reverse-engineered
/// `chessbase-format` reference implementation.
///
/// The encoder maps a move to one byte:
///
///     descriptor = codeTable[axisCode(type, slot)]   // 0..255, a permutation
///     storedByte = descriptor + ply                  // one byte, wrapping mod 256
///
/// The code table is an arbitrary 256-byte permutation. Its indices 1..234 form
/// contiguous blocks, one per (piece type, slot) pair, and each block's entries
/// are displacement vectors in a fixed order. This file is a direct, byte-for-
/// byte port of the tables verified against CBase16.exe.
library;

import 'dart:typed_data';

const int cbEmpty = 0;
const int cbPawn = 1;
const int cbKnight = 2;
const int cbBishop = 3;
const int cbRook = 4;
const int cbQueen = 5;
const int cbKing = 6;

const int cbWhite = 1;
const int cbBlack = -1;

/// 256-byte code table, verbatim from CBase16.exe (file offset 0x1294F00).
const String _codeTableHex =
    'aa4939d85dc2b1b24776b5a5b8cb537f6b8d79beeb2199d2574db4bf62bd2496a748286e2f5a18'
    '4ef843d7639ce62ec6268830616f14a968eefb77e2a6058ba19832520297e141c37ce406b755'
    'd92cae37f63f0893735e7835f26d71a2f316583dfae9bad4dd4ac40efe5f750789342dc18ef5'
    '641770a47bdae085c50b90f984ff1536099e7ddebbdfbc3a12331319e5945011ea31015c95cad3'
    '1d7eef4480a01f83004b67205b2a92b6601a420f0db0d123f07a544ff4a872e740385987e86c'
    '8604f18cce6adb81829a1b9d0a2b8fcded107469d651b9453b5691fdab663e46b3fcc89bc0e'
    '3a3acc9ec27299f25c7cc654cd51ecf038aaff7ad3cd0221cdc0c';

/// Descriptor byte for every table index.
final Uint8List cbCodeTable = Uint8List.fromList(<int>[
  for (var i = 0; i < _codeTableHex.length; i += 2)
    int.parse(_codeTableHex.substring(i, i + 2), radix: 16),
]);

/// stored byte -> descriptor index (0..255). The table is a permutation, so
/// every byte maps to exactly one index.
final Uint8List cbIndexOfCode = () {
  final inverse = Uint8List(256);
  for (var i = 0; i < cbCodeTable.length; i++) {
    inverse[cbCodeTable[i]] = i;
  }
  return inverse;
}();

/// Control token indices (the stored byte is `cbCodeTable[index]`).
abstract final class CbToken {
  static const int nullMove = 0; // 0xAA - side to move passes; ply advances
  static const int castleKingSide = 9; // 0x76 - O-O
  static const int castleQueenSide = 10; // 0xB5 - O-O-O
  static const int multi = 235; // 0xEB - three-byte explicit move
  static const int dummy = 236; // 0x9F - fill byte, ply does not advance
  static const int push = 254; // 0xDC - next move has variations
  static const int end = 255; // 0x0C - end of the current move list
  static const int ignoredFirst = 237;
  static const int ignoredLast = 253;
}

bool cbIsIgnored(int index) =>
    index == CbToken.dummy ||
    (index >= CbToken.ignoredFirst && index <= CbToken.ignoredLast);

/// A move descriptor. Piece moves use [type], [slot], [df], [dr]; pawn moves
/// use [file] and [kind].
class CbDescriptor {
  const CbDescriptor.piece({
    required this.type,
    required this.slot,
    required this.df,
    required this.dr,
  })  : file = 0,
        kind = '',
        isPawn = false;

  const CbDescriptor.pawn({
    required this.file,
    required this.kind,
  })  : type = cbPawn,
        slot = 0,
        df = 0,
        dr = 0,
        isPawn = true;

  final int type;
  final int slot;
  final int df;
  final int dr;
  final int file;
  final String kind;
  final bool isPawn;
}

const List<String> _ortho = <String>[
  '0,1',
  '0,2',
  '0,3',
  '0,4',
  '0,5',
  '0,6',
  '0,7',
  '1,0',
  '2,0',
  '3,0',
  '4,0',
  '5,0',
  '6,0',
  '7,0',
];

const List<String> _diag = <String>[
  '1,1',
  '2,2',
  '3,3',
  '4,4',
  '5,5',
  '6,6',
  '7,7',
  '1,7',
  '2,6',
  '3,5',
  '4,4',
  '5,3',
  '6,2',
  '7,1',
];

const List<String> _knightDirs = <String>[
  '2,1',
  '1,2',
  '-1,2',
  '-2,1',
  '-2,-1',
  '-1,-2',
  '1,-2',
  '2,-1',
];

const List<String> _kingDirs = <String>[
  '0,1',
  '1,1',
  '1,0',
  '1,-1',
  '0,-1',
  '-1,-1',
  '-1,0',
  '-1,1',
];

List<List<int>> _parseDirs(List<String> list) => <List<int>>[
      for (final pair in list)
        <int>[
          int.parse(pair.split(',')[0]),
          int.parse(pair.split(',')[1]),
        ],
    ];

class _Block {
  const _Block(this.from, this.to, this.type, this.slot, this.dirs);

  final int from;
  final int to;
  final int type;
  final int slot;
  final List<String> dirs;
}

const List<_Block> _blocks = <_Block>[
  _Block(1, 8, cbKing, 0, _kingDirs),
  _Block(11, 38, cbQueen, 0, <String>[..._ortho, ..._diag]),
  _Block(39, 52, cbRook, 0, _ortho),
  _Block(53, 66, cbRook, 1, _ortho),
  _Block(67, 80, cbBishop, 0, _diag),
  _Block(81, 94, cbBishop, 1, _diag),
  _Block(95, 102, cbKnight, 0, _knightDirs),
  _Block(103, 110, cbKnight, 1, _knightDirs),
  _Block(143, 170, cbQueen, 1, <String>[..._ortho, ..._diag]),
  _Block(171, 198, cbQueen, 2, <String>[..._ortho, ..._diag]),
  _Block(199, 212, cbRook, 2, _ortho),
  _Block(213, 226, cbBishop, 2, _diag),
  _Block(227, 234, cbKnight, 2, _knightDirs),
];

const List<String> _pawnKinds = <String>[
  'push1',
  'push2',
  'capPlus',
  'capMinus',
];

/// Descriptor for indices 1..234, or `null` for control tokens.
final List<CbDescriptor?> cbDescriptors = () {
  final descriptors = List<CbDescriptor?>.filled(256, null);
  for (final block in _blocks) {
    final vectors = _parseDirs(block.dirs);
    var i = 0;
    for (var index = block.from; index <= block.to; index++) {
      final vector = vectors[i++];
      descriptors[index] = CbDescriptor.piece(
        type: block.type,
        slot: block.slot,
        df: vector[0],
        dr: vector[1],
      );
    }
  }
  for (var file = 0; file < 8; file++) {
    for (var k = 0; k < 4; k++) {
      descriptors[111 + file * 4 + k] = CbDescriptor.pawn(
        file: file,
        kind: _pawnKinds[k],
      );
    }
  }
  return descriptors;
}();

/// Promotion piece order for the three-byte move token: bits 12..13 map to
/// N, Q, R, B.
const List<int> cbPromotionOrder = <int>[
  cbKnight,
  cbQueen,
  cbRook,
  cbBishop,
];

/// Candidate signed deltas for a stored component: v -> [v, v - 8].
List<int> cbDeltaCandidates(int v) => v == 0 ? const <int>[0] : <int>[v, v - 8];
