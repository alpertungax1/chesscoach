import 'package:dartchess/dartchess.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/ui/coach_board.dart';

void main() {
  const startFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  test('square names and edge labels follow the board orientation', () {
    expect(coachSquareName(0, 0), 'a8');
    expect(coachSquareName(7, 7), 'h1');
    expect(coachSquareIsLight(0, 0), isTrue);
    expect(coachSquareIsLight(0, 7), isFalse);

    expect(coachShowsFileLabel(fenRank: 7, flipped: false), isTrue);
    expect(coachShowsFileLabel(fenRank: 0, flipped: false), isFalse);
    expect(coachShowsFileLabel(fenRank: 0, flipped: true), isTrue);
    expect(coachShowsRankLabel(file: 0, flipped: false), isTrue);
    expect(coachShowsRankLabel(file: 7, flipped: false), isFalse);
    expect(coachShowsRankLabel(file: 7, flipped: true), isTrue);
  });

  test('arrow endpoints follow board orientation', () {
    expect(
      coachSquareCenter(
        'a8',
        boardPadding: 0,
        squareSize: 10,
        flipped: false,
      ),
      const Offset(5, 5),
    );
    expect(
      coachSquareCenter(
        'h1',
        boardPadding: 0,
        squareSize: 10,
        flipped: false,
      ),
      const Offset(75, 75),
    );
    expect(
      coachSquareCenter(
        'a8',
        boardPadding: 0,
        squareSize: 10,
        flipped: true,
      ),
      const Offset(75, 75),
    );
    expect(
      coachSquareCenter(
        'h1',
        boardPadding: 0,
        squareSize: 10,
        flipped: true,
      ),
      const Offset(5, 5),
    );
    expect(
      coachSquareCenter(
        'not-a-square',
        boardPadding: 0,
        squareSize: 10,
        flipped: false,
      ),
      isNull,
    );
  });

  test('legal targets stay on the side to move', () {
    final position = coachPosition(startFen);
    expect(position, isNotNull);
    expect(
      coachLegalTargetNames(position!, 'e2'),
      containsAll(<String>['e3', 'e4']),
    );
    expect(coachLegalTargetNames(position, 'e2'), isNot(contains('e5')));
    expect(coachPieceCanMove(position, 'e2'), isTrue);
    expect(coachPieceCanMove(position, 'e7'), isFalse);
    expect(coachPromotionRoles(position, 'e2', 'e4'), isEmpty);
  });

  test('promotion lists every legal piece and check marks the king', () {
    final promotion = coachPosition('8/4P3/8/8/8/8/8/4K2k w - - 0 1');
    expect(promotion, isNotNull);
    expect(
      coachPromotionRoles(promotion!, 'e7', 'e8'),
      <Role>[Role.queen, Role.rook, Role.bishop, Role.knight],
    );

    final checked = coachPosition('4k3/8/8/8/8/8/4Q3/4K3 b - - 0 1');
    expect(checked, isNotNull);
    expect(coachCheckedSquare(checked!), 'e8');
    expect(coachLastMoveSquares('e7e8q'), (from: 'e7', to: 'e8'));
    expect(coachLastMoveSquares('0000'), isNull);
    expect(coachPosition('not-a-fen'), isNull);
    expect(coachPiecesBySquare(startFen), contains('e2'));
  });

  testWidgets('mouse wheel asks for the next or previous ply', (tester) async {
    final steps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: CoachBoard(size: 320, fen: startFen, onStep: steps.add),
        ),
      ),
    );

    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      pointer.hover(tester.getCenter(find.byType(CoachBoard))),
    );
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 120)));
    await tester.pump();
    expect(steps, <int>[1]);

    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -120)));
    await tester.pump();
    expect(steps, <int>[1, -1]);
  });

  testWidgets('coordinate labels can be hidden', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: CoachBoard(size: 320, fen: startFen, showCoordinates: false),
        ),
      ),
    );
    expect(find.byType(CoachSquareLabels), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: Center(child: CoachBoard(size: 320, fen: startFen)),
      ),
    );
    expect(find.byType(CoachSquareLabels), findsWidgets);
  });
}
