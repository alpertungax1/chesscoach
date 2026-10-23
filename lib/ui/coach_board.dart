import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'package:chesscoach/ui/board_piece_assets.dart';

const Color coachLightSquare = Color(0xFFE6D1AE);
const Color coachDarkSquare = Color(0xFFB98B63);
const Color coachFrame = Color(0xFF8E6442);
const Color coachLastMove = Color(0xFF3FC9BC);
const Color coachTarget = Color(0xFFFFD166);

/// Logical square name. [fenRank] is 0 on the 8th rank, matching FEN order.
String coachSquareName(int file, int fenRank) {
  return '${String.fromCharCode(97 + file)}${8 - fenRank}';
}

bool coachSquareIsLight(int file, int fenRank) => (file + fenRank).isEven;

bool coachShowsFileLabel({required int fenRank, required bool flipped}) {
  return flipped ? fenRank == 0 : fenRank == 7;
}

bool coachShowsRankLabel({required int file, required bool flipped}) {
  return flipped ? file == 7 : file == 0;
}

Position? coachPosition(String fen) {
  try {
    return Chess.fromSetup(Setup.parseFen(fen));
  } catch (_) {
    return null;
  }
}

({String from, String to})? coachLastMoveSquares(String? uci) {
  if (uci == null || uci.length < 4) {
    return null;
  }
  final from = uci.substring(0, 2);
  final to = uci.substring(2, 4);
  if (Square.parse(from) == null || Square.parse(to) == null) {
    return null;
  }
  return (from: from, to: to);
}

Set<String> coachLegalTargetNames(Position position, String fromSquare) {
  final from = Square.parse(fromSquare);
  if (from == null) {
    return const <String>{};
  }
  return <String>{
    for (final square in position.legalMovesOf(from).squares) square.name,
  };
}

bool coachPieceCanMove(Position position, String square) {
  final from = Square.parse(square);
  if (from == null) {
    return false;
  }
  final piece = position.board.pieceAt(from);
  if (piece == null || piece.color != position.turn) {
    return false;
  }
  return position.legalMovesOf(from).isNotEmpty;
}

List<Role> coachPromotionRoles(
  Position position,
  String fromSquare,
  String toSquare,
) {
  final from = Square.parse(fromSquare);
  final to = Square.parse(toSquare);
  if (from == null || to == null) {
    return const <Role>[];
  }
  const roles = <Role>[Role.queen, Role.rook, Role.bishop, Role.knight];
  return <Role>[
    for (final role in roles)
      if (position.isLegal(
        NormalMove(from: from, to: to, promotion: role),
      ))
        role,
  ];
}

String? coachCheckedSquare(Position position) {
  if (!position.isCheck) {
    return null;
  }
  return position.board.kingOf(position.turn)?.name;
}

class CoachPiece {
  const CoachPiece({required this.kind, required this.asset});

  final PieceKind kind;
  final AssetImage asset;

  bool get isPawn => kind.role == Role.pawn;
}

Map<String, CoachPiece> coachPiecesBySquare(String fen) {
  final placement = fen.split(' ').first.split('/');
  final pieces = <String, CoachPiece>{};
  for (var fenRank = 0; fenRank < placement.length && fenRank < 8; fenRank++) {
    var file = 0;
    for (final symbol in placement[fenRank].split('')) {
      final skip = int.tryParse(symbol);
      if (skip != null) {
        file += skip;
        continue;
      }
      final kind = switch (symbol) {
        'p' => PieceKind.blackPawn,
        'n' => PieceKind.blackKnight,
        'b' => PieceKind.blackBishop,
        'r' => PieceKind.blackRook,
        'q' => PieceKind.blackQueen,
        'k' => PieceKind.blackKing,
        'P' => PieceKind.whitePawn,
        'N' => PieceKind.whiteKnight,
        'B' => PieceKind.whiteBishop,
        'R' => PieceKind.whiteRook,
        'Q' => PieceKind.whiteQueen,
        'K' => PieceKind.whiteKing,
        _ => null,
      };
      if (kind != null && file < 8) {
        final asset = centeredCburnettPieceAssets[kind];
        if (asset != null) {
          pieces[coachSquareName(file, fenRank)] = CoachPiece(
            kind: kind,
            asset: asset,
          );
        }
      }
      file += 1;
    }
  }
  return pieces;
}

class CoachArrow {
  const CoachArrow({
    required this.from,
    required this.to,
    this.color = coachLastMove,
  });

  final String from;
  final String to;
  final Color color;
}

/// Pixel centre of [square] inside a board that is [boardPadding] away from
/// the widget edge. [flipped] mirrors both axes for the black perspective.
Offset? coachSquareCenter(
  String square, {
  required double boardPadding,
  required double squareSize,
  required bool flipped,
}) {
  if (Square.parse(square) == null || square.length < 2) {
    return null;
  }
  final file = square.codeUnitAt(0) - 97;
  final fenRank = 8 - int.parse(square[1]);
  final column = flipped ? 7 - file : file;
  final row = flipped ? 7 - fenRank : fenRank;
  return Offset(
    boardPadding + ((column + 0.5) * squareSize),
    boardPadding + ((row + 0.5) * squareSize),
  );
}

class CoachSquareLabels extends StatelessWidget {
  const CoachSquareLabels({
    super.key,
    required this.file,
    required this.fenRank,
    required this.flipped,
    required this.squareSize,
  });

  final int file;
  final int fenRank;
  final bool flipped;
  final double squareSize;

  @override
  Widget build(BuildContext context) {
    final showFile = coachShowsFileLabel(fenRank: fenRank, flipped: flipped);
    final showRank = coachShowsRankLabel(file: file, flipped: flipped);
    if (!showFile && !showRank) {
      return const SizedBox.shrink();
    }
    final light = coachSquareIsLight(file, fenRank);
    final fontSize = (squareSize * 0.2).clamp(8.0, 13.0);
    final style = TextStyle(
      color: light ? const Color(0xFF6A4528) : const Color(0xFFF6EBDD),
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      height: 1,
    );
    return IgnorePointer(
      child: Stack(
        children: <Widget>[
          if (showRank)
            Positioned(
              left: 2,
              top: 2,
              child: Text('${8 - fenRank}', style: style),
            ),
          if (showFile)
            Positioned(
              right: 2,
              bottom: 2,
              child: Text(
                String.fromCharCode(97 + file),
                style: style,
              ),
            ),
        ],
      ),
    );
  }
}

class CoachBoard extends StatefulWidget {
  const CoachBoard({
    super.key,
    required this.size,
    required this.fen,
    this.flipped = false,
    this.lastMoveUci,
    this.showCoordinates = true,
    this.showLastMoveArrow = true,
    this.arrows = const <CoachArrow>[],
    this.onMove,
    this.onToggleOrientation,
    this.onStep,
  });

  final double size;
  final String fen;
  final bool flipped;
  final String? lastMoveUci;
  final bool showCoordinates;
  final bool showLastMoveArrow;
  final List<CoachArrow> arrows;
  final void Function(Move)? onMove;
  final VoidCallback? onToggleOrientation;
  final ValueChanged<int>? onStep;

  @override
  State<CoachBoard> createState() => _CoachBoardState();
}

class _PendingPromotion {
  const _PendingPromotion({
    required this.from,
    required this.to,
    required this.roles,
    required this.color,
  });

  final String from;
  final String to;
  final List<Role> roles;
  final Side color;
}

class _CoachBoardState extends State<CoachBoard> {
  final ValueNotifier<String?> _selected = ValueNotifier<String?>(null);
  Set<String> _targets = const <String>{};
  _PendingPromotion? _promotion;

  @override
  void didUpdateWidget(CoachBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fen != widget.fen) {
      _targets = const <String>{};
      _selected.value = null;
      _promotion = null;
    }
  }

  @override
  void dispose() {
    _selected.dispose();
    super.dispose();
  }

  void _setSelection(Position? position, String? square) {
    _targets = square == null || position == null
        ? const <String>{}
        : coachLegalTargetNames(position, square);
    _selected.value = square;
  }

  void _onTap(Position position, String square) {
    if (widget.onMove == null || _promotion != null) {
      return;
    }
    final selected = _selected.value;
    if (selected != null && _targets.contains(square)) {
      _play(position, selected, square);
      return;
    }
    if (selected == square) {
      _setSelection(position, null);
      return;
    }
    if (coachPieceCanMove(position, square)) {
      _setSelection(position, square);
      return;
    }
    _setSelection(position, null);
  }

  void _play(Position position, String from, String to) {
    final roles = coachPromotionRoles(position, from, to);
    if (roles.isNotEmpty) {
      final fromSquare = Square.parse(from);
      final piece =
          fromSquare == null ? null : position.board.pieceAt(fromSquare);
      setState(() {
        _promotion = _PendingPromotion(
          from: from,
          to: to,
          roles: roles,
          color: piece?.color ?? position.turn,
        );
      });
      _setSelection(position, from);
      return;
    }
    final fromSquare = Square.parse(from);
    final toSquare = Square.parse(to);
    if (fromSquare == null || toSquare == null) {
      return;
    }
    final move = NormalMove(from: fromSquare, to: toSquare);
    if (!position.isLegal(move)) {
      return;
    }
    _commit(move);
  }

  void _commit(Move move) {
    _setSelection(null, null);
    if (_promotion != null) {
      setState(() => _promotion = null);
    }
    widget.onMove?.call(move);
  }

  void _onPointerSignal(PointerSignalEvent event) {
    final onStep = widget.onStep;
    if (onStep == null || event is! PointerScrollEvent) {
      return;
    }
    final delta = event.scrollDelta.dy;
    if (delta == 0) {
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      onStep(delta > 0 ? 1 : -1);
    });
  }

  void _commitPromotion(Role role) {
    final pending = _promotion;
    final position = coachPosition(widget.fen);
    if (pending == null || position == null) {
      setState(() => _promotion = null);
      return;
    }
    final from = Square.parse(pending.from);
    final to = Square.parse(pending.to);
    if (from == null || to == null) {
      setState(() => _promotion = null);
      return;
    }
    final move = NormalMove(from: from, to: to, promotion: role);
    if (!position.isLegal(move)) {
      setState(() => _promotion = null);
      return;
    }
    _commit(move);
  }

  @override
  Widget build(BuildContext context) {
    final boardPadding = math.max(12.0, widget.size * 0.045);
    final boardSize = widget.size - (boardPadding * 2);
    final squareSize = boardSize / 8;
    final position = coachPosition(widget.fen);
    final pieces = coachPiecesBySquare(widget.fen);
    final lastMove = coachLastMoveSquares(widget.lastMoveUci);
    final checked = position == null ? null : coachCheckedSquare(position);
    final arrows = <CoachArrow>[
      if (widget.showLastMoveArrow && lastMove != null)
        CoachArrow(from: lastMove.from, to: lastMove.to),
      ...widget.arrows,
    ];

    return Semantics(
      label: 'Satranc tahtasi',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Listener(
          onPointerSignal: _onPointerSignal,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: coachFrame,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 18,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Stack(
              children: <Widget>[
                for (var fenRank = 0; fenRank < 8; fenRank++)
                  for (var file = 0; file < 8; file++)
                    Positioned(
                      left: boardPadding +
                          ((widget.flipped ? 7 - file : file) * squareSize),
                      top: boardPadding +
                          ((widget.flipped ? 7 - fenRank : fenRank) *
                              squareSize),
                      width: squareSize,
                      height: squareSize,
                      child: _square(
                        file: file,
                        fenRank: fenRank,
                        squareSize: squareSize,
                        position: position,
                        piece: pieces[coachSquareName(file, fenRank)],
                        lastMove: lastMove,
                        checkedSquare: checked,
                      ),
                    ),
                if (arrows.isNotEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _CoachArrowPainter(
                          arrows: arrows,
                          boardPadding: boardPadding,
                          squareSize: squareSize,
                          flipped: widget.flipped,
                        ),
                      ),
                    ),
                  ),
                if (widget.onToggleOrientation != null)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: _OrientationButton(
                      onPressed: widget.onToggleOrientation!,
                    ),
                  ),
                if (_promotion != null)
                  Positioned.fill(
                    child: _PromotionChooser(
                      pending: _promotion!,
                      squareSize: squareSize,
                      onSelect: _commitPromotion,
                      onCancel: () => setState(() => _promotion = null),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _square({
    required int file,
    required int fenRank,
    required double squareSize,
    required Position? position,
    required CoachPiece? piece,
    required ({String from, String to})? lastMove,
    required String? checkedSquare,
  }) {
    final name = coachSquareName(file, fenRank);
    final body = _squareBody(
      name: name,
      file: file,
      fenRank: fenRank,
      squareSize: squareSize,
      position: position,
      piece: piece,
      hidePiece: false,
      lastMove: lastMove,
      checkedSquare: checkedSquare,
    );
    if (position == null ||
        piece == null ||
        widget.onMove == null ||
        _promotion != null ||
        !coachPieceCanMove(position, name)) {
      return body;
    }
    final feedbackSize = squareSize * 0.94;
    return Draggable<String>(
      data: name,
      onDragStarted: () => _setSelection(position, name),
      feedback: SizedBox(
        width: feedbackSize,
        height: feedbackSize,
        child: _pieceImage(piece, feedbackSize),
      ),
      childWhenDragging: _squareBody(
        name: name,
        file: file,
        fenRank: fenRank,
        squareSize: squareSize,
        position: position,
        piece: piece,
        hidePiece: true,
        lastMove: lastMove,
        checkedSquare: checkedSquare,
      ),
      child: body,
    );
  }

  Widget _squareBody({
    required String name,
    required int file,
    required int fenRank,
    required double squareSize,
    required Position? position,
    required CoachPiece? piece,
    required bool hidePiece,
    required ({String from, String to})? lastMove,
    required String? checkedSquare,
  }) {
    return ValueListenableBuilder<String?>(
      valueListenable: _selected,
      builder: (context, selected, _) {
        final isSelected = selected == name;
        final isTarget = _targets.contains(name);
        final isLastMove =
            lastMove != null && (lastMove.from == name || lastMove.to == name);
        final isCheck = checkedSquare == name;
        final base = coachSquareIsLight(file, fenRank)
            ? coachLightSquare
            : coachDarkSquare;
        var color = base;
        if (isLastMove) {
          color =
              Color.alphaBlend(coachLastMove.withValues(alpha: 0.42), color);
        }
        if (isSelected) {
          color =
              Color.alphaBlend(coachLastMove.withValues(alpha: 0.34), color);
        } else if (isTarget) {
          color = Color.alphaBlend(coachTarget.withValues(alpha: 0.34), color);
        }
        if (isCheck) {
          color = Color.alphaBlend(
              const Color(0xFFE85D4C).withValues(alpha: 0.46), color);
        }
        return DragTarget<String>(
          onWillAcceptWithDetails: (details) {
            final board = position;
            if (board == null ||
                widget.onMove == null ||
                _promotion != null ||
                details.data == name) {
              return false;
            }
            return coachLegalTargetNames(board, details.data).contains(name);
          },
          onAcceptWithDetails: (details) {
            final board = position;
            if (board == null || widget.onMove == null || _promotion != null) {
              return;
            }
            _play(board, details.data, name);
          },
          builder: (context, candidate, rejected) {
            final hover = candidate.isNotEmpty;
            final shownPiece = hidePiece ? null : piece;
            final capture = isTarget && shownPiece != null;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                final board = position;
                if (board == null ||
                    widget.onMove == null ||
                    _promotion != null) {
                  return;
                }
                _onTap(board, name);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                decoration: BoxDecoration(
                  color: hover
                      ? Color.alphaBlend(
                          coachLastMove.withValues(alpha: 0.28),
                          color,
                        )
                      : color,
                  border: Border.all(
                    color: isCheck
                        ? const Color(0xFFD64545)
                        : hover
                            ? coachLastMove
                            : isSelected
                                ? coachLastMove
                                : Colors.transparent,
                    width: isCheck ? math.max(2, squareSize * 0.06) : 2,
                  ),
                ),
                child: Stack(
                  children: <Widget>[
                    if (isTarget && !capture)
                      Center(
                        child: Container(
                          width: squareSize * 0.26,
                          height: squareSize * 0.26,
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF5C3B22).withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    if (capture)
                      Center(
                        child: Container(
                          width: squareSize * 0.9,
                          height: squareSize * 0.9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xCC3A2414),
                              width: squareSize * 0.08,
                            ),
                          ),
                        ),
                      ),
                    if (shownPiece != null)
                      _pieceImage(
                        shownPiece,
                        squareSize * (capture ? 0.72 : 0.94),
                      ),
                    if (widget.showCoordinates)
                      CoachSquareLabels(
                        file: file,
                        fenRank: fenRank,
                        flipped: widget.flipped,
                        squareSize: squareSize,
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _pieceImage(CoachPiece piece, double pieceSize) {
    return Center(
      child: Transform.translate(
        offset: Offset(0, piece.isPawn ? pieceSize * 0.06 : 0),
        child: Image(
          image: piece.asset,
          width: pieceSize,
          height: pieceSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

class _OrientationButton extends StatelessWidget {
  const _OrientationButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Tahtayi dondur',
      child: GestureDetector(
        onTap: onPressed,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xE61A140F),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0x66F7EEE0)),
          ),
          child: const Padding(
            padding: EdgeInsets.all(5),
            child: Icon(
              Icons.sync,
              size: 16,
              color: Color(0xFFF7EEE0),
            ),
          ),
        ),
      ),
    );
  }
}

class _PromotionChooser extends StatelessWidget {
  const _PromotionChooser({
    required this.pending,
    required this.squareSize,
    required this.onSelect,
    required this.onCancel,
  });

  final _PendingPromotion pending;
  final double squareSize;
  final ValueChanged<Role> onSelect;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final pieceSize = math.max(40.0, squareSize * 0.92);
    return GestureDetector(
      onTap: onCancel,
      child: ColoredBox(
        color: const Color(0x99000000),
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFF2A2118),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFC7A27A)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Text(
                      'Terfi',
                      style: TextStyle(
                        color: Color(0xFFF7EEE0),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (final role in pending.roles)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Semantics(
                              button: true,
                              label: _promotionLabel(role),
                              child: GestureDetector(
                                onTap: () => onSelect(role),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: coachLightSquare,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: SizedBox(
                                    width: pieceSize,
                                    height: pieceSize,
                                    child: Image(
                                      image: centeredCburnettPieceAssets[Piece(
                                              color: pending.color, role: role)
                                          .kind]!,
                                      fit: BoxFit.contain,
                                      filterQuality: FilterQuality.high,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _promotionLabel(Role role) {
  return switch (role) {
    Role.queen => 'Vezir',
    Role.rook => 'Kale',
    Role.bishop => 'Fil',
    Role.knight => 'At',
    _ => 'Terfi',
  };
}

class _CoachArrowPainter extends CustomPainter {
  const _CoachArrowPainter({
    required this.arrows,
    required this.boardPadding,
    required this.squareSize,
    required this.flipped,
  });

  final List<CoachArrow> arrows;
  final double boardPadding;
  final double squareSize;
  final bool flipped;

  @override
  void paint(Canvas canvas, Size size) {
    for (final arrow in arrows) {
      final from = coachSquareCenter(
        arrow.from,
        boardPadding: boardPadding,
        squareSize: squareSize,
        flipped: flipped,
      );
      final to = coachSquareCenter(
        arrow.to,
        boardPadding: boardPadding,
        squareSize: squareSize,
        flipped: flipped,
      );
      if (from == null || to == null || from == to) {
        continue;
      }
      final delta = to - from;
      final length = delta.distance;
      if (length <= 0) {
        continue;
      }
      final direction = delta / length;
      final start = from + direction * (squareSize * 0.16);
      final tip = to - direction * (squareSize * 0.18);
      final headLength = math.min(squareSize * 0.36, length * 0.36);
      final headWidth = math.min(squareSize * 0.32, length * 0.34);
      final shaftEnd = tip - direction * headLength;
      final perpendicular = Offset(-direction.dy, direction.dx);
      final color = arrow.color.withValues(alpha: 0.86);
      final shaftPaint = Paint()
        ..color = color
        ..strokeWidth = math.max(3, squareSize * 0.105)
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(start, shaftEnd, shaftPaint);
      final head = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(
          shaftEnd.dx + (perpendicular.dx * headWidth / 2),
          shaftEnd.dy + (perpendicular.dy * headWidth / 2),
        )
        ..lineTo(
          shaftEnd.dx - (perpendicular.dx * headWidth / 2),
          shaftEnd.dy - (perpendicular.dy * headWidth / 2),
        )
        ..close();
      canvas.drawPath(
        head,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CoachArrowPainter oldDelegate) {
    return oldDelegate.arrows != arrows ||
        oldDelegate.boardPadding != boardPadding ||
        oldDelegate.squareSize != squareSize ||
        oldDelegate.flipped != flipped;
  }
}
