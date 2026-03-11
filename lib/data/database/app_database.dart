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
    _initialized = true;
  }

  Future<int> insertGame(StoredGame game) async {
    await init();
    return _executor.runInsert(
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
  }

  Future<void> updateSummary({
    required int gameId,
    required GameAnalysisSummary summary,
  }) async {
    await init();
    await _executor.runUpdate(
      'UPDATE games SET summary_json = ? WHERE id = ?',
      <Object?>[
        jsonEncode(summary.toJson()),
        gameId,
      ],
    );
  }

  Future<List<StoredGame>> recentGames() async {
    await init();
    final rows = await _executor.runSelect(
      'SELECT * FROM games ORDER BY datetime(created_at) DESC LIMIT 20',
      const <Object?>[],
    );

    return rows
        .map(
          (row) => StoredGame(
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
          ),
        )
        .toList();
  }
}

class _DbUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 1;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {}
}
