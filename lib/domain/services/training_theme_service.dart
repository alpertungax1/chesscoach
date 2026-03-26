import 'package:chesscoach/domain/models/analysis_models.dart';

class TrainingThemeService {
  const TrainingThemeService();

  static const Map<String, List<String>> _keywords = <String, List<String>>{
    'opening': <String>[
      'opening',
      'acilis',
      'repertoire',
      'variation',
      'line',
      'prep',
    ],
    'middlegame': <String>[
      'middlegame',
      'middle game',
      'orta oyun',
      'maneuver',
      'imbalance',
      'pawn structure',
    ],
    'endgame': <String>[
      'endgame',
      'ending',
      'oyun sonu',
      'rook ending',
      'pawn ending',
      'lucena',
      'philidor',
    ],
    'tactics': <String>[
      'tactic',
      'tactics',
      'tactical',
      'fork',
      'pin',
      'skewer',
      'sacrifice',
      'kombinasyon',
      'taktik',
    ],
    'strategy': <String>[
      'strategy',
      'strategic',
      'plan',
      'plans',
      'positional',
      'minority attack',
      'strateji',
      'plani',
    ],
    'calculation': <String>[
      'calculation',
      'calculate',
      'candidate',
      'forcing',
      'concrete',
      'hesap',
      'varyant',
      'aday hamle',
    ],
    'decision_making': <String>[
      'decision',
      'practical',
      'critical moment',
      'judgment',
      'choose',
      'karar',
      'kritik an',
      'pratik',
    ],
    'psychology': <String>[
      'psychology',
      'mindset',
      'confidence',
      'stress',
      'tilt',
      'psikoloji',
      'ozguven',
      'baski',
    ],
    'attack': <String>[
      'attack',
      'attacking',
      'kingside attack',
      'mating attack',
      'atak',
      'sah kanadi',
    ],
    'defense': <String>[
      'defense',
      'defensive',
      'defend',
      'fortress',
      'savunma',
      'direnc',
    ],
    'positional_play': <String>[
      'positional',
      'maneuvering',
      'weakness',
      'square control',
      'piece coordination',
      'konumsal',
      'zayif kare',
    ],
  };

  List<String> extractPreferredThemes({
    MoveAnnotation? selectedAnnotation,
    GameAnalysisSummary? summary,
    List<String> topNotes = const <String>[],
  }) {
    final scores = <String, int>{};

    void scoreText(String text, int weight) {
      final corpus = _normalize(text);
      if (corpus.isEmpty) {
        return;
      }
      for (final entry in _keywords.entries) {
        for (final keyword in entry.value) {
          final normalizedKeyword = _normalize(keyword);
          if (normalizedKeyword.isEmpty) {
            continue;
          }
          if (corpus.contains(normalizedKeyword)) {
            scores.update(
              entry.key,
              (value) => value + weight,
              ifAbsent: () => weight,
            );
          }
        }
      }
    }

    if (selectedAnnotation != null) {
      scoreText(selectedAnnotation.note, 4);
      scoreText(selectedAnnotation.san, 1);
      switch (selectedAnnotation.phase) {
        case GamePhase.opening:
          scores.update('opening', (value) => value + 3, ifAbsent: () => 3);
          break;
        case GamePhase.middlegame:
          scores.update('middlegame', (value) => value + 3, ifAbsent: () => 3);
          break;
        case GamePhase.endgame:
          scores.update('endgame', (value) => value + 3, ifAbsent: () => 3);
          break;
      }
    }

    if (summary != null) {
      scoreText(summary.summary, 2);
      scoreText(summary.confidenceNote, 1);
      for (final item in summary.trainingFocus) {
        scoreText(item, 3);
      }
      for (final insight in summary.insights) {
        scoreText(insight.title, 2);
        scoreText(insight.body, 2);
      }
      for (final rule in summary.nextGameRules) {
        scoreText(rule, 2);
      }
    }

    for (final note in topNotes) {
      scoreText(note, 2);
    }

    final ranked = scores.entries.where((entry) => entry.value > 0).toList()
      ..sort((a, b) {
        final scoreCompare = b.value.compareTo(a.value);
        if (scoreCompare != 0) {
          return scoreCompare;
        }
        return a.key.compareTo(b.key);
      });
    return ranked.take(5).map((entry) => entry.key).toList(growable: false);
  }

  String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
