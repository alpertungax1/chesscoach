import 'package:fluent_ui/fluent_ui.dart';

import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/application/state/replay_timing.dart';

/// Replay controls shared by every desktop board surface.
///
/// The shell workspace and the dedicated analysis page show the same board, so
/// they must not grow separate navigators: one cursor, one speed and one set of
/// controls everywhere. The bar owns presentation only; the caller supplies the
/// navigation callbacks, which keeps it testable without a controller.
class ReplayBar extends StatelessWidget {
  const ReplayBar({
    super.key,
    required this.state,
    required this.onJumpToPly,
    required this.onStepBackward,
    required this.onStepForward,
    required this.onToggleReplay,
    required this.onCycleSpeed,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
  });

  final AnalysisState state;
  final ValueChanged<int> onJumpToPly;
  final VoidCallback onStepBackward;
  final VoidCallback onStepForward;
  final VoidCallback onToggleReplay;
  final VoidCallback onCycleSpeed;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final currentPly = state.replayPly;
    final maxPly = state.replayMaxPly;
    final selectedMove = state.selectedMove;
    final moveLabel = selectedMove == null
        ? 'Baslangic pozisyonu'
        : '${((selectedMove.ply + 1) ~/ 2)}. ${selectedMove.san}';
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final hasGame = state.game != null && maxPly > 0;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF404040) : const Color(0xFFD6DAE1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Slider(
                  key: const ValueKey<String>('replay-slider'),
                  value: maxPly <= 0 ? 0 : currentPly.toDouble(),
                  max: maxPly <= 0 ? 1 : maxPly.toDouble(),
                  onChanged: maxPly <= 0
                      ? null
                      : (value) => onJumpToPly(value.round()),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$currentPly/$maxPly',
                style: FluentTheme.of(context).typography.caption,
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 2,
            children: <Widget>[
              ..._buildNavigatorButtons(
                currentPly: currentPly,
                maxPly: maxPly,
                hasGame: hasGame,
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: 'Oynatma hizi: ${replaySpeedLabel(state.replaySpeed)}',
                child: Button(
                  key: const ValueKey<String>('replay-speed'),
                  onPressed: onCycleSpeed,
                  style: ButtonStyle(
                    padding: WidgetStateProperty.all(
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    ),
                  ),
                  child: Text(replaySpeedLabel(state.replaySpeed)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.12),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              state.isAtVariationEnd
                  ? '$moveLabel  •  varyant sonu'
                  : moveLabel,
              key: ValueKey<String>(moveLabel),
              style: FluentTheme.of(context).typography.bodyStrong,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildNavigatorButtons({
    required int currentPly,
    required int maxPly,
    required bool hasGame,
  }) {
    return <Widget>[
      Tooltip(
        message: 'Basa don',
        child: IconButton(
          key: const ValueKey<String>('replay-start'),
          icon: const Icon(FluentIcons.previous, size: 14),
          onPressed: hasGame && currentPly > 0 ? () => onJumpToPly(0) : null,
        ),
      ),
      Tooltip(
        message: 'Onceki hamle',
        child: IconButton(
          key: const ValueKey<String>('replay-back'),
          icon: const Icon(FluentIcons.chevron_left, size: 14),
          onPressed: state.canReplayBackward ? onStepBackward : null,
        ),
      ),
      Tooltip(
        message: state.isReplayPlaying ? 'Duraklat' : 'Oynat (Bosluk)',
        child: IconButton(
          key: const ValueKey<String>('replay-play'),
          icon: Icon(
            state.isReplayPlaying ? FluentIcons.pause : FluentIcons.play,
            size: 15,
          ),
          onPressed: hasGame ? onToggleReplay : null,
        ),
      ),
      Tooltip(
        message: 'Sonraki hamle',
        child: IconButton(
          key: const ValueKey<String>('replay-forward'),
          icon: const Icon(FluentIcons.chevron_right, size: 14),
          onPressed: state.canReplayForward ? onStepForward : null,
        ),
      ),
      Tooltip(
        message: 'Sona git',
        child: IconButton(
          key: const ValueKey<String>('replay-end'),
          icon: const Icon(FluentIcons.next, size: 14),
          onPressed:
              hasGame && currentPly < maxPly ? () => onJumpToPly(maxPly) : null,
        ),
      ),
    ];
  }
}
