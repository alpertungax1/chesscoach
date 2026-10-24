import 'dart:math' as math;
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/util/password_hasher.dart';
import 'package:chesscoach/util/text_encoding_utils.dart';

class AppDatabase {
  AppDatabase()
      : _executor = driftDatabase(
          name: 'chesscoach',
          native: DriftNativeOptions(
            // SQLite fails immediately with SQLITE_BUSY when another
            // connection holds the write lock. That lock can come from a
            // second ChessCoach window, a backup tool or an antivirus scan,
            // so wait for it instead of surfacing "database is locked" on the
            // login screen.
            setup: (database) {
              database.select('PRAGMA busy_timeout = 5000');
            },
          ),
        );

  final QueryExecutor _executor;
  final PasswordHasher _passwordHasher = const PasswordHasher();
  bool _initialized = false;
  Future<void>? _initFuture;

  Future<void> init() {
    if (_initialized) {
      return Future<void>.value();
    }
    final inFlight = _initFuture;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _performInit();
    _initFuture = future;
    return future;
  }

  Future<void> _performInit() async {
    try {
      await _executor.ensureOpen(_DbUser());
      await _executor.runCustom('PRAGMA foreign_keys = ON');
      try {
        // WAL lets readers continue while a writer holds the database. The
        // switch itself needs a short exclusive lock, so ignore a transient
        // failure and keep the previous journal mode.
        await _executor.runSelect(
          'PRAGMA journal_mode = WAL',
          const <Object?>[],
        );
      } catch (_) {
        // Retried on the next start; correctness does not depend on WAL.
      }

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
      final hasSyncEndpoint = sessionColumns.any(
        (row) => row['name'] == 'sync_endpoint',
      );
      if (!hasSyncEndpoint) {
        await _executor.runCustom(
          'ALTER TABLE app_session ADD COLUMN sync_endpoint TEXT',
        );
      }
      final hasLastSyncAt = sessionColumns.any(
        (row) => row['name'] == 'last_sync_at',
      );
      if (!hasLastSyncAt) {
        await _executor.runCustom(
          'ALTER TABLE app_session ADD COLUMN last_sync_at TEXT',
        );
      }
      final hasThemeMode = sessionColumns.any(
        (row) => row['name'] == 'theme_mode',
      );
      if (!hasThemeMode) {
        await _executor.runCustom(
          'ALTER TABLE app_session ADD COLUMN theme_mode TEXT',
        );
      }
      final hasMobileEngineEmbedded = sessionColumns.any(
        (row) => row['name'] == 'mobile_engine_embedded',
      );
      if (!hasMobileEngineEmbedded) {
        await _executor.runCustom(
          'ALTER TABLE app_session ADD COLUMN mobile_engine_embedded INTEGER NOT NULL DEFAULT 1',
        );
      }
      final hasMobileEnginePath = sessionColumns.any(
        (row) => row['name'] == 'mobile_engine_path',
      );
      if (!hasMobileEnginePath) {
        await _executor.runCustom(
          'ALTER TABLE app_session ADD COLUMN mobile_engine_path TEXT',
        );
      }
      final hasLichessUsername = sessionColumns.any(
        (row) => row['name'] == 'lichess_username',
      );
      if (!hasLichessUsername) {
        await _executor.runCustom(
          'ALTER TABLE app_session ADD COLUMN lichess_username TEXT',
        );
      }
      final hasChessComUsername = sessionColumns.any(
        (row) => row['name'] == 'chesscom_username',
      );
      if (!hasChessComUsername) {
        await _executor.runCustom(
          'ALTER TABLE app_session ADD COLUMN chesscom_username TEXT',
        );
      }
      final hasLichessMaxGames = sessionColumns.any(
        (row) => row['name'] == 'lichess_max_games',
      );
      if (!hasLichessMaxGames) {
        await _executor.runCustom(
          'ALTER TABLE app_session ADD COLUMN lichess_max_games INTEGER NOT NULL DEFAULT 20',
        );
      }
      final hasChessComMaxGames = sessionColumns.any(
        (row) => row['name'] == 'chesscom_max_games',
      );
      if (!hasChessComMaxGames) {
        await _executor.runCustom(
          'ALTER TABLE app_session ADD COLUMN chesscom_max_games INTEGER NOT NULL DEFAULT 20',
        );
      }
      final hasCloudEvalToken = sessionColumns.any(
        (row) => row['name'] == 'cloud_eval_token',
      );
      if (!hasCloudEvalToken) {
        await _executor.runCustom(
          'ALTER TABLE app_session ADD COLUMN cloud_eval_token TEXT',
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

      await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS remote_import_state (
        profile_id INTEGER NOT NULL,
        source TEXT NOT NULL,
        username TEXT NOT NULL,
        last_imported_at_ms INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY(profile_id, source, username),
        FOREIGN KEY(profile_id) REFERENCES profiles(id) ON DELETE CASCADE
      )
    ''');

      await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS cloud_eval_cache (
        fen TEXT NOT NULL,
        multi_pv INTEGER NOT NULL,
        analysis_json TEXT NOT NULL,
        depth INTEGER NOT NULL,
        updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY(fen, multi_pv)
      )
    ''');

      await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS tablebase_cache (
        fen TEXT PRIMARY KEY,
        analysis_json TEXT NOT NULL,
        depth INTEGER NOT NULL,
        updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      )
    ''');

      await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS learned_position_memory (
        profile_id INTEGER NOT NULL,
        fen TEXT NOT NULL,
        phase TEXT NOT NULL,
        best_move TEXT NOT NULL,
        score_cp INTEGER NOT NULL DEFAULT 0,
        source TEXT NOT NULL,
        note TEXT,
        hit_count INTEGER NOT NULL DEFAULT 1,
        last_seen_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY(profile_id, fen),
        FOREIGN KEY(profile_id) REFERENCES profiles(id) ON DELETE CASCADE
      )
    ''');

      await _executor.runCustom('''
      CREATE TABLE IF NOT EXISTS training_knowledge_memory (
        profile_id INTEGER NOT NULL,
        source_id TEXT NOT NULL,
        scope TEXT NOT NULL,
        bucket_key TEXT NOT NULL,
        bucket_label TEXT NOT NULL,
        title TEXT NOT NULL,
        relative_path TEXT NOT NULL,
        phase TEXT NOT NULL,
        themes_json TEXT NOT NULL,
        summary TEXT NOT NULL,
        updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY(profile_id, source_id),
        FOREIGN KEY(profile_id) REFERENCES profiles(id) ON DELETE CASCADE
      )
    ''');

      _initialized = true;
      await _bootstrapProfiles();
    } finally {
      _initFuture = null;
    }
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
        _passwordHasher.hash(password),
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
    final storedPassword = row['password'] as String?;
    if (!_passwordHasher.verify(password, storedPassword)) {
      throw StateError('Sifre hatali.');
    }

    // Migrate legacy plaintext passwords on successful login.
    if (!_passwordHasher.isHashed(storedPassword)) {
      await _executor.runUpdate(
        'UPDATE profiles SET password = ? WHERE id = ?',
        <Object?>[_passwordHasher.hash(password), row['id']],
      );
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

  /// Only link local profiles that already store the verified Google email.
  /// Username / display-name heuristics are intentionally not used (account takeover risk).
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

  Future<String?> syncEndpoint() async {
    await init();
    final rows = await _executor.runSelect(
      'SELECT sync_endpoint FROM app_session WHERE id = 1 LIMIT 1',
      const <Object?>[],
    );
    if (rows.isEmpty) {
      return null;
    }
    final endpoint = rows.first['sync_endpoint'] as String?;
    if (endpoint == null || endpoint.trim().isEmpty) {
      return null;
    }
    return endpoint.trim();
  }

  Future<DateTime?> lastSyncAt() async {
    await init();
    final rows = await _executor.runSelect(
      'SELECT last_sync_at FROM app_session WHERE id = 1 LIMIT 1',
      const <Object?>[],
    );
    if (rows.isEmpty) {
      return null;
    }
    final raw = rows.first['last_sync_at'] as String?;
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(raw);
  }

  Future<void> setSyncEndpoint(String? endpoint) async {
    await init();
    final normalized = endpoint?.trim();
    await _executor.runCustom(
      '''
      INSERT INTO app_session (id, sync_endpoint)
      VALUES (1, ?)
      ON CONFLICT(id) DO UPDATE SET sync_endpoint = excluded.sync_endpoint
      ''',
      <Object?>[
        normalized == null || normalized.isEmpty ? null : normalized,
      ],
    );
  }

  Future<void> markSyncCompleted(DateTime completedAt) async {
    await init();
    await _executor.runCustom(
      '''
      INSERT INTO app_session (id, last_sync_at)
      VALUES (1, ?)
      ON CONFLICT(id) DO UPDATE SET last_sync_at = excluded.last_sync_at
      ''',
      <Object?>[completedAt.toUtc().toIso8601String()],
    );
  }

  Future<int?> remoteImportCursorMs({
    required String source,
    required String username,
  }) async {
    await init();
    final profileId = await _currentProfileId();
    if (profileId == null) {
      return null;
    }
    final normalizedSource = source.trim().toLowerCase();
    final normalizedUsername = username.trim().toLowerCase();
    if (normalizedSource.isEmpty || normalizedUsername.isEmpty) {
      return null;
    }
    final rows = await _executor.runSelect(
      '''
      SELECT last_imported_at_ms
      FROM remote_import_state
      WHERE profile_id = ? AND source = ? AND username = ?
      LIMIT 1
      ''',
      <Object?>[profileId, normalizedSource, normalizedUsername],
    );
    if (rows.isEmpty) {
      return null;
    }
    final raw = rows.first['last_imported_at_ms'];
    if (raw is int) {
      return raw > 0 ? raw : null;
    }
    if (raw is num) {
      final value = raw.toInt();
      return value > 0 ? value : null;
    }
    return null;
  }

  Future<void> saveRemoteImportCursorMs({
    required String source,
    required String username,
    required int cursorMs,
  }) async {
    await init();
    final profileId = await _currentProfileId();
    if (profileId == null) {
      return;
    }
    final normalizedSource = source.trim().toLowerCase();
    final normalizedUsername = username.trim().toLowerCase();
    if (normalizedSource.isEmpty ||
        normalizedUsername.isEmpty ||
        cursorMs <= 0) {
      return;
    }
    await _executor.runCustom(
      '''
      INSERT INTO remote_import_state (
        profile_id,
        source,
        username,
        last_imported_at_ms,
        updated_at
      )
      VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(profile_id, source, username) DO UPDATE SET
        last_imported_at_ms = excluded.last_imported_at_ms,
        updated_at = excluded.updated_at
      ''',
      <Object?>[
        profileId,
        normalizedSource,
        normalizedUsername,
        cursorMs,
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
  }

  Future<PositionAnalysis?> loadCloudEvalCache({
    required String fen,
    required int multiPv,
    int? minDepth,
  }) async {
    await init();
    final normalizedFen = fen.trim();
    if (normalizedFen.isEmpty || multiPv <= 0) {
      return null;
    }
    final rows = await _executor.runSelect(
      '''
      SELECT analysis_json, depth
      FROM cloud_eval_cache
      WHERE fen = ? AND multi_pv = ?
      LIMIT 1
      ''',
      <Object?>[normalizedFen, multiPv],
    );
    if (rows.isEmpty) {
      return null;
    }
    final depth = (rows.first['depth'] as int?) ?? 0;
    if (minDepth != null && depth < minDepth) {
      return null;
    }
    final raw = rows.first['analysis_json'] as String?;
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    return PositionAnalysis.fromJson(decoded);
  }

  Future<void> saveCloudEvalCache({
    required PositionAnalysis analysis,
    required int multiPv,
  }) async {
    await init();
    if (analysis.fen.trim().isEmpty || multiPv <= 0) {
      return;
    }
    await _executor.runCustom(
      '''
      INSERT INTO cloud_eval_cache (
        fen,
        multi_pv,
        analysis_json,
        depth,
        updated_at
      )
      VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(fen, multi_pv) DO UPDATE SET
        analysis_json = excluded.analysis_json,
        depth = excluded.depth,
        updated_at = excluded.updated_at
      ''',
      <Object?>[
        analysis.fen.trim(),
        multiPv,
        jsonEncode(analysis.toJson()),
        analysis.depth,
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
  }

  Future<PositionAnalysis?> loadTablebaseCache(String fen) async {
    await init();
    final normalizedFen = fen.trim();
    if (normalizedFen.isEmpty) {
      return null;
    }
    final rows = await _executor.runSelect(
      '''
      SELECT analysis_json
      FROM tablebase_cache
      WHERE fen = ?
      LIMIT 1
      ''',
      <Object?>[normalizedFen],
    );
    if (rows.isEmpty) {
      return null;
    }
    final raw = rows.first['analysis_json'] as String?;
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    return PositionAnalysis.fromJson(decoded);
  }

  Future<void> saveTablebaseCache(PositionAnalysis analysis) async {
    await init();
    final normalizedFen = analysis.fen.trim();
    if (normalizedFen.isEmpty) {
      return;
    }
    await _executor.runCustom(
      '''
      INSERT INTO tablebase_cache (
        fen,
        analysis_json,
        depth,
        updated_at
      )
      VALUES (?, ?, ?, ?)
      ON CONFLICT(fen) DO UPDATE SET
        analysis_json = excluded.analysis_json,
        depth = excluded.depth,
        updated_at = excluded.updated_at
      ''',
      <Object?>[
        normalizedFen,
        jsonEncode(analysis.toJson()),
        analysis.depth,
        DateTime.now().toUtc().toIso8601String(),
      ],
    );
  }

  Future<String?> themeModePreference() async {
    await init();
    final rows = await _executor.runSelect(
      'SELECT theme_mode FROM app_session WHERE id = 1 LIMIT 1',
      const <Object?>[],
    );
    if (rows.isEmpty) {
      return null;
    }
    final mode = rows.first['theme_mode'] as String?;
    if (mode == null || mode.trim().isEmpty) {
      return null;
    }
    return mode.trim();
  }

  Future<void> setThemeModePreference(String? mode) async {
    await init();
    final normalized = mode?.trim();
    await _executor.runCustom(
      '''
      INSERT INTO app_session (id, theme_mode)
      VALUES (1, ?)
      ON CONFLICT(id) DO UPDATE SET theme_mode = excluded.theme_mode
      ''',
      <Object?>[
        normalized == null || normalized.isEmpty ? null : normalized,
      ],
    );
  }

  Future<String?> cloudEvalToken() async {
    await init();
    final rows = await _executor.runSelect(
      'SELECT cloud_eval_token FROM app_session WHERE id = 1 LIMIT 1',
      const <Object?>[],
    );
    if (rows.isEmpty) {
      return null;
    }
    final token = rows.first['cloud_eval_token'] as String?;
    if (token == null || token.trim().isEmpty) {
      return null;
    }
    return token.trim();
  }

  Future<void> setCloudEvalToken(String? token) async {
    await init();
    final normalized = token?.trim();
    await _executor.runCustom(
      '''
      INSERT INTO app_session (id, cloud_eval_token)
      VALUES (1, ?)
      ON CONFLICT(id) DO UPDATE SET cloud_eval_token = excluded.cloud_eval_token
      ''',
      <Object?>[
        normalized == null || normalized.isEmpty ? null : normalized,
      ],
    );
  }

  Future<
      ({
        String? lichessUsername,
        String? chessComUsername,
        int lichessMaxGames,
        int chessComMaxGames,
      })> cloudImportPreferences() async {
    await init();
    final rows = await _executor.runSelect(
      '''
      SELECT
        lichess_username,
        chesscom_username,
        lichess_max_games,
        chesscom_max_games
      FROM app_session
      WHERE id = 1
      LIMIT 1
      ''',
      const <Object?>[],
    );
    if (rows.isEmpty) {
      return (
        lichessUsername: null,
        chessComUsername: null,
        lichessMaxGames: 20,
        chessComMaxGames: 20,
      );
    }
    final row = rows.first;
    final lichessUsername = (row['lichess_username'] as String?)?.trim();
    final chessComUsername = (row['chesscom_username'] as String?)?.trim();
    final lichessMax = (row['lichess_max_games'] as int?) ?? 20;
    final chessComMax = (row['chesscom_max_games'] as int?) ?? 20;
    return (
      lichessUsername: (lichessUsername == null || lichessUsername.isEmpty)
          ? null
          : lichessUsername,
      chessComUsername: (chessComUsername == null || chessComUsername.isEmpty)
          ? null
          : chessComUsername,
      lichessMaxGames: lichessMax.clamp(1, 100),
      chessComMaxGames: chessComMax.clamp(1, 100),
    );
  }

  Future<void> setCloudImportPreferences({
    String? lichessUsername,
    String? chessComUsername,
    int? lichessMaxGames,
    int? chessComMaxGames,
  }) async {
    await init();
    final current = await cloudImportPreferences();
    final nextLichessUsername =
        (lichessUsername ?? current.lichessUsername)?.trim();
    final nextChessComUsername =
        (chessComUsername ?? current.chessComUsername)?.trim();
    final nextLichessMax =
        (lichessMaxGames ?? current.lichessMaxGames).clamp(1, 100);
    final nextChessComMax =
        (chessComMaxGames ?? current.chessComMaxGames).clamp(1, 100);

    await _executor.runCustom(
      '''
      INSERT INTO app_session (
        id,
        lichess_username,
        chesscom_username,
        lichess_max_games,
        chesscom_max_games
      )
      VALUES (1, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        lichess_username = excluded.lichess_username,
        chesscom_username = excluded.chesscom_username,
        lichess_max_games = excluded.lichess_max_games,
        chesscom_max_games = excluded.chesscom_max_games
      ''',
      <Object?>[
        nextLichessUsername == null || nextLichessUsername.isEmpty
            ? null
            : nextLichessUsername,
        nextChessComUsername == null || nextChessComUsername.isEmpty
            ? null
            : nextChessComUsername,
        nextLichessMax,
        nextChessComMax,
      ],
    );
  }

  Future<({bool useEmbedded, String? customPath})>
      mobileEnginePreference() async {
    await init();
    final rows = await _executor.runSelect(
      '''
      SELECT mobile_engine_embedded, mobile_engine_path
      FROM app_session
      WHERE id = 1
      LIMIT 1
      ''',
      const <Object?>[],
    );
    if (rows.isEmpty) {
      return (useEmbedded: true, customPath: null);
    }
    final embedded = (rows.first['mobile_engine_embedded'] as int?) ?? 1;
    final path = rows.first['mobile_engine_path'] as String?;
    final normalizedPath =
        path == null || path.trim().isEmpty ? null : path.trim();
    return (
      useEmbedded: embedded != 0,
      customPath: normalizedPath,
    );
  }

  Future<void> setMobileEnginePreference({
    required bool useEmbedded,
    String? customPath,
  }) async {
    await init();
    final normalizedPath = customPath?.trim();
    await _executor.runCustom(
      '''
      INSERT INTO app_session (id, mobile_engine_embedded, mobile_engine_path)
      VALUES (1, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        mobile_engine_embedded = excluded.mobile_engine_embedded,
        mobile_engine_path = excluded.mobile_engine_path
      ''',
      <Object?>[
        useEmbedded ? 1 : 0,
        normalizedPath == null || normalizedPath.isEmpty
            ? null
            : normalizedPath,
      ],
    );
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

    final normalizedGame = _normalizeStoredGame(game);

    final existing = await _executor.runSelect(
      'SELECT id FROM games WHERE profile_id = ? AND pgn = ? LIMIT 1',
      <Object?>[activeProfileId, normalizedGame.pgn],
    );
    if (existing.isNotEmpty) {
      return _updateExistingGame(
        profileId: activeProfileId,
        gameId: existing.first['id'] as int,
        game: normalizedGame,
      );
    }

    final incomingFingerprint = _gameFingerprint(normalizedGame);
    final profileRows = await _executor.runSelect(
      'SELECT * FROM games WHERE profile_id = ?',
      <Object?>[activeProfileId],
    );
    for (final row in profileRows) {
      final existingGame = _mapGameRow(row);
      if (_gameFingerprint(existingGame) == incomingFingerprint) {
        return _updateExistingGame(
          profileId: activeProfileId,
          gameId: row['id'] as int,
          game: normalizedGame,
        );
      }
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
        normalizedGame.title,
        normalizedGame.pgn,
        jsonEncode(normalizedGame.headers),
        normalizedGame.result,
        normalizedGame.opening == null
            ? null
            : jsonEncode(normalizedGame.opening!.toJson()),
        normalizedGame.summary == null
            ? null
            : jsonEncode(normalizedGame.summary!.toJson()),
      ],
    );

    await _replaceMoves(gameId: gameId, moves: normalizedGame.moves);
    return gameId;
  }

  Future<int> removeDuplicateGames() async {
    await init();
    final activeProfileId = await _currentProfileId();
    if (activeProfileId == null) {
      throw StateError(
          'Ayni oyunlari temizlemek icin once profile giris yapin.');
    }

    final rows = await _executor.runSelect(
      'SELECT * FROM games WHERE profile_id = ? ORDER BY id ASC',
      <Object?>[activeProfileId],
    );
    final games = rows.map(_mapGameRow).toList(growable: false);
    final grouped = <String, List<StoredGame>>{};
    for (final game in games) {
      grouped
          .putIfAbsent(_gameFingerprint(game), () => <StoredGame>[])
          .add(game);
    }

    var removedCount = 0;
    for (final group in grouped.values) {
      if (group.length < 2) {
        continue;
      }
      final keep = _preferredDuplicateGame(group);
      for (final duplicate in group) {
        if (duplicate.id == keep.id) {
          continue;
        }
        await _executor.runDelete(
          'DELETE FROM games WHERE id = ? AND profile_id = ?',
          <Object?>[duplicate.id, activeProfileId],
        );
        removedCount++;
      }
    }

    return removedCount;
  }

  Future<int> repairGameTextEncoding() async {
    await init();
    final activeProfileId = await _currentProfileId();
    if (activeProfileId == null) {
      throw StateError('Karakter duzeltmesi icin once profile giris yapin.');
    }

    final rows = await _executor.runSelect(
      'SELECT * FROM games WHERE profile_id = ? ORDER BY id ASC',
      <Object?>[activeProfileId],
    );

    var repairedCount = 0;
    for (final row in rows) {
      final rawTitle = row['title'] as String;
      final rawPgn = row['pgn'] as String;
      final rawHeaders = Map<String, String>.from(
        jsonDecode(row['headers_json'] as String) as Map,
      );
      final rawResult = row['result'] as String?;

      final fixedPgn = repairChessText(rawPgn);
      final mergedHeaders = <String, String>{
        ...rawHeaders,
        ..._extractPgnHeaders(fixedPgn),
      };
      final fixedHeaders = repairChessHeaders(mergedHeaders);
      final fixedTitle = _resolvedGameTitle(
        fallbackTitle: repairChessText(rawTitle),
        headers: fixedHeaders,
      );
      final fixedResult = repairChessText(
        fixedHeaders['Result'] ?? rawResult ?? '',
      ).trim();
      final normalizedResult = fixedResult.isEmpty ? null : fixedResult;

      final changed = looksCorruptedChessText(rawTitle) ||
          looksCorruptedChessText(rawPgn) ||
          rawHeaders.values.any(looksCorruptedChessText) ||
          (rawResult != null && looksCorruptedChessText(rawResult)) ||
          fixedTitle != rawTitle ||
          fixedPgn != rawPgn ||
          normalizedResult != rawResult ||
          !_mapsEqual(rawHeaders, fixedHeaders);
      if (!changed) {
        continue;
      }

      await _executor.runUpdate(
        '''
        UPDATE games
        SET title = ?, pgn = ?, headers_json = ?, result = ?
        WHERE id = ? AND profile_id = ?
        ''',
        <Object?>[
          fixedTitle,
          fixedPgn,
          jsonEncode(fixedHeaders),
          normalizedResult,
          row['id'] as int,
          activeProfileId,
        ],
      );
      repairedCount++;
    }

    return repairedCount;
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

  Future<DeviceSyncBundle?> exportActiveProfileBundle() async {
    await init();
    final profile = await currentProfile();
    if (profile == null) {
      return null;
    }
    final games = await recentGames();
    final bundles = <StoredAnalysisBundle>[];
    for (final game in games) {
      final gameId = game.id;
      if (gameId == null) {
        continue;
      }
      final bundle = await loadGameBundle(gameId);
      if (bundle != null) {
        bundles.add(bundle);
      }
    }
    final memories = await _loadAllLearnedPositionMemories();
    return DeviceSyncBundle(
      exportedAt: DateTime.now().toUtc(),
      profile: profile,
      games: bundles,
      memories: memories,
    );
  }

  Future<DeviceSyncResult> importDeviceSyncBundle(
    DeviceSyncBundle bundle, {
    required String endpoint,
  }) async {
    await init();
    final activeProfile = await currentProfile();
    if (activeProfile == null) {
      throw StateError('Senkron icin once bir profile giris yapin.');
    }

    final localEmails = <String>{
      if (activeProfile.googleEmail case final value?) value.toLowerCase(),
      if (activeProfile.email case final value?) value.toLowerCase(),
    };
    final remoteEmails = <String>{
      if (bundle.profile.googleEmail case final value?) value.toLowerCase(),
      if (bundle.profile.email case final value?) value.toLowerCase(),
    };
    if (localEmails.isNotEmpty &&
        remoteEmails.isNotEmpty &&
        localEmails.intersection(remoteEmails).isEmpty) {
      throw StateError(
        'Masaustu profili farkli bir Google/e-posta hesabi ile iliskili.',
      );
    }

    await _mergeProfileMetadata(
      activeProfileId: activeProfile.id,
      localProfile: activeProfile,
      remoteProfile: bundle.profile,
    );

    var importedGames = 0;
    var updatedGames = 0;
    for (final bundleGame in bundle.games) {
      final existingId = await _existingGameIdForImport(
        profileId: activeProfile.id,
        pgn: bundleGame.game.pgn,
      );
      final gameId = await insertGame(
        bundleGame.game.copyWith(
          id: null,
          summary: bundleGame.summary ?? bundleGame.game.summary,
        ),
      );
      if (bundleGame.summary != null ||
          bundleGame.analyses.isNotEmpty ||
          bundleGame.annotations.isNotEmpty) {
        await saveAnalysisBundle(
          gameId: gameId,
          moves: bundleGame.game.moves,
          analyses: bundleGame.analyses,
          annotations: bundleGame.annotations,
          summary: bundleGame.summary ??
              bundleGame.game.summary ??
              const GameAnalysisSummary(
                summary: '',
                insights: <CoachingInsight>[],
                nextGameRules: <String>[],
                trainingFocus: <String>[],
                confidenceNote: '',
              ),
        );
      }
      await _preserveImportedCreatedAt(
        gameId: gameId,
        createdAt: bundleGame.game.createdAt,
      );
      if (existingId == null) {
        importedGames += 1;
      } else {
        updatedGames += 1;
      }
    }

    var importedMemories = 0;
    var updatedMemories = 0;
    final activeProfileId = activeProfile.id;
    for (final memory in bundle.memories) {
      final didExist = await _learnedMemoryExists(
        profileId: activeProfileId,
        fen: memory.fen,
      );
      await _upsertImportedLearnedPositionMemory(
        profileId: activeProfileId,
        memory: memory,
      );
      if (didExist) {
        updatedMemories += 1;
      } else {
        importedMemories += 1;
      }
    }

    final completedAt = DateTime.now().toUtc();
    await markSyncCompleted(completedAt);
    return DeviceSyncResult(
      endpoint: endpoint,
      importedGames: importedGames,
      updatedGames: updatedGames,
      importedMemories: importedMemories,
      updatedMemories: updatedMemories,
      profileName: bundle.profile.displayName,
      completedAt: completedAt,
    );
  }

  Future<void> _mergeProfileMetadata({
    required int activeProfileId,
    required AppProfile localProfile,
    required AppProfile remoteProfile,
  }) async {
    final username = localProfile.username.trim().isNotEmpty
        ? localProfile.username
        : remoteProfile.username;
    final displayName = localProfile.displayName.trim().isNotEmpty
        ? localProfile.displayName
        : remoteProfile.displayName;
    final authProvider =
        localProfile.isGoogleProfile || remoteProfile.isGoogleProfile
            ? 'google'
            : localProfile.authProvider;
    final googleEmail = localProfile.googleEmail?.trim().isNotEmpty == true
        ? localProfile.googleEmail!.trim()
        : remoteProfile.googleEmail?.trim();
    final email = localProfile.email?.trim().isNotEmpty == true
        ? localProfile.email!.trim()
        : remoteProfile.email?.trim();
    final puzzleScore =
        math.max(localProfile.puzzleScore, remoteProfile.puzzleScore);

    await _executor.runUpdate(
      '''
      UPDATE profiles
      SET username = ?, display_name = ?, auth_provider = ?, email = ?, google_email = ?, puzzle_score = ?
      WHERE id = ?
      ''',
      <Object?>[
        username,
        displayName,
        authProvider,
        email,
        googleEmail,
        puzzleScore,
        activeProfileId,
      ],
    );
  }

  Future<int?> _existingGameIdForImport({
    required int profileId,
    required String pgn,
  }) async {
    final rows = await _executor.runSelect(
      'SELECT id FROM games WHERE profile_id = ? AND pgn = ? LIMIT 1',
      <Object?>[profileId, pgn],
    );
    if (rows.isEmpty) {
      return null;
    }
    return rows.first['id'] as int?;
  }

  Future<void> _preserveImportedCreatedAt({
    required int gameId,
    required DateTime? createdAt,
  }) async {
    if (createdAt == null) {
      return;
    }
    await _executor.runUpdate(
      'UPDATE games SET created_at = ? WHERE id = ?',
      <Object?>[createdAt.toUtc().toIso8601String(), gameId],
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

  Future<int> _updateExistingGame({
    required int profileId,
    required int gameId,
    required StoredGame game,
  }) async {
    final normalizedGame = _normalizeStoredGame(game);
    await _executor.runUpdate(
      '''
      UPDATE games
      SET profile_id = ?, title = ?, pgn = ?, headers_json = ?, result = ?, opening_json = ?, summary_json = NULL
      WHERE id = ?
      ''',
      <Object?>[
        profileId,
        normalizedGame.title,
        normalizedGame.pgn,
        jsonEncode(normalizedGame.headers),
        normalizedGame.result,
        normalizedGame.opening == null
            ? null
            : jsonEncode(normalizedGame.opening!.toJson()),
        gameId,
      ],
    );
    await _replaceMoves(gameId: gameId, moves: normalizedGame.moves);
    return gameId;
  }

  StoredGame _normalizeStoredGame(StoredGame game) {
    final normalizedHeaders = repairChessHeaders(game.headers);
    return game.copyWith(
      title: _resolvedGameTitle(
        fallbackTitle: repairChessText(game.title),
        headers: normalizedHeaders,
      ),
      pgn: repairChessText(game.pgn),
      headers: normalizedHeaders,
      result: game.result == null ? null : repairChessText(game.result!),
    );
  }

  String _resolvedGameTitle({
    required String fallbackTitle,
    required Map<String, String> headers,
  }) {
    final white = repairChessText(headers['White'] ?? '').trim();
    final black = repairChessText(headers['Black'] ?? '').trim();
    if (white.isNotEmpty && black.isNotEmpty) {
      return '$white - $black';
    }
    return fallbackTitle;
  }

  Map<String, String> _extractPgnHeaders(String pgn) {
    final headerPattern = RegExp(
      r'^\[([^\s]+)\s+"([^"]*)"\]$',
      multiLine: true,
    );
    final headers = <String, String>{};
    for (final match in headerPattern.allMatches(pgn)) {
      final key = match.group(1);
      if (key == null || key.trim().isEmpty) {
        continue;
      }
      headers[key] = match.group(2) ?? '';
    }
    return headers;
  }

  StoredGame _preferredDuplicateGame(List<StoredGame> games) {
    final sorted = [...games]..sort((left, right) {
        final leftAnalyzed = left.summary != null ? 1 : 0;
        final rightAnalyzed = right.summary != null ? 1 : 0;
        if (leftAnalyzed != rightAnalyzed) {
          return rightAnalyzed.compareTo(leftAnalyzed);
        }
        final leftCreated =
            left.createdAt?.millisecondsSinceEpoch ?? left.id ?? 0;
        final rightCreated =
            right.createdAt?.millisecondsSinceEpoch ?? right.id ?? 0;
        return leftCreated.compareTo(rightCreated);
      });
    return sorted.first;
  }

  String _gameFingerprint(StoredGame game) {
    String normalize(String? value) {
      final collapsed =
          (value ?? '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      return collapsed;
    }

    final moveKey =
        game.moves.map((move) => move.uci.trim().toLowerCase()).join(' ');
    return [
      normalize(game.whitePlayer),
      normalize(game.blackPlayer),
      normalize(game.headers['Date']),
      normalize(game.headers['Round']),
      normalize(game.headers['Event']),
      normalize(game.headers['Site']),
      normalize(game.result),
      normalize(game.initialFen),
      moveKey,
    ].join('|');
  }

  bool _mapsEqual(Map<String, String> left, Map<String, String> right) {
    if (left.length != right.length) {
      return false;
    }
    for (final entry in left.entries) {
      if (right[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  StoredGame _mapGameRow(Map<String, Object?> row) {
    final normalizedPgn = repairChessText(row['pgn'] as String);
    final normalizedHeaders = repairChessHeaders(
      <String, String>{
        ...Map<String, String>.from(
          jsonDecode(row['headers_json'] as String) as Map,
        ),
        ..._extractPgnHeaders(normalizedPgn),
      },
    );
    return StoredGame(
      id: row['id'] as int?,
      title: _resolvedGameTitle(
        fallbackTitle: repairChessText(row['title'] as String),
        headers: normalizedHeaders,
      ),
      pgn: normalizedPgn,
      moves: const <ParsedMove>[],
      headers: normalizedHeaders,
      result: row['result'] == null
          ? null
          : repairChessText(row['result'] as String),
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

  Future<void> saveLearnedPositionMemories(
    List<LearnedPositionMemory> memories,
  ) async {
    if (memories.isEmpty) {
      return;
    }
    final profileId = await _currentProfileId();
    if (profileId == null) {
      return;
    }
    for (final memory in memories) {
      await _executor.runInsert(
        '''
        INSERT INTO learned_position_memory (
          profile_id, fen, phase, best_move, score_cp, source, note, hit_count, last_seen_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(profile_id, fen) DO UPDATE SET
          phase = excluded.phase,
          best_move = excluded.best_move,
          score_cp = excluded.score_cp,
          source = excluded.source,
          note = COALESCE(excluded.note, learned_position_memory.note),
          hit_count = learned_position_memory.hit_count + 1,
          last_seen_at = excluded.last_seen_at
        ''',
        <Object?>[
          profileId,
          memory.fen,
          memory.phase.name,
          memory.bestMove,
          memory.scoreCp,
          memory.source,
          memory.note,
          memory.hitCount,
          memory.lastSeenAt.toIso8601String(),
        ],
      );
    }
  }

  Future<LearnedPositionMemory?> loadLearnedPositionMemory(String fen) async {
    final profileId = await _currentProfileId();
    if (profileId == null) {
      return null;
    }
    final rows = await _executor.runSelect(
      '''
      SELECT fen, phase, best_move, score_cp, source, note, hit_count, last_seen_at
      FROM learned_position_memory
      WHERE profile_id = ? AND fen = ?
      LIMIT 1
      ''',
      <Object?>[profileId, fen],
    );
    if (rows.isEmpty) {
      return null;
    }
    final row = rows.first;
    return LearnedPositionMemory(
      fen: row['fen'] as String,
      phase: GamePhase.values.byName(row['phase'] as String),
      bestMove: row['best_move'] as String,
      scoreCp: (row['score_cp'] as int?) ?? 0,
      source: row['source'] as String? ?? 'memory',
      note: row['note'] as String?,
      hitCount: (row['hit_count'] as int?) ?? 1,
      lastSeenAt: DateTime.tryParse(row['last_seen_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Future<List<LearnedPositionMemory>> _loadAllLearnedPositionMemories() async {
    final profileId = await _currentProfileId();
    if (profileId == null) {
      return const <LearnedPositionMemory>[];
    }
    final rows = await _executor.runSelect(
      '''
      SELECT fen, phase, best_move, score_cp, source, note, hit_count, last_seen_at
      FROM learned_position_memory
      WHERE profile_id = ?
      ORDER BY last_seen_at DESC
      ''',
      <Object?>[profileId],
    );
    return rows
        .map(
          (row) => LearnedPositionMemory(
            fen: row['fen'] as String,
            phase: GamePhase.values.byName(row['phase'] as String),
            bestMove: row['best_move'] as String,
            scoreCp: (row['score_cp'] as int?) ?? 0,
            source: row['source'] as String? ?? 'memory',
            note: row['note'] as String?,
            hitCount: (row['hit_count'] as int?) ?? 1,
            lastSeenAt:
                DateTime.tryParse(row['last_seen_at'] as String? ?? '') ??
                    DateTime.now().toUtc(),
          ),
        )
        .toList(growable: false);
  }

  Future<bool> _learnedMemoryExists({
    required int profileId,
    required String fen,
  }) async {
    final rows = await _executor.runSelect(
      '''
      SELECT 1
      FROM learned_position_memory
      WHERE profile_id = ? AND fen = ?
      LIMIT 1
      ''',
      <Object?>[profileId, fen],
    );
    return rows.isNotEmpty;
  }

  Future<void> _upsertImportedLearnedPositionMemory({
    required int profileId,
    required LearnedPositionMemory memory,
  }) async {
    await _executor.runInsert(
      '''
      INSERT INTO learned_position_memory (
        profile_id, fen, phase, best_move, score_cp, source, note, hit_count, last_seen_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(profile_id, fen) DO UPDATE SET
        phase = excluded.phase,
        best_move = excluded.best_move,
        score_cp = excluded.score_cp,
        source = excluded.source,
        note = COALESCE(excluded.note, learned_position_memory.note),
        hit_count = learned_position_memory.hit_count + excluded.hit_count,
        last_seen_at = CASE
          WHEN learned_position_memory.last_seen_at > excluded.last_seen_at
            THEN learned_position_memory.last_seen_at
          ELSE excluded.last_seen_at
        END
      ''',
      <Object?>[
        profileId,
        memory.fen,
        memory.phase.name,
        memory.bestMove,
        memory.scoreCp,
        memory.source,
        memory.note,
        memory.hitCount,
        memory.lastSeenAt.toIso8601String(),
      ],
    );
  }

  Future<void> saveTrainingKnowledgeEntries(
    List<TrainingKnowledgeEntry> entries,
  ) async {
    if (entries.isEmpty) {
      return;
    }
    final profileId = await _currentProfileId();
    if (profileId == null) {
      return;
    }
    for (final entry in entries) {
      await _executor.runInsert(
        '''
        INSERT INTO training_knowledge_memory (
          profile_id, source_id, scope, bucket_key, bucket_label, title, relative_path,
          phase, themes_json, summary, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(profile_id, source_id) DO UPDATE SET
          scope = excluded.scope,
          bucket_key = excluded.bucket_key,
          bucket_label = excluded.bucket_label,
          title = excluded.title,
          relative_path = excluded.relative_path,
          phase = excluded.phase,
          themes_json = excluded.themes_json,
          summary = excluded.summary,
          updated_at = excluded.updated_at
        ''',
        <Object?>[
          profileId,
          entry.sourceId,
          entry.scope,
          entry.bucketKey,
          entry.bucketLabel,
          entry.title,
          entry.relativePath,
          entry.phase.name,
          jsonEncode(entry.themes),
          entry.summary,
          entry.updatedAt.toIso8601String(),
        ],
      );
    }
  }

  Future<List<TrainingKnowledgeEntry>> loadTrainingKnowledgeEntries({
    required GamePhase phase,
    List<String> preferredThemes = const <String>[],
    int limit = 3,
  }) async {
    final profileId = await _currentProfileId();
    if (profileId == null) {
      return const <TrainingKnowledgeEntry>[];
    }
    final rows = await _executor.runSelect(
      '''
      SELECT source_id, scope, bucket_key, bucket_label, title, relative_path,
             phase, themes_json, summary, updated_at
      FROM training_knowledge_memory
      WHERE profile_id = ?
      ''',
      <Object?>[profileId],
    );
    final entries = rows
        .map(
          (row) => TrainingKnowledgeEntry(
            sourceId: row['source_id'] as String,
            scope: row['scope'] as String? ?? 'shared',
            bucketKey: row['bucket_key'] as String? ?? '',
            bucketLabel: row['bucket_label'] as String? ?? '',
            title: row['title'] as String? ?? 'Kaynak',
            relativePath: row['relative_path'] as String? ?? '',
            phase: GamePhase.values.byName(row['phase'] as String),
            themes: List<String>.from(
              jsonDecode(row['themes_json'] as String? ?? '[]') as List,
            ),
            summary: row['summary'] as String? ?? '',
            updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
                DateTime.now().toUtc(),
          ),
        )
        .toList(growable: false);

    final normalizedThemes = preferredThemes.map((tag) => tag.trim()).toSet();
    final ranked = [...entries]..sort((a, b) {
        final aPhase = a.phase == phase ? 1 : 0;
        final bPhase = b.phase == phase ? 1 : 0;
        if (aPhase != bPhase) {
          return bPhase.compareTo(aPhase);
        }
        final aThemeHits = a.themes.where(normalizedThemes.contains).length;
        final bThemeHits = b.themes.where(normalizedThemes.contains).length;
        if (aThemeHits != bThemeHits) {
          return bThemeHits.compareTo(aThemeHits);
        }
        return b.updatedAt.compareTo(a.updatedAt);
      });
    return ranked.take(limit).toList(growable: false);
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
