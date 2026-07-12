import 'dart:math' as math;

import 'package:chesscoach/domain/models/analysis_models.dart';

/// Side-aware centipawn loss helpers used by annotation + tests.
class CentipawnLoss {
  const CentipawnLoss._();

  /// Cap large mate swings so a single mate-distance change is not absurd.
  static const int maxLoss = 1000;

  /// Eval is white-perspective. Loss is from the side that just moved.
  static int compute({
    required int evalBeforeWhite,
    required int evalAfterWhite,
    required bool whiteMoved,
  }) {
    final raw = whiteMoved
        ? evalBeforeWhite - evalAfterWhite
        : evalAfterWhite - evalBeforeWhite;
    final loss = math.max(0, raw);
    return math.min(loss, maxLoss);
  }

  static AnnotationSeverity severityFor(int loss) {
    if (loss >= 250) {
      return AnnotationSeverity.blunder;
    }
    if (loss >= 120) {
      return AnnotationSeverity.mistake;
    }
    if (loss >= 60) {
      return AnnotationSeverity.inaccuracy;
    }
    return AnnotationSeverity.good;
  }

  /// True when analysis should not participate in CPL chaining.
  static bool isBookOrTheorySource(String? source) {
    if (source == null || source.isEmpty) {
      return false;
    }
    final normalized = source.toLowerCase();
    return normalized.contains('opening') || normalized.contains('explorer');
  }
}
