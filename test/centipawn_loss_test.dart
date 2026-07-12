import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/util/centipawn_loss.dart';

void main() {
  group('CentipawnLoss', () {
    test('white improvement is not a loss', () {
      final loss = CentipawnLoss.compute(
        evalBeforeWhite: 50,
        evalAfterWhite: 200,
        whiteMoved: true,
      );
      expect(loss, 0);
      expect(CentipawnLoss.severityFor(loss), AnnotationSeverity.good);
    });

    test('white decline is a positive loss', () {
      final loss = CentipawnLoss.compute(
        evalBeforeWhite: 100,
        evalAfterWhite: -50,
        whiteMoved: true,
      );
      expect(loss, 150);
      expect(CentipawnLoss.severityFor(loss), AnnotationSeverity.mistake);
    });

    test('black improvement (eval drops for white) is not a loss for black', () {
      final loss = CentipawnLoss.compute(
        evalBeforeWhite: 20,
        evalAfterWhite: -80,
        whiteMoved: false,
      );
      expect(loss, 0);
    });

    test('black decline (eval rises for white) is a loss for black', () {
      final loss = CentipawnLoss.compute(
        evalBeforeWhite: -40,
        evalAfterWhite: 100,
        whiteMoved: false,
      );
      expect(loss, 140);
      expect(CentipawnLoss.severityFor(loss), AnnotationSeverity.mistake);
    });

    test('blunder threshold', () {
      expect(CentipawnLoss.severityFor(250), AnnotationSeverity.blunder);
      expect(CentipawnLoss.severityFor(249), AnnotationSeverity.mistake);
    });

    test('caps extreme mate swings', () {
      final loss = CentipawnLoss.compute(
        evalBeforeWhite: 100000,
        evalAfterWhite: -100000,
        whiteMoved: true,
      );
      expect(loss, CentipawnLoss.maxLoss);
    });

    test('book/theory sources detected', () {
      expect(CentipawnLoss.isBookOrTheorySource('opening-explorer'), isTrue);
      expect(CentipawnLoss.isBookOrTheorySource('local-engine'), isFalse);
    });
  });
}
