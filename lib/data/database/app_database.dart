import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';

class AppDatabase {
  AppDatabase() : _executor = driftDatabase(name: 'chesscoach');

  final QueryExecutor _executor;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) {
      return;
    }

    await _executor.ensureOpen(_DbUser());
    await _executor.runCustom('PRAGMA foreign_keys = ON');

    await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS games (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        pgn TEXT NOT NULL,
        headers_json TEXT NOT NULL,
        result TEXT,
        opening_json TEXT,
        summary_json TEXT,
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS moves (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        game_id INTEGER NOT NULL,
        ply INTEGER NOT NULL,
        san TEXT NOT NULL,
        uci TEXT NOT NULL,
        fen_before TEXT NOT NULL,
        fen_after TEXT NOT NULL,
        white_move INTEGER NOT NULL,
        UNIQUE(game_id, ply),
        FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE
      )
    ''');

    await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS position_analyses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        game_id INTEGER NOT NULL,
        ply INTEGER NOT NULL,
        fen TEXT NOT NULL,
        analysis_json TEXT NOT NULL,
        annotation_json TEXT,
        UNIQUE(game_id, ply),
        FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE
      )
    ''');

    await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS coaching_reports (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        game_id INTEGER NOT NULL UNIQUE,
        report_json TEXT NOT NULL,
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE
      )
    ''');

    _initialized = true;
  }

  Future<int> insertGame(StoredGame game) async {
    await init();

    final existing = await _executor.runSelect(
      'SELECT id FROM games WHERE pgn = ? LIMIT 1',
      <Object?>[game.pgn],
    );
    if (existing.isNotEmpty) {
      final gameId = existing.first['id'] as int;
      await _executor.runUpdate(
        '''
        UPDATE games
        SET title = ?, headers_json = ?, result = ?, opening_json = ?
        WHERE id = ?
        ''',
        <Object?>[
          game.title,
          jsonEncode(game.headers),
          game.result,
          game.opening == null ? null : jsonEncode(game.opening!.toJson()),
          gameId,
        ],
      );
      await _replaceMoves(gameId: gameId, moves: game.moves);
      return gameId;
    }

    final gameId = await _executor.runInsert(
      '''
      INSERT INTO games (title, pgn, headers_json, result, opening_json, summary_json)
      VALUES (?, ?, ?, ?, ?, ?)
      ''',
      <Object?>[
        game.title,
        game.pgn,
        jsonEncode(game.headers),
        game.result,
        game.opening == null ? null : jsonEncode(game.opening!.toJson()),
        game.summary == null ? null : jsonEncode(game.summary!.toJson()),
      ],
    );

    await _replaceMoves(gameId: gameId, moves: game.moves);
    return gameId;
  }

  Future<void> saveAnalysisBundle({
    required int gameId,
    required List<ParsedMove> moves,
    required List<PositionAnalysis> analyses,
    required List<MoveAnnotation> annotations,
    required GameAnalysisSummary summary,
  }) async {
    await init();
    await _replaceMoves(gameId: gameId, moves: moves);
    await _executor.runUpdate(
      'UPDATE games SET summary_json = ? WHERE id = ?',
      <Object?>[jsonEncode(summary.toJson()), gameId],
    );

    await _executor.runDelete(
      'DELETE FROM position_analyses WHERE game_id = ?',
      <Object?>[gameId],
    );

    for (var i = 0; i < analyses.length; i++) {
      final annotation = i < annotations.length ? annotations[i] : null;
      await _executor.runInsert(
        '''
        INSERT INTO position_analyses (game_id, ply, fen, analysis_json, annotation_json)
        VALUES (?, ?, ?, ?, ?)
        ''',
        <Object?>[
          gameId,
          i + 1,
          analyses[i].fen,
          jsonEncode(analyses[i].toJson()),
          annotation == null ? null : jsonEncode(annotation.toJson()),
        ],
      );
    }

    await _executor.runCustom(
      '''
      INSERT INTO coaching_reports (game_id, report_json, created_at)
      VALUES (?, ?, CURRENT_TIMESTAMP)
      ON CONFLICT(game_id) DO UPDATE SET report_json = excluded.report_json, created_at = CURRENT_TIMESTAMP
      ''',
      <Object?>[gameId, jsonEncode(summary.toJson())],
    );
  }

  Future<List<StoredGame>> recentGames() async {
    await init();
    final rows = await _executor.runSelect(
      'SELECT * FROM games ORDER BY datetime(created_at) DESC LIMIT 20',
      const <Object?>[],
    );

    return rows.map(_mapGameRow).toList();
  }

  Future<List<StoredGame>> recentLichessGames() async {
    await init();
    final rows = await _executor.runSelect(
      '''
      SELECT *
      FROM games
      WHERE headers_json LIKE ?
      ORDER BY datetime(created_at) DESC
      LIMIT 30
      ''',
      const <Object?>['%lichess.org/%'],
    );

    return rows.map(_mapGameRow).toList();
  }

  Future<List<StoredGame>> recentChessComGames() async {
    await init();
    final rows = await _executor.runSelect(
      '''
      SELECT *
      FROM games
      WHERE lower(headers_json) LIKE ?
      ORDER BY datetime(created_at) DESC
      LIMIT 30
      ''',
      const <Object?>['%chess.com%'],
    );

    return rows.map(_mapGameRow).toList();
  }

  Future<List<StoredAnalysisBundle>> recentAnalysisBundles({
    int? limit,
    DateTime? since,
  }) async {
    await init();
    final queryBuffer = StringBuffer('''
      SELECT id
      FROM games
      WHERE summary_json IS NOT NULL
    ''');
    final params = <Object?>[];
    if (since != null) {
      queryBuffer.write(' AND datetime(created_at) >= datetime(?)');
      params.add(since.toUtc().toIso8601String());
    }
    queryBuffer.write(' ORDER BY datetime(created_at) DESC');
    if (limit != null) {
      queryBuffer.write(' LIMIT ?');
      params.add(limit);
    }
    final rows = await _executor.runSelect(
      queryBuffer.toString(),
      params,
    );

    final bundles = <StoredAnalysisBundle>[];
    for (final row in rows) {
      final gameId = row['id'] as int?;
      if (gameId == null) {
        continue;
      }
      final bundle = await loadGameBundle(gameId);
      if (bundle != null) {
        bundles.add(bundle);
      }
    }
    return bundles;
  }

  Future<StoredAnalysisBundle?> loadGameBundle(int gameId) async {
    await init();
    final rows = await _executor.runSelect(
      'SELECT * FROM games WHERE id = ? LIMIT 1',
      <Object?>[gameId],
    );
    if (rows.isEmpty) {
      return null;
    }

    final game = _mapGameRow(rows.first);
    final movesRows = await _executor.runSelect(
      'SELECT * FROM moves WHERE game_id = ? ORDER BY ply ASC',
      <Object?>[gameId],
    );
    final analysisRows = await _executor.runSelect(
      'SELECT * FROM position_analyses WHERE game_id = ? ORDER BY ply ASC',
      <Object?>[gameId],
    );
    final reportRows = await _executor.runSelect(
      'SELECT report_json FROM coaching_reports WHERE game_id = ? LIMIT 1',
      <Object?>[gameId],
    );

    final moves = movesRows
        .map(
          (row) => ParsedMove(
            ply: row['ply'] as int,
            san: row['san'] as String,
            uci: row['uci'] as String,
            fenBefore: row['fen_before'] as String,
            fenAfter: row['fen_after'] as String,
            whiteMove: (row['white_move'] as int) == 1,
          ),
        )
        .toList();

    final analyses = <PositionAnalysis>[];
    final annotations = <MoveAnnotation>[];
    for (final row in analysisRows) {
      analyses.add(
        PositionAnalysis.fromJson(
          Map<String, dynamic>.from(
            jsonDecode(row['analysis_json'] as String) as Map,
          ),
        ),
      );
      if (row['annotation_json'] != null) {
        annotations.add(
          MoveAnnotation.fromJson(
            Map<String, dynamic>.from(
              jsonDecode(row['annotation_json'] as String) as Map,
            ),
          ),
        );
      }
    }

    final summary = reportRows.isNotEmpty
        ? GameAnalysisSummary.fromJson(
            Map<String, dynamic>.from(
              jsonDecode(reportRows.first['report_json'] as String) as Map,
            ),
          )
        : game.summary;

    return StoredAnalysisBundle(
      game: game.copyWith(moves: moves, summary: summary),
      analyses: analyses,
      annotations: annotations,
      summary: summary,
    );
  }

  Future<void> _replaceMoves({
    required int gameId,
    required List<ParsedMove> moves,
  }) async {
    await _executor.runDelete('DELETE FROM moves WHERE game_id = ?', <Object?>[
      gameId,
    ]);

    for (final move in moves) {
      await _executor.runInsert(
        '''
        INSERT INTO moves (game_id, ply, san, uci, fen_before, fen_after, white_move)
        VALUES (?, ?, ?, ?, ?, ?, ?)
        ''',
        <Object?>[
          gameId,
          move.ply,
          move.san,
          move.uci,
          move.fenBefore,
          move.fenAfter,
          move.whiteMove ? 1 : 0,
        ],
      );
    }
  }

  StoredGame _mapGameRow(Map<String, Object?> row) {
    return StoredGame(
      id: row['id'] as int?,
      title: row['title'] as String,
      pgn: row['pgn'] as String,
      moves: const <ParsedMove>[],
      headers: Map<String, String>.from(
        jsonDecode(row['headers_json'] as String) as Map,
      ),
      result: row['result'] as String?,
      opening: row['opening_json'] == null
          ? null
          : OpeningMatch.fromJson(
              Map<String, dynamic>.from(
                jsonDecode(row['opening_json'] as String) as Map,
              ),
            ),
      summary: row['summary_json'] == null
          ? null
          : GameAnalysisSummary.fromJson(
              Map<String, dynamic>.from(
                jsonDecode(row['summary_json'] as String) as Map,
              ),
            ),
      createdAt: row['created_at'] == null
          ? null
          : DateTime.tryParse(row['created_at'] as String),
    );
  }
}

class _DbUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}
