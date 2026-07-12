import 'package:chesscoach/application/controllers/auth_controller.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/controllers/analysis_controller.dart';
import 'package:chesscoach/application/controllers/cloud_backup_controller.dart';
import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/application/controllers/device_sync_controller.dart';
import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/data/opening/opening_book.dart';
import 'package:chesscoach/data/repositories/analysis_repository.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/chesscom_service.dart';
import 'package:chesscoach/domain/services/cbh_import_service.dart';
import 'package:chesscoach/domain/services/cloud_eval_service.dart';
import 'package:chesscoach/domain/services/coach_chat_service.dart';
import 'package:chesscoach/domain/services/coach_service.dart';
import 'package:chesscoach/domain/services/device_sync_service.dart';
import 'package:chesscoach/domain/services/lichess_service.dart';
import 'package:chesscoach/domain/services/lichess_broadcast_service.dart';
import 'package:chesscoach/domain/services/lichess_puzzle_service.dart';
import 'package:chesscoach/domain/services/learning_memory_service.dart';
import 'package:chesscoach/domain/services/google_oauth_service.dart';
import 'package:chesscoach/domain/services/google_drive_cloud_sync_service.dart';
import 'package:chesscoach/domain/services/gm_puzzle_service.dart';
import 'package:chesscoach/domain/services/hybrid_ai_analysis_service.dart';
import 'package:chesscoach/domain/services/opening_service.dart';
import 'package:chesscoach/domain/services/opening_intelligence_service.dart';
import 'package:chesscoach/domain/services/opening_explorer_service.dart';
import 'package:chesscoach/domain/services/pgn_service.dart';
import 'package:chesscoach/domain/services/profile_coach_service.dart';
import 'package:chesscoach/domain/services/progress_service.dart';
import 'package:chesscoach/domain/services/puzzle_focus_service.dart';
import 'package:chesscoach/domain/services/puzzle_session_service.dart';
import 'package:chesscoach/domain/services/training_plan_service.dart';
import 'package:chesscoach/domain/services/training_data_index_service.dart';
import 'package:chesscoach/domain/services/training_knowledge_service.dart';
import 'package:chesscoach/domain/services/tablebase_service.dart';
import 'package:chesscoach/domain/services/weekly_report_service.dart';
import 'package:chesscoach/engine/chess_engine.dart';
import 'package:chesscoach/engine/engine_factory.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) => AppDatabase());

final themeModeProvider = StateProvider<ThemeMode>((ref) {
  return ThemeMode.dark;
});

final themeSettingsBootstrapProvider = FutureProvider<void>((ref) async {
  final database = ref.watch(appDatabaseProvider);
  final savedMode = await database.themeModePreference();
  if (savedMode == null) {
    return;
  }
  final resolvedMode = ThemeMode.values.cast<ThemeMode?>().firstWhere(
        (mode) => mode?.name == savedMode,
        orElse: () => null,
      );
  if (resolvedMode != null) {
    ref.read(themeModeProvider.notifier).state = resolvedMode;
  }
});

final mobileEngineSettingsBootstrapProvider = FutureProvider<void>((ref) async {
  final database = ref.watch(appDatabaseProvider);
  final saved = await database.mobileEnginePreference();
  EngineFactory.configureMobileEngine(
    useEmbedded: saved.useEmbedded,
    customPath: saved.customPath,
  );
});

/// One-shot desktop sync host bootstrap (avoids rebuild loops in [ChessCoachApp.build]).
final desktopSyncHostBootstrapProvider = FutureProvider<void>((ref) async {
  await ref.read(deviceSyncControllerProvider.notifier).ensureDesktopHost();
});

final StateNotifierProvider<AuthController, AsyncValue<AppProfile?>> authProvider =
    StateNotifierProvider<AuthController, AsyncValue<AppProfile?>>(
  (ref) {
    return AuthController(
      database: ref.watch(appDatabaseProvider),
      googleOAuthService: ref.watch(googleOAuthServiceProvider),
      onAuthChanged: () async {
        ref.invalidate(recentGamesProvider);
        ref.invalidate(recentLichessGamesProvider);
        ref.invalidate(recentChessComGamesProvider);
        ref.invalidate(progressSnapshotsProvider);
        ref.invalidate(progressSnapshotProvider);
        ref.invalidate(lichessProgressSnapshotProvider);
        ref.invalidate(openingProfileSnapshotProvider);
        ref.invalidate(weeklyTrainingPlanProvider);
        ref.invalidate(puzzleFocusSnapshotProvider);
        ref.invalidate(puzzleWorkspaceSnapshotProvider);
        ref.invalidate(gmPuzzleWorkspaceSnapshotProvider);
        ref.invalidate(weeklyReportSnapshotProvider);
        ref.invalidate(profileCoachSnapshotProvider);
        ref.invalidate(analysisProvider);
      },
    );
  },
);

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

final cbhImportProvider = Provider<CbhImportService>((ref) {
  return const CbhImportService();
});

final coachServiceProvider = Provider<CoachService>((ref) {
  return const RuleBasedCoachService();
});

final coachChatServiceProvider = Provider<CoachChatService>((ref) {
  return const CoachChatService();
});

final chessComServiceProvider = Provider<ChessComService>((ref) {
  return const ChessComService();
});

final lichessServiceProvider = Provider<LichessService>((ref) {
  return const LichessService();
});

final lichessBroadcastServiceProvider =
    Provider<LichessBroadcastService>((ref) {
  return LichessBroadcastService(ref.watch(pgnImportProvider));
});

final lichessPuzzleServiceProvider = Provider<LichessPuzzleService>((ref) {
  return LichessPuzzleService(ref.watch(pgnImportProvider));
});

final cloudEvalServiceProvider = Provider<CloudEvalService>((ref) {
  return CloudEvalService(ref.watch(appDatabaseProvider));
});

final tablebaseServiceProvider = Provider<TablebaseService>((ref) {
  return TablebaseService(ref.watch(appDatabaseProvider));
});

final googleOAuthServiceProvider = Provider<GoogleOAuthService>((ref) {
  return GoogleOAuthService();
});

final googleDriveCloudSyncServiceProvider =
    Provider<GoogleDriveCloudSyncService>((ref) {
  return GoogleDriveCloudSyncService();
});

final deviceSyncServiceProvider = Provider<DeviceSyncService>((ref) {
  final service = DeviceSyncService();
  ref.onDispose(service.stopDesktopHost);
  return service;
});

final deviceSyncControllerProvider =
    StateNotifierProvider<DeviceSyncController, DeviceSyncState>((ref) {
  return DeviceSyncController(
    database: ref.watch(appDatabaseProvider),
    service: ref.watch(deviceSyncServiceProvider),
    onDataChanged: () async {
      ref.invalidate(recentGamesProvider);
      ref.invalidate(recentLichessGamesProvider);
      ref.invalidate(recentChessComGamesProvider);
      ref.invalidate(progressSnapshotsProvider);
      ref.invalidate(progressSnapshotProvider);
      ref.invalidate(openingProfileSnapshotProvider);
      ref.invalidate(weeklyTrainingPlanProvider);
      ref.invalidate(puzzleFocusSnapshotProvider);
      ref.invalidate(puzzleWorkspaceSnapshotProvider);
      ref.invalidate(gmPuzzleWorkspaceSnapshotProvider);
      ref.invalidate(weeklyReportSnapshotProvider);
      ref.invalidate(profileCoachSnapshotProvider);
      ref.invalidate(trainingDataIndexSnapshotProvider);
      ref.invalidate(analysisProvider);
      await ref.read(authProvider.notifier).refreshCurrentProfile();
      ref.read(cloudBackupControllerProvider.notifier).backupNowSilently();
    },
  );
});

final StateNotifierProvider<CloudBackupController, CloudBackupState>
    cloudBackupControllerProvider =
    StateNotifierProvider<CloudBackupController, CloudBackupState>((ref) {
  return CloudBackupController(
    database: ref.watch(appDatabaseProvider),
    oauthService: ref.watch(googleOAuthServiceProvider),
    cloudSyncService: ref.watch(googleDriveCloudSyncServiceProvider),
    onDataChanged: () async {
      ref.invalidate(recentGamesProvider);
      ref.invalidate(recentLichessGamesProvider);
      ref.invalidate(recentChessComGamesProvider);
      ref.invalidate(progressSnapshotsProvider);
      ref.invalidate(progressSnapshotProvider);
      ref.invalidate(openingProfileSnapshotProvider);
      ref.invalidate(weeklyTrainingPlanProvider);
      ref.invalidate(puzzleFocusSnapshotProvider);
      ref.invalidate(puzzleWorkspaceSnapshotProvider);
      ref.invalidate(gmPuzzleWorkspaceSnapshotProvider);
      ref.invalidate(weeklyReportSnapshotProvider);
      ref.invalidate(profileCoachSnapshotProvider);
      ref.invalidate(trainingDataIndexSnapshotProvider);
      ref.invalidate(analysisProvider);
      await ref.read(authProvider.notifier).refreshCurrentProfile();
    },
  );
});

final progressServiceProvider = Provider<ProgressService>((ref) {
  return const ProgressService();
});

final openingIntelligenceServiceProvider =
    Provider<OpeningIntelligenceService>((ref) {
  return const OpeningIntelligenceService();
});

final trainingPlanServiceProvider = Provider<TrainingPlanService>((ref) {
  return const TrainingPlanService();
});

final trainingDataIndexServiceProvider = Provider<TrainingDataIndexService>((
  ref,
) {
  return const TrainingDataIndexService();
});

final trainingKnowledgeServiceProvider = Provider<TrainingKnowledgeService>((
  ref,
) {
  return const TrainingKnowledgeService();
});

final puzzleFocusServiceProvider = Provider<PuzzleFocusService>((ref) {
  return const PuzzleFocusService();
});

final puzzleSessionServiceProvider = Provider<PuzzleSessionService>((ref) {
  return const PuzzleSessionService();
});

final gmPuzzleServiceProvider = Provider<GmPuzzleService>((ref) {
  return const GmPuzzleService();
});

final profileCoachServiceProvider = Provider<ProfileCoachService>((ref) {
  return const ProfileCoachService();
});

final weeklyReportServiceProvider = Provider<WeeklyReportService>((ref) {
  return const WeeklyReportService();
});

final selectedProgressPeriodProvider = StateProvider<ProgressPeriod>((ref) {
  return ProgressPeriod.allTime;
});

final openingProvider = Provider<OpeningService>((ref) {
  return OpeningService(ref.watch(openingBookProvider));
});

final openingExplorerServiceProvider = Provider<OpeningExplorerService>((ref) {
  return const OpeningExplorerService();
});

final learningMemoryServiceProvider = Provider<LearningMemoryService>((ref) {
  return const LearningMemoryService();
});

final hybridAiAnalysisServiceProvider =
    Provider<HybridAiAnalysisService>((ref) {
  return HybridAiAnalysisService(
    repository: ref.watch(analysisRepositoryProvider),
    cloudEvalService: ref.watch(cloudEvalServiceProvider),
    tablebaseService: ref.watch(tablebaseServiceProvider),
    openingExplorerService: ref.watch(openingExplorerServiceProvider),
  );
});

final StateNotifierProvider<AnalysisController, AnalysisState> analysisProvider =
    StateNotifierProvider<AnalysisController, AnalysisState>((ref) {
  final repository = ref.watch(analysisRepositoryProvider);
  repository.init();
  return AnalysisController(
    repository: repository,
    engine: ref.watch(chessEngineProvider),
    pgnImportService: ref.watch(pgnImportProvider),
    cbhImportService: ref.watch(cbhImportProvider),
    chessComService: ref.watch(chessComServiceProvider),
    lichessService: ref.watch(lichessServiceProvider),
    cloudEvalService: ref.watch(cloudEvalServiceProvider),
    tablebaseService: ref.watch(tablebaseServiceProvider),
    openingExplorerService: ref.watch(openingExplorerServiceProvider),
    hybridAiAnalysisService: ref.watch(hybridAiAnalysisServiceProvider),
    learningMemoryService: ref.watch(learningMemoryServiceProvider),
    openingService: ref.watch(openingProvider),
    coachService: ref.watch(coachServiceProvider),
    onLibraryChanged: () async {
      ref.invalidate(recentGamesProvider);
      ref.invalidate(recentLichessGamesProvider);
      ref.invalidate(recentChessComGamesProvider);
      ref.invalidate(progressSnapshotsProvider);
      ref.invalidate(progressSnapshotProvider);
      ref.invalidate(lichessProgressSnapshotProvider);
      ref.invalidate(profileCoachSnapshotProvider);
      ref.invalidate(puzzleWorkspaceSnapshotProvider);
      ref.invalidate(gmPuzzleWorkspaceSnapshotProvider);
      ref.read(cloudBackupControllerProvider.notifier).backupNowSilently();
    },
  );
});

final recentGamesProvider = FutureProvider<List<StoredGame>>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  await repository.init();
  return repository.recentGames();
});

final recentLichessGamesProvider =
    FutureProvider<List<StoredGame>>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  await repository.init();
  return repository.recentLichessGames();
});

final recentChessComGamesProvider =
    FutureProvider<List<StoredGame>>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  await repository.init();
  return repository.recentChessComGames();
});

final lichessProgressSnapshotProvider =
    FutureProvider<LichessProgressSnapshot?>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  final service = ref.watch(lichessServiceProvider);
  await repository.init();
  final prefs = await repository.loadCloudImportPreferences();
  final username = prefs.lichessUsername?.trim();
  if (username == null || username.isEmpty) {
    return null;
  }
  return service.fetchProgressSnapshot(username: username);
});

final progressSnapshotsProvider =
    FutureProvider<Map<ProgressPeriod, ProgressSnapshot?>>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  final service = ref.watch(progressServiceProvider);
  final profile = ref.watch(authProvider).valueOrNull;
  await repository.init();
  final cloudPrefs = await repository.loadCloudImportPreferences();
  final playerUsername = _resolvePlayerUsername(profile, cloudPrefs);
  final bundles = await repository.recentAnalysisBundles(limit: null);
  return service.buildSnapshots(bundles, playerUsername: playerUsername);
});

final progressSnapshotProvider = FutureProvider<ProgressSnapshot?>((ref) async {
  final snapshots = await ref.watch(progressSnapshotsProvider.future);
  final period = ref.watch(selectedProgressPeriodProvider);
  return snapshots[period];
});

final openingProfileSnapshotProvider =
    FutureProvider<OpeningProfileSnapshot?>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  final service = ref.watch(openingIntelligenceServiceProvider);
  final period = ref.watch(selectedProgressPeriodProvider);
  final profile = ref.watch(authProvider).valueOrNull;
  await repository.init();
  final cloudPrefs = await repository.loadCloudImportPreferences();
  final playerUsername = _resolvePlayerUsername(profile, cloudPrefs);
  final bundles = await repository.recentAnalysisBundles(limit: null);
  return service.buildSnapshot(
    bundles,
    period: period,
    playerUsername: playerUsername,
  );
});

final weeklyTrainingPlanProvider =
    FutureProvider<WeeklyTrainingPlan?>((ref) async {
  final progress = await ref.watch(progressSnapshotProvider.future);
  final opening = await ref.watch(openingProfileSnapshotProvider.future);
  final service = ref.watch(trainingPlanServiceProvider);
  return service.buildPlan(progress: progress, opening: opening);
});

final puzzleFocusSnapshotProvider =
    FutureProvider<PuzzleFocusSnapshot?>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  final service = ref.watch(puzzleFocusServiceProvider);
  final period = ref.watch(selectedProgressPeriodProvider);
  await repository.init();
  final bundles = await repository.recentAnalysisBundles(limit: null);
  return service.buildSnapshot(bundles, period: period);
});

final puzzleWorkspaceSnapshotProvider =
    FutureProvider<PuzzleWorkspaceSnapshot?>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  final service = ref.watch(puzzleSessionServiceProvider);
  final period = ref.watch(selectedProgressPeriodProvider);
  await repository.init();
  final bundles = await repository.recentAnalysisBundles(limit: null);
  return service.buildSnapshot(bundles, period: period);
});

final gmPuzzleWorkspaceSnapshotProvider =
    FutureProvider<PuzzleWorkspaceSnapshot?>((ref) async {
  final service = ref.watch(gmPuzzleServiceProvider);
  final lichessService = ref.watch(lichessServiceProvider);
  final pgnImportService = ref.watch(pgnImportProvider);
  return service.buildSnapshot(
    lichessService: lichessService,
    pgnImportService: pgnImportService,
  );
});

final weeklyReportSnapshotProvider =
    FutureProvider<WeeklyReportSnapshot?>((ref) async {
  final progress = await ref.watch(progressSnapshotProvider.future);
  final opening = await ref.watch(openingProfileSnapshotProvider.future);
  final trainingPlan = await ref.watch(weeklyTrainingPlanProvider.future);
  final puzzleFocus = await ref.watch(puzzleFocusSnapshotProvider.future);
  final service = ref.watch(weeklyReportServiceProvider);
  return service.buildSnapshot(
    progress: progress,
    opening: opening,
    trainingPlan: trainingPlan,
    puzzleFocus: puzzleFocus,
  );
});

final profileCoachSnapshotProvider =
    FutureProvider<ProfileCoachSnapshot?>((ref) async {
  final repository = ref.watch(analysisRepositoryProvider);
  final service = ref.watch(profileCoachServiceProvider);
  await repository.init();
  final bundles = await repository.recentAnalysisBundles(limit: null);
  final progress = await ref.watch(progressSnapshotProvider.future);
  final opening = await ref.watch(openingProfileSnapshotProvider.future);
  final trainingPlan = await ref.watch(weeklyTrainingPlanProvider.future);
  final puzzleFocus = await ref.watch(puzzleFocusSnapshotProvider.future);
  return service.buildSnapshot(
    bundles: bundles,
    progress: progress,
    opening: opening,
    trainingPlan: trainingPlan,
    puzzleFocus: puzzleFocus,
  );
});

final learnedPositionMemoryProvider =
    FutureProvider.family<LearnedPositionMemory?, String>((ref, fen) async {
  final repository = ref.watch(analysisRepositoryProvider);
  await repository.init();
  return repository.loadLearnedPositionMemory(fen);
});

final FutureProvider<TrainingDataIndexSnapshot> trainingDataIndexSnapshotProvider =
    FutureProvider<TrainingDataIndexSnapshot>((ref) async {
  final service = ref.watch(trainingDataIndexServiceProvider);
  final knowledgeService = ref.watch(trainingKnowledgeServiceProvider);
  final repository = ref.watch(analysisRepositoryProvider);
  final profile = ref.watch(authProvider).valueOrNull;
  final snapshot = await service.buildSnapshot(profileKey: profile?.username);
  await repository.init();
  await repository.saveTrainingKnowledgeEntries(
    knowledgeService.buildEntries(snapshot),
  );
  return snapshot;
});

class TrainingKnowledgeQuery {
  const TrainingKnowledgeQuery({
    required this.phase,
    this.preferredThemes = const <String>[],
    this.limit = 3,
  });

  final GamePhase phase;
  final List<String> preferredThemes;
  final int limit;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is TrainingKnowledgeQuery &&
        other.phase == phase &&
        other.limit == limit &&
        _listEquals(other.preferredThemes, preferredThemes);
  }

  @override
  int get hashCode => Object.hash(
        phase,
        limit,
        Object.hashAll(preferredThemes),
      );

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var index = 0; index < a.length; index += 1) {
      if (a[index] != b[index]) {
        return false;
      }
    }
    return true;
  }
}

final trainingKnowledgeRecommendationsProvider =
    FutureProvider.family<List<TrainingKnowledgeEntry>, TrainingKnowledgeQuery>(
  (ref, query) async {
    final repository = ref.watch(analysisRepositoryProvider);
    await repository.init();
    return repository.loadTrainingKnowledgeEntries(
      phase: query.phase,
      preferredThemes: query.preferredThemes,
      limit: query.limit,
    );
  },
);

/// Prefer cloud import usernames, then profile display/username for side filtering.
String? _resolvePlayerUsername(
  AppProfile? profile,
  CloudImportPreferences prefs,
) {
  final lichess = prefs.lichessUsername?.trim();
  if (lichess != null && lichess.isNotEmpty) {
    return lichess;
  }
  final chessCom = prefs.chessComUsername?.trim();
  if (chessCom != null && chessCom.isNotEmpty) {
    return chessCom;
  }
  final email = profile?.googleEmail?.trim() ?? profile?.email?.trim();
  if (email != null && email.isNotEmpty) {
    return email.split('@').first;
  }
  final display = profile?.displayName.trim();
  if (display != null && display.isNotEmpty) {
    return display;
  }
  final username = profile?.username.trim();
  if (username == null || username.isEmpty) {
    return null;
  }
  if (username.startsWith('google:')) {
    return username.substring('google:'.length).split('@').first;
  }
  return username;
}
