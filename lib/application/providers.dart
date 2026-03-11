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
import 'package:chesscoach/engine/chess_engine.dart';
import 'package:chesscoach/engine/engine_factory.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) => AppDatabase());

final analysisRepositoryProvider = Provider<AnalysisRepository>((ref) {
  return DriftAnalysisRepository(ref.watch(appDatabaseProvider));
});

final openingBookProvider = FutureProvider<OpeningBook>((ref) async {
  return OpeningBook.loadFromAssets();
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

final openingProvider = Provider<OpeningService>((ref) {
  final openingBook = ref.watch(openingBookProvider).valueOrNull;
  if (openingBook == null) {
    throw StateError('Opening book henuz yuklenmedi.');
  }
  return OpeningService(openingBook);
});

final analysisProvider = StateNotifierProvider<AnalysisController, AnalysisState>((ref) {
  final repository = ref.watch(analysisRepositoryProvider);
  repository.init();
  return AnalysisController(
    repository: repository,
    engine: ref.watch(chessEngineProvider),
    pgnImportService: ref.watch(pgnImportProvider),
    openingService: ref.watch(openingProvider),
    coachService: ref.watch(coachServiceProvider),
  );
});

final recentGamesProvider = FutureProvider<List<StoredGame>>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  await repository.init();
  return repository.recentGames();
});
