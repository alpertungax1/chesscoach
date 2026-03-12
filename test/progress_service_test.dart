import 'package:flutter_test/flutter_test.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/progress_service.dart';

void main() {
  test('analiz bundlelarindan gelisim ozeti uretir', () {
    const service = ProgressService();
    final bundles = <StoredAnalysisBundle>[
      _bundle(
        title: 'Game 4',
        createdAt: DateTime(2026, 3, 4),
        opening: const OpeningMatch(
          name: 'Italian Game',
          variation: 'Giuoco Piano',
          eco: 'C50',
          moveDepth: 6,
        ),
        annotations: const <MoveAnnotation>[
          MoveAnnotation(
            ply: 1,
            san: 'e4',
            uci: 'e2e4',
            phase: GamePhase.opening,
            severity: AnnotationSeverity.inaccuracy,
            evalBefore: 20,
            evalAfter: -50,
            centipawnLoss: 70,
            note: 'note',
          ),
          MoveAnnotation(
            ply: 2,
            san: 'e5',
            uci: 'e7e5',
            phase: GamePhase.middlegame,
            severity: AnnotationSeverity.good,
            evalBefore: -20,
            evalAfter: 0,
            centipawnLoss: 20,
            note: 'note',
          ),
        ],
      ),
      _bundle(
        title: 'Game 3',
        createdAt: DateTime(2026, 3, 3),
        opening: const OpeningMatch(
          name: 'Sicilian Defense',
          variation: '',
          eco: 'B20',
          moveDepth: 4,
        ),
        annotations: const <MoveAnnotation>[
          MoveAnnotation(
            ply: 1,
            san: 'd4',
            uci: 'd2d4',
            phase: GamePhase.opening,
            severity: AnnotationSeverity.mistake,
            evalBefore: 30,
            evalAfter: -90,
            centipawnLoss: 120,
            note: 'note',
          ),
          MoveAnnotation(
            ply: 2,
            san: 'c5',
            uci: 'c7c5',
            phase: GamePhase.endgame,
            severity: AnnotationSeverity.good,
            evalBefore: -10,
            evalAfter: 0,
            centipawnLoss: 10,
            note: 'note',
          ),
        ],
      ),
      _bundle(
        title: 'Game 2',
        createdAt: DateTime(2026, 3, 2),
        opening: const OpeningMatch(
          name: 'French Defense',
          variation: '',
          eco: 'C00',
          moveDepth: 3,
        ),
        annotations: const <MoveAnnotation>[
          MoveAnnotation(
            ply: 1,
            san: 'e4',
            uci: 'e2e4',
            phase: GamePhase.opening,
            severity: AnnotationSeverity.blunder,
            evalBefore: 50,
            evalAfter: -250,
            centipawnLoss: 300,
            note: 'note',
          ),
          MoveAnnotation(
            ply: 2,
            san: 'e6',
            uci: 'e7e6',
            phase: GamePhase.middlegame,
            severity: AnnotationSeverity.mistake,
            evalBefore: -30,
            evalAfter: 70,
            centipawnLoss: 100,
            note: 'note',
          ),
        ],
      ),
      _bundle(
        title: 'Game 1',
        createdAt: DateTime(2026, 3, 1),
        opening: const OpeningMatch(
          name: 'Italian Game',
          variation: 'Two Knights',
          eco: 'C55',
          moveDepth: 6,
        ),
        annotations: const <MoveAnnotation>[
          MoveAnnotation(
            ply: 1,
            san: 'Nf3',
            uci: 'g1f3',
            phase: GamePhase.opening,
            severity: AnnotationSeverity.blunder,
            evalBefore: 20,
            evalAfter: -260,
            centipawnLoss: 280,
            note: 'note',
          ),
          MoveAnnotation(
            ply: 2,
            san: 'Nc6',
            uci: 'b8c6',
            phase: GamePhase.endgame,
            severity: AnnotationSeverity.mistake,
            evalBefore: -10,
            evalAfter: 70,
            centipawnLoss: 80,
            note: 'note',
          ),
        ],
      ),
    ];

    final snapshot = service.buildSnapshot(
      bundles,
      period: ProgressPeriod.thirtyDays,
      now: DateTime(2026, 3, 5),
    );

    expect(snapshot, isNotNull);
    expect(snapshot!.analyzedGames, 4);
    expect(snapshot.distinctOpenings, 4);
    expect(snapshot.averageCentipawnLoss, closeTo(122.5, 0.01));
    expect(snapshot.weakestPhase, GamePhase.opening);
    expect(snapshot.strongestPhase, GamePhase.endgame);
    expect(snapshot.hasTrend, isTrue);
    expect(snapshot.isImproving, isTrue);
    expect(snapshot.period, ProgressPeriod.thirtyDays);
    expect(snapshot.trendPoints, hasLength(4));
    expect(snapshot.windowStart, DateTime(2026, 3, 1));
    expect(snapshot.windowEnd, DateTime(2026, 3, 4));
    expect(snapshot.recommendations, hasLength(3));
  });

  test('tum pencereleri tek seferde uretir ve zamani filtreler', () {
    const service = ProgressService();
    final bundles = <StoredAnalysisBundle>[
      _bundle(
        title: 'Old Game',
        createdAt: DateTime(2026, 1, 20),
        opening: const OpeningMatch(
          name: 'French Defense',
          variation: '',
          eco: 'C00',
          moveDepth: 3,
        ),
        annotations: const <MoveAnnotation>[
          MoveAnnotation(
            ply: 1,
            san: 'e4',
            uci: 'e2e4',
            phase: GamePhase.opening,
            severity: AnnotationSeverity.mistake,
            evalBefore: 30,
            evalAfter: -20,
            centipawnLoss: 50,
            note: 'note',
          ),
        ],
      ),
      _bundle(
        title: 'Fresh Game',
        createdAt: DateTime(2026, 3, 10),
        opening: const OpeningMatch(
          name: 'Italian Game',
          variation: 'Giuoco Piano',
          eco: 'C50',
          moveDepth: 6,
        ),
        annotations: const <MoveAnnotation>[
          MoveAnnotation(
            ply: 1,
            san: 'e4',
            uci: 'e2e4',
            phase: GamePhase.opening,
            severity: AnnotationSeverity.good,
            evalBefore: 20,
            evalAfter: 10,
            centipawnLoss: 10,
            note: 'note',
          ),
        ],
      ),
    ];

    final snapshots = service.buildSnapshots(
      bundles,
      now: DateTime(2026, 3, 12),
    );

    expect(snapshots[ProgressPeriod.allTime], isNotNull);
    expect(snapshots[ProgressPeriod.allTime]!.analyzedGames, 2);
    expect(snapshots[ProgressPeriod.sevenDays]!.analyzedGames, 1);
    expect(snapshots[ProgressPeriod.thirtyDays]!.analyzedGames, 1);
    expect(
      snapshots[ProgressPeriod.sevenDays]!.dateRangeLabel,
      '10.03 - 10.03.2026',
    );
  });
}

StoredAnalysisBundle _bundle({
  required String title,
  required DateTime createdAt,
  required OpeningMatch opening,
  required List<MoveAnnotation> annotations,
}) {
  return StoredAnalysisBundle(
    game: StoredGame(
      id: null,
      title: title,
      pgn: '*',
      moves: const <ParsedMove>[],
      headers: const <String, String>{},
      opening: opening,
      createdAt: createdAt,
    ),
    analyses: const <PositionAnalysis>[],
    annotations: annotations,
    summary: null,
  );
}
