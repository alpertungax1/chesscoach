/// Playback speeds exposed by the board replay controls.
const List<double> replaySpeedOptions = <double>[0.5, 1, 1.5, 2, 3];

/// Base delay between two plies at 1x. The board should feel deliberate but
/// still let an analyst skim through a game without using the slider.
const int replayBaseIntervalMs = 850;

Duration replayIntervalForSpeed(double speed) {
  final safeSpeed = speed.isFinite && speed > 0 ? speed : 1.0;
  final milliseconds = (replayBaseIntervalMs / safeSpeed).round();
  return Duration(milliseconds: milliseconds.clamp(120, 3000));
}

double nextReplaySpeed(double current) {
  final index = replaySpeedOptions.indexOf(current);
  final nextIndex = index < 0 ? 0 : (index + 1) % replaySpeedOptions.length;
  return replaySpeedOptions[nextIndex];
}

String replaySpeedLabel(double speed) {
  final whole = speed == speed.roundToDouble();
  return '${whole ? speed.toStringAsFixed(0) : speed.toStringAsFixed(1)}x';
}
