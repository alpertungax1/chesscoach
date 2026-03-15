import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

abstract class AnalysisRepository {
  Future<void> init();
  Future<int> saveGame(StoredGame game);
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
}
