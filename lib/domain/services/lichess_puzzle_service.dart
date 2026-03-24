import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/pgn_service.dart';

class LichessPuzzleService {
  const LichessPuzzleService(this._pgnImportService);

  static DateTime _nextAllowedRequestAt =
      DateTime.fromMillisecondsSinceEpoch(0);
  static Future<void> _serialQueue = Future<void>.value();
  final PgnImportService _pgnImportService;

  static const List<LichessPuzzleThemeGroup> supportedThemeGroups =
      <LichessPuzzleThemeGroup>[
    LichessPuzzleThemeGroup(
      key: 'recommended',
      label: 'Onerilen',
      themes: <LichessPuzzleTheme>[
        LichessPuzzleTheme(key: 'mix', label: 'Karisik'),
      ],
    ),
    LichessPuzzleThemeGroup(
      key: 'phases',
      label: 'Asamalar',
      themes: <LichessPuzzleTheme>[
        LichessPuzzleTheme(key: 'opening', label: 'Acilis'),
        LichessPuzzleTheme(key: 'middlegame', label: 'Orta oyun'),
        LichessPuzzleTheme(key: 'endgame', label: 'Oyun sonu'),
        LichessPuzzleTheme(key: 'rookEndgame', label: 'Kale oyun sonu'),
        LichessPuzzleTheme(key: 'bishopEndgame', label: 'Fil oyun sonu'),
        LichessPuzzleTheme(key: 'pawnEndgame', label: 'Piyon oyun sonu'),
        LichessPuzzleTheme(key: 'knightEndgame', label: 'At oyun sonu'),
        LichessPuzzleTheme(key: 'queenEndgame', label: 'Vezir oyun sonu'),
        LichessPuzzleTheme(key: 'queenRookEndgame', label: 'Vezir + kale'),
      ],
    ),
    LichessPuzzleThemeGroup(
      key: 'motifs',
      label: 'Motifler',
      themes: <LichessPuzzleTheme>[
        LichessPuzzleTheme(key: 'advancedPawn', label: 'Ileri piyon'),
        LichessPuzzleTheme(key: 'attackingF2F7', label: 'f2/f7 saldirisi'),
        LichessPuzzleTheme(key: 'capturingDefender', label: 'Savunucuyu al'),
        LichessPuzzleTheme(key: 'discoveredAttack', label: 'Kesif saldiri'),
        LichessPuzzleTheme(key: 'doubleCheck', label: 'Cifte sah'),
        LichessPuzzleTheme(key: 'exposedKing', label: 'Acikta sah'),
        LichessPuzzleTheme(key: 'fork', label: 'Catal'),
        LichessPuzzleTheme(key: 'hangingPiece', label: 'Bosta tas'),
        LichessPuzzleTheme(key: 'kingsideAttack', label: 'Sah kanadi saldiri'),
        LichessPuzzleTheme(key: 'pin', label: 'Acmaz'),
        LichessPuzzleTheme(
          key: 'queensideAttack',
          label: 'Vezir kanadi saldiri',
        ),
        LichessPuzzleTheme(key: 'sacrifice', label: 'Feda'),
        LichessPuzzleTheme(key: 'skewer', label: 'Sis'),
        LichessPuzzleTheme(key: 'trappedPiece', label: 'Sikisan tas'),
      ],
    ),
    LichessPuzzleThemeGroup(
      key: 'advanced',
      label: 'Ileri',
      themes: <LichessPuzzleTheme>[
        LichessPuzzleTheme(key: 'attraction', label: 'Cekme'),
        LichessPuzzleTheme(key: 'clearance', label: 'Hat acma'),
        LichessPuzzleTheme(key: 'collinearMove', label: 'Koliner hamle'),
        LichessPuzzleTheme(key: 'discoveredCheck', label: 'Kesif sah'),
        LichessPuzzleTheme(key: 'defensiveMove', label: 'Savunma hamlesi'),
        LichessPuzzleTheme(key: 'deflection', label: 'Sasirtma'),
        LichessPuzzleTheme(key: 'interference', label: 'Araya girme'),
        LichessPuzzleTheme(key: 'intermezzo', label: 'Ara hamle'),
        LichessPuzzleTheme(key: 'quietMove', label: 'Sessiz hamle'),
        LichessPuzzleTheme(key: 'xRayAttack', label: 'Rontgen saldiri'),
        LichessPuzzleTheme(key: 'zugzwang', label: 'Zugzwang'),
      ],
    ),
    LichessPuzzleThemeGroup(
      key: 'mates',
      label: 'Matlar',
      themes: <LichessPuzzleTheme>[
        LichessPuzzleTheme(key: 'mate', label: 'Mat'),
        LichessPuzzleTheme(key: 'mateIn1', label: 'Tek hamlede mat'),
        LichessPuzzleTheme(key: 'mateIn2', label: 'Iki hamlede mat'),
        LichessPuzzleTheme(key: 'mateIn3', label: 'Uc hamlede mat'),
        LichessPuzzleTheme(key: 'mateIn4', label: 'Dort hamlede mat'),
        LichessPuzzleTheme(key: 'mateIn5', label: 'Bes hamlede mat'),
      ],
    ),
    LichessPuzzleThemeGroup(
      key: 'mateThemes',
      label: 'Mat temalari',
      themes: <LichessPuzzleTheme>[
        LichessPuzzleTheme(key: 'anastasiaMate', label: 'Anastasia mati'),
        LichessPuzzleTheme(key: 'arabianMate', label: 'Arap mati'),
        LichessPuzzleTheme(key: 'backRankMate', label: 'Arka sira mati'),
        LichessPuzzleTheme(key: 'balestraMate', label: 'Balestra mati'),
        LichessPuzzleTheme(key: 'blindSwineMate', label: 'Blind swine mati'),
        LichessPuzzleTheme(key: 'bodenMate', label: 'Boden mati'),
        LichessPuzzleTheme(key: 'cornerMate', label: 'Kose mati'),
        LichessPuzzleTheme(key: 'doubleBishopMate', label: 'Cift fil mati'),
        LichessPuzzleTheme(key: 'dovetailMate', label: 'Kuyruklu mat'),
        LichessPuzzleTheme(key: 'epauletteMate', label: 'Epaulette mati'),
        LichessPuzzleTheme(key: 'hookMate', label: 'Kanca mati'),
        LichessPuzzleTheme(key: 'killBoxMate', label: 'Kill box mati'),
        LichessPuzzleTheme(key: 'pillsburysMate', label: 'Pillsbury mati'),
        LichessPuzzleTheme(key: 'morphysMate', label: 'Morphy mati'),
        LichessPuzzleTheme(key: 'operaMate', label: 'Opera mati'),
        LichessPuzzleTheme(
          key: 'swallowstailMate',
          label: 'Kirlangic kuyrugu mati',
        ),
        LichessPuzzleTheme(key: 'triangleMate', label: 'Ucgen mat'),
        LichessPuzzleTheme(key: 'vukovicMate', label: 'Vukovic mati'),
        LichessPuzzleTheme(key: 'smotheredMate', label: 'Bogma mati'),
      ],
    ),
    LichessPuzzleThemeGroup(
      key: 'specialMoves',
      label: 'Ozel hamleler',
      themes: <LichessPuzzleTheme>[
        LichessPuzzleTheme(key: 'castling', label: 'Rok'),
        LichessPuzzleTheme(key: 'enPassant', label: 'Gecerken alma'),
        LichessPuzzleTheme(key: 'promotion', label: 'Terfi'),
        LichessPuzzleTheme(key: 'underPromotion', label: 'Dusuk terfi'),
      ],
    ),
    LichessPuzzleThemeGroup(
      key: 'goals',
      label: 'Hedef',
      themes: <LichessPuzzleTheme>[
        LichessPuzzleTheme(key: 'equality', label: 'Esitlik'),
        LichessPuzzleTheme(key: 'advantage', label: 'Avantaj'),
        LichessPuzzleTheme(key: 'crushing', label: 'Ezici ustunluk'),
      ],
    ),
    LichessPuzzleThemeGroup(
      key: 'lengths',
      label: 'Uzunluk',
      themes: <LichessPuzzleTheme>[
        LichessPuzzleTheme(key: 'oneMove', label: 'Tek hamle puzzle'),
        LichessPuzzleTheme(key: 'short', label: 'Kisa puzzle'),
        LichessPuzzleTheme(key: 'long', label: 'Uzun puzzle'),
        LichessPuzzleTheme(key: 'veryLong', label: 'Cok uzun puzzle'),
      ],
    ),
    LichessPuzzleThemeGroup(
      key: 'origin',
      label: 'Kaynak',
      themes: <LichessPuzzleTheme>[
        LichessPuzzleTheme(key: 'master', label: 'Usta oyunlari'),
        LichessPuzzleTheme(key: 'masterVsMaster', label: 'Usta vs usta'),
        LichessPuzzleTheme(key: 'superGM', label: 'Super GM'),
      ],
    ),
  ];

  static final List<LichessPuzzleTheme> supportedThemes =
      supportedThemeGroups.expand((group) => group.themes).toList();

  Future<LichessPuzzleItem?> fetchNext({
    String theme = 'mix',
  }) {
    final normalizedTheme = theme.trim().isEmpty ? 'mix' : theme.trim();
    final completer = Completer<LichessPuzzleItem?>();
    _serialQueue = _serialQueue.then((_) async {
      try {
        final result = await _fetchRemote(normalizedTheme);
        completer.complete(result);
      } catch (_) {
        completer.complete(null);
      }
    });
    return completer.future;
  }

  Future<LichessPuzzleItem?> _fetchRemote(String theme) async {
    await _waitForRateWindow();
    final client = HttpClient();
    try {
      final uri = Uri.https(
        'lichess.org',
        '/api/puzzle/next',
        <String, String>{if (theme != 'mix') 'angle': theme},
      );
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'chesscoach/0.1 lichess-puzzle',
      );
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      _updateRateWindowFromHeaders(response);
      if (response.statusCode == 429) {
        _markRateLimited(const Duration(minutes: 1));
        return null;
      }
      if (response.statusCode != 200) {
        return null;
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final puzzle = Map<String, dynamic>.from(
        decoded['puzzle'] as Map? ?? const <String, dynamic>{},
      );
      final game = Map<String, dynamic>.from(
        decoded['game'] as Map? ?? const <String, dynamic>{},
      );
      final initialPly = puzzle['initialPly'] as int? ?? 0;
      final solution = List<String>.from(
        puzzle['solution'] as List? ?? const <String>[],
      );
      if (solution.isEmpty) {
        return null;
      }
      final gamePgn = game['pgn'] as String? ?? '';
      final startFen = _fenFromGamePgn(gamePgn, initialPly);
      if (startFen.trim().isEmpty) {
        return null;
      }

      final players = List<Map<String, dynamic>>.from(
        game['players'] as List? ?? const <Map<String, dynamic>>[],
      );
      final playersLabel = players
          .map((p) => p['name'] as String? ?? '-')
          .where((name) => name.trim().isNotEmpty)
          .join(' - ');

      return LichessPuzzleItem(
        id: puzzle['id'] as String? ?? '',
        fen: startFen,
        initialPly: initialPly,
        rating: puzzle['rating'] as int? ?? 0,
        plays: puzzle['plays'] as int? ?? 0,
        solution: solution,
        themes:
            List<String>.from(puzzle['themes'] as List? ?? const <String>[]),
        perf:
            (Map<String, dynamic>.from(game['perf'] as Map? ?? const {})['name']
                    as String?) ??
                '-',
        playersLabel: playersLabel.isEmpty ? '-' : playersLabel,
        pgn: gamePgn,
      );
    } on SocketException {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  String _fenFromGamePgn(String pgn, int initialPly) {
    if (pgn.trim().isEmpty) {
      return kStartFen;
    }
    try {
      final parsed = _pgnImportService.importSingleGame(pgn);
      if (parsed.moves.isEmpty) {
        return parsed.headers['FEN']?.trim() ?? kStartFen;
      }
      for (final move in parsed.moves) {
        if (move.ply == initialPly + 1) {
          return move.fenBefore;
        }
      }
      return parsed.moves.last.fenAfter;
    } catch (_) {
      return kStartFen;
    }
  }

  Future<void> _waitForRateWindow() async {
    final now = DateTime.now();
    if (!now.isBefore(_nextAllowedRequestAt)) {
      return;
    }
    final wait = _nextAllowedRequestAt.difference(now);
    if (wait.inMilliseconds > 0) {
      await Future<void>.delayed(wait);
    }
  }

  void _markRateLimited(Duration wait) {
    final candidate = DateTime.now().add(wait);
    if (candidate.isAfter(_nextAllowedRequestAt)) {
      _nextAllowedRequestAt = candidate;
    }
  }

  void _updateRateWindowFromHeaders(HttpClientResponse response) {
    final remainingRaw = response.headers.value('x-ratelimit-remaining');
    final resetRaw = response.headers.value('x-ratelimit-reset');
    final remaining = int.tryParse((remainingRaw ?? '').trim());
    final resetSeconds = int.tryParse((resetRaw ?? '').trim());
    if (remaining != null && remaining <= 0) {
      _markRateLimited(
        Duration(
            seconds:
                (resetSeconds != null && resetSeconds > 0) ? resetSeconds : 60),
      );
    }
  }
}
