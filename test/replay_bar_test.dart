import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/ui/replay_bar.dart';

void main() {
  const first = ParsedMove(
    ply: 1,
    san: 'e4',
    uci: 'e2e4',
    fenBefore: kStartFen,
    fenAfter: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
    whiteMove: true,
  );
  const second = ParsedMove(
    ply: 2,
    san: 'e5',
    uci: 'e7e5',
    fenBefore: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
    fenAfter: 'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
    whiteMove: false,
  );
  const game = StoredGame(
    id: 1,
    title: 'Replay',
    pgn: '1. e4 e5',
    moves: <ParsedMove>[first, second],
    headers: <String, String>{},
  );

  Future<void> pumpBar(
    WidgetTester tester, {
    required AnalysisState state,
    required List<String> events,
  }) async {
    await tester.pumpWidget(
      FluentApp(
        home: ScaffoldPage(
          content: Center(
            child: SizedBox(
              width: 520,
              child: ReplayBar(
                state: state,
                onJumpToPly: (ply) => events.add('jump:$ply'),
                onStepBackward: () => events.add('back'),
                onStepForward: () => events.add('forward'),
                onToggleReplay: () => events.add('toggle'),
                onCycleSpeed: () => events.add('speed'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the cursor, speed and the selected move', (tester) async {
    final events = <String>[];
    await pumpBar(
      tester,
      state: const AnalysisState(game: game, currentPly: 1),
      events: events,
    );

    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('1x'), findsOneWidget);
    expect(find.text('1. e4'), findsOneWidget);

    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey<String>('replay-slider')),
    );
    expect(slider.value, 1);
    expect(slider.max, 2);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('routes navigation, playback and speed to the caller',
      (tester) async {
    final events = <String>[];
    await pumpBar(
      tester,
      state: const AnalysisState(game: game, currentPly: 1),
      events: events,
    );

    await tester.tap(find.byKey(const ValueKey<String>('replay-play')));
    await tester.tap(find.byKey(const ValueKey<String>('replay-forward')));
    await tester.tap(find.byKey(const ValueKey<String>('replay-back')));
    await tester.tap(find.byKey(const ValueKey<String>('replay-start')));
    await tester.tap(find.byKey(const ValueKey<String>('replay-end')));
    await tester.tap(find.byKey(const ValueKey<String>('replay-speed')));
    await tester.pump();

    expect(events, <String>[
      'toggle',
      'forward',
      'back',
      'jump:0',
      'jump:2',
      'speed',
    ]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('without a game playback is disabled but speed still works',
      (tester) async {
    final events = <String>[];
    await pumpBar(tester, state: const AnalysisState(), events: events);

    expect(find.text('0/0'), findsOneWidget);
    expect(find.text('Baslangic pozisyonu'), findsOneWidget);

    final play = tester.widget<IconButton>(
      find.byKey(const ValueKey<String>('replay-play')),
    );
    expect(play.onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey<String>('replay-speed')));
    expect(events, contains('speed'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('the variation end is announced next to the move label',
      (tester) async {
    final events = <String>[];
    await pumpBar(
      tester,
      state: const AnalysisState(
        game: game,
        currentPly: 1,
        manualLine: <ParsedMove>[second],
        currentManualPly: 1,
      ),
      events: events,
    );

    expect(find.text('1. e5  •  varyant sonu'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 300));
  });
}
