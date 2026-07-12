import 'package:chesscoach/domain/models/analysis_models.dart';

class PuzzleSessionService {
  const PuzzleSessionService();

  PuzzleWorkspaceSnapshot? buildSnapshot(
    List<StoredAnalysisBundle> bundles, {
    required ProgressPeriod period,
    DateTime? now,
  }) {
    final referenceTime = now ?? DateTime.now();
    final filtered =
        _filterBundlesForPeriod(bundles, period: period, now: referenceTime);
    if (filtered.isEmpty) {
      return null;
    }

    final exercises = <_RankedExercise>[];
    for (final bundle in filtered) {
      for (final annotation in bundle.annotations) {
        if (annotation.severity == AnnotationSeverity.good ||
            annotation.centipawnLoss < 60) {
          continue;
        }

        final index = annotation.ply - 1;
        if (index < 0 || index >= bundle.game.moves.length) {
          continue;
        }
        if (index >= bundle.analyses.length) {
          continue;
        }

        final analysis = bundle.analyses[index];
        final expectedMove =
            analysis.bestMove ?? analysis.primaryLine?.principalVariation.first;
        if (expectedMove == null || expectedMove.isEmpty) {
          continue;
        }
        // Skip if played move already was best (noise from old abs() CPL).
        if (expectedMove == annotation.uci) {
          continue;
        }

        exercises.add(
          _RankedExercise(
            score: annotation.centipawnLoss,
            exercise: PuzzleExercise(
              title: _titleFor(annotation),
              prompt: _promptFor(annotation),
              phase: annotation.phase,
              fen: bundle.game.moves[index].fenBefore,
              expectedMove: expectedMove,
              principalVariation:
                  analysis.primaryLine?.principalVariation.take(5).toList() ??
                      <String>[expectedMove],
              sourceMoveLabel:
                  '${((annotation.ply + 1) ~/ 2)}. hamle ${annotation.san}',
              sourceGame: bundle.game,
              note: annotation.note,
            ),
          ),
        );
      }
    }

    if (exercises.isEmpty) {
      return null;
    }

    exercises.sort((a, b) => b.score.compareTo(a.score));
    return PuzzleWorkspaceSnapshot(
      headline:
          '${period.label} icin en pahali karar anlari puzzle seansina donusturuldu.',
      exercises: exercises
          .take(6)
          .map((entry) => entry.exercise)
          .toList(growable: false),
    );
  }

  List<StoredAnalysisBundle> _filterBundlesForPeriod(
    List<StoredAnalysisBundle> bundles, {
    required ProgressPeriod period,
    required DateTime now,
  }) {
    final lookback = period.lookback;
    if (lookback == null) {
      return bundles;
    }

    final cutoff = now.subtract(lookback);
    return bundles.where((bundle) {
      final createdAt = bundle.game.createdAt;
      return createdAt != null && !createdAt.isBefore(cutoff);
    }).toList();
  }

  String _titleFor(MoveAnnotation annotation) {
    return switch (annotation.phase) {
      GamePhase.opening => 'Acilis refleksi',
      GamePhase.middlegame => annotation.severity == AnnotationSeverity.blunder
          ? 'Kritik taktik'
          : 'Orta oyun karari',
      GamePhase.endgame => 'Oyun sonu hesabi',
    };
  }

  String _promptFor(MoveAnnotation annotation) {
    if (annotation.severity == AnnotationSeverity.blunder) {
      return 'Bu konumda oyunun akisini degistirecek en guclu hamleyi bul.';
    }
    if (annotation.severity == AnnotationSeverity.mistake) {
      return 'Daha temiz ve guclu devam yolunu bul.';
    }
    return 'Bu konumda daha dogru plana giden hamleyi sec.';
  }
}

class _RankedExercise {
  const _RankedExercise({
    required this.score,
    required this.exercise,
  });

  final int score;
  final PuzzleExercise exercise;
}
