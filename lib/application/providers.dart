import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/controllers/analysis_controller.dart';
import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/data/opening/opening_book.dart';
import 'package:chesscoach/data/repositories/analysis_repository.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/coach_service.dart';
import 'package:chesscoach/domain/services/opening_service.dart';
import 'package:chesscoach/domain/services/pgn_service.dart';
import 'package:chesscoach/domain/services/progress_service.dart';
import 'package:chesscoach/engine/chess_engine.dart';
import 'package:chesscoach/engine/engine_factory.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) => AppDatabase());

final analysisRepositoryProvider = Provider<AnalysisRepository>((ref) {
  return DriftAnalysisRepository(ref.watch(appDatabaseProvider));
});

final openingBookProvider = Provider<OpeningBook>((ref) {
  return OpeningBook.builtIn;
});

final chessEngineProvider = Provider<ChessEngine>((ref) {
  final engine = EngineFactory.create();
  ref.onDispose(engine.stop);
  return engine;
});

final pgnImportProvider = Provider<PgnImportService>((ref) {
  return const PgnImportService();
});

final coachServiceProvider = Provider<CoachService>((ref) {
  return const RuleBasedCoachService();
});

final progressServiceProvider = Provider<ProgressService>((ref) {
  return const ProgressService();
});

final selectedProgressPeriodProvider = StateProvider<ProgressPeriod>((ref) {
  return ProgressPeriod.allTime;
});

final openingProvider = Provider<OpeningService>((ref) {
  return OpeningService(ref.watch(openingBookProvider));
});

final analysisProvider =
    StateNotifierProvider<AnalysisController, AnalysisState>((ref) {
      final repository = ref.watch(analysisRepositoryProvider);
      repository.init();
      return AnalysisController(
        repository: repository,
        engine: ref.watch(chessEngineProvider),
        pgnImportService: ref.watch(pgnImportProvider),
        openingService: ref.watch(openingProvider),
        coachService: ref.watch(coachServiceProvider),
        onLibraryChanged: () async {
          ref.invalidate(recentGamesProvider);
          ref.invalidate(progressSnapshotProvider);
        },
      );
    });

final recentGamesProvider = FutureProvider<List<StoredGame>>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  await repository.init();
  return repository.recentGames();
});

final progressSnapshotProvider = FutureProvider<ProgressSnapshot?>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  final service = ref.watch(progressServiceProvider);
  final period = ref.watch(selectedProgressPeriodProvider);
  await repository.init();
  final bundles = await repository.recentAnalysisBundles(
    limit: period == ProgressPeriod.allTime ? 60 : 40,
    since: _cutoffForPeriod(period),
  );
  return service.buildSnapshot(bundles, period: period);
});

DateTime? _cutoffForPeriod(ProgressPeriod period) {
  final now = DateTime.now();
  return switch (period) {
    ProgressPeriod.sevenDays => now.subtract(const Duration(days: 7)),
    ProgressPeriod.thirtyDays => now.subtract(const Duration(days: 30)),
    ProgressPeriod.allTime => null,
  };
}
