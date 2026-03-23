import 'dart:math' as math;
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
      CREATE TABLE IF NOT EXISTS profiles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL UNIQUE,
        password TEXT,
        display_name TEXT NOT NULL,
        auth_provider TEXT NOT NULL,
        puzzle_score INTEGER NOT NULL DEFAULT 1200,
        email TEXT,
        google_email TEXT,
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    final profileColumns = await _executor.runSelect(
      'PRAGMA table_info(profiles)',
      const <Object?>[],
    );
    final hasEmail = profileColumns.any((row) => row['name'] == 'email');
    if (!hasEmail) {
      await _executor.runCustom('ALTER TABLE profiles ADD COLUMN email TEXT');
    }
    final hasPuzzleScore = profileColumns.any(
      (row) => row['name'] == 'puzzle_score',
    );
    if (!hasPuzzleScore) {
      await _executor.runCustom(
        'ALTER TABLE profiles ADD COLUMN puzzle_score INTEGER NOT NULL DEFAULT 1200',
      );
    }
    await _executor.runCustom(
      'UPDATE profiles SET puzzle_score = 1200 WHERE puzzle_score IS NULL',
    );

    await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS app_session (
        id INTEGER PRIMARY KEY CHECK(id = 1),
        current_profile_id INTEGER,
        remember_me INTEGER NOT NULL DEFAULT 1
      )
    ''');

    final sessionColumns = await _executor.runSelect(
      'PRAGMA table_info(app_session)',
      const <Object?>[],
    );
    final hasRememberMe = sessionColumns.any(
      (row) => row['name'] == 'remember_me',
    );
    if (!hasRememberMe) {
      await _executor.runCustom(
        'ALTER TABLE app_session ADD COLUMN remember_me INTEGER NOT NULL DEFAULT 1',
      );
    }

    await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS games (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id INTEGER,
        title TEXT NOT NULL,
        pgn TEXT NOT NULL,
        headers_json TEXT NOT NULL,
        result TEXT,
        opening_json TEXT,
        summary_json TEXT,
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    final columns = await _executor.runSelect(
      'PRAGMA table_info(games)',
      const <Object?>[],
    );
    final hasProfileId = columns.any((row) => row['name'] == 'profile_id');
    if (!hasProfileId) {
      await _executor
          .runCustom('ALTER TABLE games ADD COLUMN profile_id INTEGER');
    }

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
    await _bootstrapProfiles();
  }

  Future<AppProfile> createLocalProfile({
    required String username,
    required String password,
    String? displayName,
    bool rememberMe = true,
  }) async {
    await init();

    final normalizedUsername = username.trim();
    if (normalizedUsername.isEmpty || password.isEmpty) {
      throw StateError('Kullanici adi ve sifre zorunludur.');
    }

    final existing = await _executor.runSelect(
      'SELECT id FROM profiles WHERE lower(username) = lower(?) LIMIT 1',
      <Object?>[normalizedUsername],
    );
    if (existing.isNotEmpty) {
      throw StateError('Bu kullanici adi zaten kayitli.');
    }

    final profileId = await _executor.runInsert(
      '''
      INSERT INTO profiles (username, password, display_name, auth_provider)
      VALUES (?, ?, ?, ?)
      ''',
      <Object?>[
        normalizedUsername,
        password,
        displayName?.trim().isNotEmpty == true
            ? displayName!.trim()
            : normalizedUsername,
        'local',
      ],
    );

    await setActiveProfile(profileId, rememberMe: rememberMe);
    final profile = await currentProfile();
    return profile!;
  }

  Future<AppProfile> loginLocal({
    required String username,
    required String password,
    bool rememberMe = true,
  }) async {
    await init();

    final rows = await _executor.runSelect(
      '''
      SELECT *
      FROM profiles
      WHERE lower(username) = lower(?)
      LIMIT 1
      ''',
      <Object?>[username.trim()],
    );
    if (rows.isEmpty) {
      throw StateError('Kullanici bulunamadi.');
    }

    final row = rows.first;
    if ((row['password'] as String?) != password) {
      throw StateError('Sifre hatali.');
    }

    final profile = _mapProfileRow(row);
    await setActiveProfile(profile.id, rememberMe: rememberMe);
    return profile;
  }

  Future<AppProfile> loginGoogleProfile({
    required String email,
    required String displayName,
    bool rememberMe = true,
  }) async {
    await init();

    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      throw StateError('Google e-posta bilgisi bos olamaz.');
    }

    final resolvedDisplayName = displayName.trim().isNotEmpty
        ? displayName.trim()
        : normalizedEmail.split('@').first;
    final username = 'google:$normalizedEmail';

    final existingGoogleRow = await _findGoogleProfileRow(
      normalizedEmail: normalizedEmail,
      googleUsername: username,
    );
    if (existingGoogleRow != null) {
      return _activateGoogleLinkedProfile(
        row: existingGoogleRow,
        normalizedEmail: normalizedEmail,
        fallbackUsername: username,
        fallbackDisplayName: resolvedDisplayName,
        rememberMe: rememberMe,
      );
    }

    final localCandidate = await _findLocalProfileForGoogleLink(
      normalizedEmail: normalizedEmail,
      resolvedDisplayName: resolvedDisplayName,
    );
    if (localCandidate != null) {
      return _activateGoogleLinkedProfile(
        row: localCandidate,
        normalizedEmail: normalizedEmail,
        fallbackUsername: username,
        fallbackDisplayName: resolvedDisplayName,
        rememberMe: rememberMe,
      );
    }

    final profileId = await _executor.runInsert(
      '''
      INSERT INTO profiles (
        username,
        password,
        display_name,
        auth_provider,
        email,
        google_email
      )
      VALUES (?, ?, ?, ?, ?, ?)
      ''',
      <Object?>[
        username,
        null,
        resolvedDisplayName,
        'google',
        normalizedEmail,
        normalizedEmail,
      ],
    );

    await setActiveProfile(profileId, rememberMe: rememberMe);
    final profile = await currentProfile();
    return profile!;
  }

  Future<AppProfile> _activateGoogleLinkedProfile({
    required Map<String, Object?> row,
    required String normalizedEmail,
    required String fallbackUsername,
    required String fallbackDisplayName,
    required bool rememberMe,
  }) async {
    final profile = _mapProfileRow(row);
    final currentUsername = profile.username.trim();
    final currentDisplayName = profile.displayName.trim();
    final nextUsername =
        profile.authProvider == 'local' && currentUsername.isNotEmpty
            ? currentUsername
            : fallbackUsername;
    final nextDisplayName = currentDisplayName.isNotEmpty
        ? currentDisplayName
        : fallbackDisplayName;

    await _executor.runUpdate(
      '''
      UPDATE profiles
      SET username = ?, display_name = ?, auth_provider = ?, email = ?, google_email = ?
      WHERE id = ?
      ''',
      <Object?>[
        nextUsername,
        nextDisplayName,
        'google',
        normalizedEmail,
        normalizedEmail,
        profile.id,
      ],
    );

    await setActiveProfile(profile.id, rememberMe: rememberMe);
    final active = await currentProfile();
    return active!;
  }

  Future<Map<String, Object?>?> _findGoogleProfileRow({
    required String normalizedEmail,
    required String googleUsername,
  }) async {
    final rows = await _executor.runSelect(
      '''
      SELECT *
      FROM profiles
      WHERE lower(google_email) = lower(?) OR lower(username) = lower(?)
      ORDER BY
        CASE
          WHEN lower(google_email) = lower(?) THEN 0
          WHEN lower(username) = lower(?) THEN 1
          ELSE 2
        END,
        id DESC
      LIMIT 1
      ''',
      <Object?>[
        normalizedEmail,
        googleUsername,
        normalizedEmail,
        googleUsername,
      ],
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<Map<String, Object?>?> _findLocalProfileForGoogleLink({
    required String normalizedEmail,
    required String resolvedDisplayName,
  }) async {
    final emailRows = await _executor.runSelect(
      '''
      SELECT *
      FROM profiles
      WHERE auth_provider = 'local' AND lower(coalesce(email, '')) = lower(?)
      ORDER BY id DESC
      LIMIT 1
      ''',
      <Object?>[normalizedEmail],
    );
    if (emailRows.isNotEmpty) {
      return emailRows.first;
    }

    final usernameRows = await _executor.runSelect(
      '''
      SELECT *
      FROM profiles
      WHERE auth_provider = 'local' AND lower(username) = lower(?)
      ORDER BY id DESC
      LIMIT 1
      ''',
      <Object?>[normalizedEmail.split('@').first],
    );
    if (usernameRows.isNotEmpty) {
      return usernameRows.first;
    }

    final displayRows = await _executor.runSelect(
      '''
      SELECT *
      FROM profiles
      WHERE auth_provider = 'local' AND lower(display_name) = lower(?)
      ORDER BY id DESC
      ''',
      <Object?>[resolvedDisplayName],
    );
    if (displayRows.length == 1) {
      return displayRows.first;
    }

    return null;
  }

  Future<void> setActiveProfile(int? profileId,
      {bool rememberMe = true}) async {
    await init();
    await _executor.runCustom(
      '''
      INSERT INTO app_session (id, current_profile_id, remember_me)
      VALUES (1, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        current_profile_id = excluded.current_profile_id,
        remember_me = excluded.remember_me
      ''',
      <Object?>[profileId, rememberMe ? 1 : 0],
    );
  }

  Future<AppProfile?> restoreRememberedProfile() async {
    await init();
    final rows = await _executor.runSelect(
      '''
      SELECT p.*
      FROM app_session s
      JOIN profiles p ON p.id = s.current_profile_id
      WHERE s.id = 1 AND s.remember_me = 1
      LIMIT 1
      ''',
      const <Object?>[],
    );
    if (rows.isEmpty) {
      return null;
    }
    return _mapProfileRow(rows.first);
  }

  Future<AppProfile?> currentProfile() async {
    await init();
    final rows = await _executor.runSelect(
      '''
      SELECT p.*
      FROM app_session s
      JOIN profiles p ON p.id = s.current_profile_id
      WHERE s.id = 1
      LIMIT 1
      ''',
      const <Object?>[],
    );
    if (rows.isEmpty) {
      return null;
    }
    return _mapProfileRow(rows.first);
  }

  Future<void> logout() async {
    await setActiveProfile(null, rememberMe: false);
  }

  Future<AppProfile> updateProfile({
    required int profileId,
    required String username,
    required String displayName,
    String? email,
    String? password,
  }) async {
    await init();

    final normalizedUsername = username.trim();
    final normalizedDisplayName = displayName.trim();
    final normalizedEmail = email?.trim();

    if (normalizedUsername.isEmpty) {
      throw StateError('Kullanici adi bos olamaz.');
    }
    if (normalizedDisplayName.isEmpty) {
      throw StateError('Gorunen ad bos olamaz.');
    }

    final duplicate = await _executor.runSelect(
      '''
      SELECT id
      FROM profiles
      WHERE lower(username) = lower(?) AND id != ?
      LIMIT 1
      ''',
      <Object?>[normalizedUsername, profileId],
    );
    if (duplicate.isNotEmpty) {
      throw StateError('Bu kullanici adi zaten kullaniliyor.');
    }

    final rows = await _executor.runSelect(
      'SELECT password, google_email FROM profiles WHERE id = ? LIMIT 1',
      <Object?>[profileId],
    );
    if (rows.isEmpty) {
      throw StateError('Profil bulunamadi.');
    }

    final existingPassword = rows.first['password'] as String?;
    final nextPassword = password != null && password.trim().isNotEmpty
        ? password.trim()
        : existingPassword;

    await _executor.runUpdate(
      '''
      UPDATE profiles
      SET username = ?, display_name = ?, email = ?, password = ?
      WHERE id = ?
      ''',
      <Object?>[
        normalizedUsername,
        normalizedDisplayName,
        normalizedEmail?.isEmpty == true ? null : normalizedEmail,
        nextPassword,
        profileId,
      ],
    );

    final updated = await _executor.runSelect(
      'SELECT * FROM profiles WHERE id = ? LIMIT 1',
      <Object?>[profileId],
    );
    return _mapProfileRow(updated.first);
  }

  Future<AppProfile?> applyPuzzleScoreResult({
    required bool success,
    int successDelta = 12,
    int failureDelta = -8,
  }) async {
    await init();
    final activeProfileId = await _currentProfileId();
    if (activeProfileId == null) {
      return null;
    }

    final rows = await _executor.runSelect(
      'SELECT puzzle_score FROM profiles WHERE id = ? LIMIT 1',
      <Object?>[activeProfileId],
    );
    if (rows.isEmpty) {
      return null;
    }

    final currentScore = (rows.first['puzzle_score'] as int?) ?? 1200;
    final delta = success ? successDelta : failureDelta;
    final nextScore = math.max(0, currentScore + delta);

    await _executor.runUpdate(
      'UPDATE profiles SET puzzle_score = ? WHERE id = ?',
      <Object?>[nextScore, activeProfileId],
    );

    final updated = await _executor.runSelect(
      'SELECT * FROM profiles WHERE id = ? LIMIT 1',
      <Object?>[activeProfileId],
    );
    return updated.isEmpty ? null : _mapProfileRow(updated.first);
  }

  Future<int> insertGame(StoredGame game) async {
    await init();
    final activeProfileId = await _currentProfileId();
    if (activeProfileId == null) {
      throw StateError('Oyun kaydetmek icin once bir profile giris yapin.');
    }

    final existing = await _executor.runSelect(
      'SELECT id FROM games WHERE profile_id = ? AND pgn = ? LIMIT 1',
      <Object?>[activeProfileId, game.pgn],
    );
    if (existing.isNotEmpty) {
      final gameId = existing.first['id'] as int;
      await _executor.runUpdate(
        '''
        UPDATE games
        SET profile_id = ?, title = ?, headers_json = ?, result = ?, opening_json = ?
        WHERE id = ?
        ''',
        <Object?>[
          activeProfileId,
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
      INSERT INTO games (
        profile_id,
        title,
        pgn,
        headers_json,
        result,
        opening_json,
        summary_json
      )
      VALUES (?, ?, ?, ?, ?, ?, ?)
      ''',
      <Object?>[
        activeProfileId,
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
    final activeProfileId = await _currentProfileId();
    if (activeProfileId == null) {
      return const <StoredGame>[];
    }
    final rows = await _executor.runSelect(
      '''
      SELECT *
      FROM games
      WHERE profile_id = ?
      ORDER BY datetime(created_at) DESC
      ''',
      <Object?>[activeProfileId],
    );

    return rows.map(_mapGameRow).toList();
  }

  Future<List<StoredGame>> recentLichessGames() async {
    await init();
    final activeProfileId = await _currentProfileId();
    if (activeProfileId == null) {
      return const <StoredGame>[];
    }
    final rows = await _executor.runSelect(
      '''
      SELECT *
      FROM games
      WHERE profile_id = ? AND headers_json LIKE ?
      ORDER BY datetime(created_at) DESC
      ''',
      <Object?>[activeProfileId, '%lichess.org/%'],
    );

    return rows.map(_mapGameRow).toList();
  }

  Future<List<StoredGame>> recentChessComGames() async {
    await init();
    final activeProfileId = await _currentProfileId();
    if (activeProfileId == null) {
      return const <StoredGame>[];
    }
    final rows = await _executor.runSelect(
      '''
      SELECT *
      FROM games
      WHERE profile_id = ? AND lower(headers_json) LIKE ?
      ORDER BY datetime(created_at) DESC
      ''',
      <Object?>[activeProfileId, '%chess.com%'],
    );

    return rows.map(_mapGameRow).toList();
  }

  Future<List<StoredAnalysisBundle>> recentAnalysisBundles({
    int? limit,
    DateTime? since,
  }) async {
    await init();
    final activeProfileId = await _currentProfileId();
    if (activeProfileId == null) {
      return const <StoredAnalysisBundle>[];
    }
    final queryBuffer = StringBuffer('''
      SELECT id
      FROM games
      WHERE profile_id = ? AND summary_json IS NOT NULL
    ''');
    final params = <Object?>[activeProfileId];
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
    final activeProfileId = await _currentProfileId();
    if (activeProfileId == null) {
      return null;
    }
    final rows = await _executor.runSelect(
      'SELECT * FROM games WHERE id = ? AND profile_id = ? LIMIT 1',
      <Object?>[gameId, activeProfileId],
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

  AppProfile _mapProfileRow(Map<String, Object?> row) {
    final password = row['password'] as String?;
    final storedEmail = row['email'] as String?;
    final googleEmail = row['google_email'] as String?;
    return AppProfile(
      id: row['id'] as int,
      username: row['username'] as String,
      displayName: row['display_name'] as String,
      authProvider: row['auth_provider'] as String,
      puzzleScore: (row['puzzle_score'] as int?) ?? 1200,
      googleEmail: googleEmail,
      email: storedEmail ?? googleEmail,
      hasPassword: password != null && password.trim().isNotEmpty,
    );
  }

  Future<int?> _currentProfileId() async {
    final rows = await _executor.runSelect(
      'SELECT current_profile_id FROM app_session WHERE id = 1 LIMIT 1',
      const <Object?>[],
    );
    if (rows.isEmpty) {
      return null;
    }
    return rows.first['current_profile_id'] as int?;
  }

  Future<void> _bootstrapProfiles() async {
    final profileRows = await _executor.runSelect(
      'SELECT id FROM profiles ORDER BY id ASC LIMIT 1',
      const <Object?>[],
    );
    final gameRows = await _executor.runSelect(
      'SELECT COUNT(*) AS total FROM games',
      const <Object?>[],
    );
    final hasGames = ((gameRows.first['total'] as int?) ?? 0) > 0;

    int? fallbackProfileId =
        profileRows.isEmpty ? null : profileRows.first['id'] as int?;
    if (fallbackProfileId == null && hasGames) {
      fallbackProfileId = await _executor.runInsert(
        '''
        INSERT INTO profiles (username, password, display_name, auth_provider)
        VALUES (?, ?, ?, ?)
        ''',
        <Object?>['legacy', null, 'Legacy Profile', 'local'],
      );
    }

    if (fallbackProfileId != null) {
      await _executor.runUpdate(
        'UPDATE games SET profile_id = ? WHERE profile_id IS NULL',
        <Object?>[fallbackProfileId],
      );
    }

    final sessionRows = await _executor.runSelect(
      'SELECT current_profile_id FROM app_session WHERE id = 1 LIMIT 1',
      const <Object?>[],
    );
    if (sessionRows.isEmpty && fallbackProfileId != null) {
      await setActiveProfile(fallbackProfileId);
    }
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
