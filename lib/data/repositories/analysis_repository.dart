import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

abstract class AnalysisRepository {
  Future<void> init();
  Future<int> saveGame(StoredGame game);
  Future<void> saveSummary({required int gameId, required GameAnalysisSummary summary});
  Future<List<StoredGame>> recentGames();
}

class DriftAnalysisRepository implements AnalysisRepository {
  DriftAnalysisRepository(this._database);

  final AppDatabase _database;

  @override
  Future<void> init() => _database.init();

  @override
  Future<List<StoredGame>> recentGames() => _database.recentGames();

  @override
  Future<int> saveGame(StoredGame game) => _database.insertGame(game);

  @override
  Future<void> saveSummary({
    required int gameId,
    required GameAnalysisSummary summary,
  }) {
    return _database.updateSummary(gameId: gameId, summary: summary);
  }
}

