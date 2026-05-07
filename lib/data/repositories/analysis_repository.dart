import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

abstract class AnalysisRepository {
  Future<void> init();
  Future<int> saveGame(StoredGame game);
  Future<int> removeDuplicateGames();
  Future<int> repairGameTextEncoding();
  Future<void> saveAnalysisBundle({
    required int gameId,
    required List<ParsedMove> moves,
    required List<PositionAnalysis> analyses,
    required List<MoveAnnotation> annotations,
    required GameAnalysisSummary summary,
  });
  Future<List<StoredGame>> recentGames();
  Future<List<StoredGame>> recentLichessGames();
  Future<List<StoredGame>> recentChessComGames();
  Future<List<StoredAnalysisBundle>> recentAnalysisBundles({
    int? limit,
    DateTime? since,
  });
  Future<StoredAnalysisBundle?> loadGameBundle(int gameId);
  Future<int?> remoteImportCursorMs({
    required String source,
    required String username,
  });
  Future<void> saveRemoteImportCursorMs({
    required String source,
    required String username,
    required int cursorMs,
  });
  Future<CloudImportPreferences> loadCloudImportPreferences();
  Future<void> saveCloudImportPreferences({
    String? lichessUsername,
    String? chessComUsername,
    int? lichessMaxGames,
    int? chessComMaxGames,
  });
  Future<void> saveLearnedPositionMemories(
      List<LearnedPositionMemory> memories);
  Future<LearnedPositionMemory?> loadLearnedPositionMemory(String fen);
  Future<void> saveTrainingKnowledgeEntries(
      List<TrainingKnowledgeEntry> entries);
  Future<List<TrainingKnowledgeEntry>> loadTrainingKnowledgeEntries({
    required GamePhase phase,
    List<String> preferredThemes,
    int limit,
  });
}

class DriftAnalysisRepository implements AnalysisRepository {
  DriftAnalysisRepository(this._database);

  final AppDatabase _database;

  @override
  Future<void> init() => _database.init();

  @override
  Future<List<StoredGame>> recentGames() => _database.recentGames();

  @override
  Future<List<StoredGame>> recentLichessGames() =>
      _database.recentLichessGames();

  @override
  Future<List<StoredGame>> recentChessComGames() =>
      _database.recentChessComGames();

  @override
  Future<List<StoredAnalysisBundle>> recentAnalysisBundles({
    int? limit,
    DateTime? since,
  }) {
    return _database.recentAnalysisBundles(limit: limit, since: since);
  }

  @override
  Future<int> saveGame(StoredGame game) => _database.insertGame(game);

  @override
  Future<int> removeDuplicateGames() => _database.removeDuplicateGames();

  @override
  Future<int> repairGameTextEncoding() => _database.repairGameTextEncoding();

  @override
  Future<void> saveAnalysisBundle({
    required int gameId,
    required List<ParsedMove> moves,
    required List<PositionAnalysis> analyses,
    required List<MoveAnnotation> annotations,
    required GameAnalysisSummary summary,
  }) {
    return _database.saveAnalysisBundle(
      gameId: gameId,
      moves: moves,
      analyses: analyses,
      annotations: annotations,
      summary: summary,
    );
  }

  @override
  Future<StoredAnalysisBundle?> loadGameBundle(int gameId) {
    return _database.loadGameBundle(gameId);
  }

  @override
  Future<int?> remoteImportCursorMs({
    required String source,
    required String username,
  }) {
    return _database.remoteImportCursorMs(
      source: source,
      username: username,
    );
  }

  @override
  Future<void> saveRemoteImportCursorMs({
    required String source,
    required String username,
    required int cursorMs,
  }) {
    return _database.saveRemoteImportCursorMs(
      source: source,
      username: username,
      cursorMs: cursorMs,
    );
  }

  @override
  Future<CloudImportPreferences> loadCloudImportPreferences() async {
    final prefs = await _database.cloudImportPreferences();
    return CloudImportPreferences(
      lichessUsername: prefs.lichessUsername,
      chessComUsername: prefs.chessComUsername,
      lichessMaxGames: prefs.lichessMaxGames,
      chessComMaxGames: prefs.chessComMaxGames,
    );
  }

  @override
  Future<void> saveCloudImportPreferences({
    String? lichessUsername,
    String? chessComUsername,
    int? lichessMaxGames,
    int? chessComMaxGames,
  }) {
    return _database.setCloudImportPreferences(
      lichessUsername: lichessUsername,
      chessComUsername: chessComUsername,
      lichessMaxGames: lichessMaxGames,
      chessComMaxGames: chessComMaxGames,
    );
  }

  @override
  Future<void> saveLearnedPositionMemories(
      List<LearnedPositionMemory> memories) {
    return _database.saveLearnedPositionMemories(memories);
  }

  @override
  Future<LearnedPositionMemory?> loadLearnedPositionMemory(String fen) {
    return _database.loadLearnedPositionMemory(fen);
  }

  @override
  Future<void> saveTrainingKnowledgeEntries(
      List<TrainingKnowledgeEntry> entries) {
    return _database.saveTrainingKnowledgeEntries(entries);
  }

  @override
  Future<List<TrainingKnowledgeEntry>> loadTrainingKnowledgeEntries({
    required GamePhase phase,
    List<String> preferredThemes = const <String>[],
    int limit = 3,
  }) {
    return _database.loadTrainingKnowledgeEntries(
      phase: phase,
      preferredThemes: preferredThemes,
      limit: limit,
    );
  }
}

class CloudImportPreferences {
  const CloudImportPreferences({
    required this.lichessUsername,
    required this.chessComUsername,
    required this.lichessMaxGames,
    required this.chessComMaxGames,
  });

  final String? lichessUsername;
  final String? chessComUsername;
  final int lichessMaxGames;
  final int chessComMaxGames;
}
