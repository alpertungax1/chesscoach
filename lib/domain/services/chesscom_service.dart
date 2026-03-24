import 'dart:convert';
import 'dart:io';

class ChessComService {
  const ChessComService();
  static DateTime _nextAllowedRequestAt =
      DateTime.fromMillisecondsSinceEpoch(0);

  Future<List<String>> fetchUserPgns({
    required String username,
    required int maxGames,
  }) async {
    final response = await fetchUserGames(
      username: username,
      maxGames: maxGames,
    );
    return response.pgns;
  }

  Future<ChessComUserGamesResponse> fetchUserGames({
    required String username,
    required int maxGames,
    int? sinceMs,
  }) async {
    final trimmedUsername = username.trim();
    if (trimmedUsername.isEmpty) {
      throw const ChessComImportException(
        'Chess.com kullanici adi bos olamaz.',
      );
    }
    if (maxGames <= 0) {
      throw const ChessComImportException(
        'Iceri aktarma icin oyun adedi 1 veya daha buyuk olmali.',
      );
    }

    final client = HttpClient();
    try {
      final archiveUri = Uri.https(
        'api.chess.com',
        '/pub/player/$trimmedUsername/games/archives',
      );
      final archiveResponse = await _getJson(client, archiveUri);
      final archives =
          List<String>.from(archiveResponse['archives'] as List? ?? const []);

      if (archives.isEmpty) {
        throw ChessComImportException(
          '`$trimmedUsername` icin Chess.com arsivi bulunamadi.',
        );
      }

      final pgns = <String>[];
      int? newestGameAtMs;
      for (final archiveUrl in archives.reversed) {
        if (pgns.length >= maxGames) {
          break;
        }

        final gamesResponse = await _getJson(client, Uri.parse(archiveUrl));
        final games = List<Map<String, dynamic>>.from(
            gamesResponse['games'] as List? ?? []);
        for (final game in games.reversed) {
          final gameAtMs = _extractGameTimeMs(game);
          if (sinceMs != null &&
              gameAtMs != null &&
              gameAtMs <= sinceMs) {
            continue;
          }
          final pgn = game['pgn'] as String?;
          if (pgn == null || pgn.trim().isEmpty) {
            continue;
          }
          pgns.add(pgn);
          if (gameAtMs != null) {
            if (newestGameAtMs == null || gameAtMs > newestGameAtMs) {
              newestGameAtMs = gameAtMs;
            }
          }
          if (pgns.length >= maxGames) {
            break;
          }
        }
      }

      if (pgns.isEmpty) {
        if (sinceMs != null) {
          return const ChessComUserGamesResponse(
            pgns: <String>[],
            newestGameAtMs: null,
          );
        }
        throw ChessComImportException(
          '`$trimmedUsername` icin PGN iceren oyun bulunamadi.',
        );
      }

      return ChessComUserGamesResponse(
        pgns: pgns,
        newestGameAtMs: newestGameAtMs,
      );
    } on SocketException {
      throw const ChessComImportException(
        'Chess.com baglantisi kurulurken ag hatasi olustu.',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _getJson(HttpClient client, Uri uri) async {
    HttpClientResponse? response;
    String body = '';
    ChessComImportException? retryError;

    for (var attempt = 0; attempt < 3; attempt++) {
      await _waitForRateWindow();
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'chesscoach/0.1 desktop import',
      );
      response = await request.close();
      body = await response.transform(utf8.decoder).join();

      if (response.statusCode == 429 || response.statusCode == 503) {
        final wait = _retryAfter(response) ?? const Duration(seconds: 30);
        _markRateLimited(wait);
        retryError = ChessComImportException(
          'Chess.com gecici olarak yogun. Yaklasik ${wait.inSeconds} saniye sonra tekrar deneyin.',
        );
        if (attempt < 2) {
          continue;
        }
      }
      break;
    }

    if (response == null) {
      throw const ChessComImportException(
        'Chess.com yaniti alinamadi. Lutfen tekrar deneyin.',
      );
    }

    if (response.statusCode == 404) {
      throw ChessComImportException(
        'Chess.com uzerinde kullanici veya arsiv bulunamadi.',
      );
    }
    if (response.statusCode != 200) {
      throw retryError ??
          ChessComImportException(
            'Chess.com istegi basarisiz oldu. Kod: ${response.statusCode}',
          );
    }

    final json = jsonDecode(body);
    if (json is Map<String, dynamic>) {
      return json;
    }
    throw const ChessComImportException(
      'Chess.com yaniti beklenen JSON biciminde degil.',
    );
  }

  int? _extractGameTimeMs(Map<String, dynamic> game) {
    final endTime = game['end_time'];
    if (endTime is int && endTime > 0) {
      return endTime * 1000;
    }
    final startTime = game['start_time'];
    if (startTime is int && startTime > 0) {
      return startTime * 1000;
    }
    final utcDate = (game['utc_date'] as String?)?.trim();
    final utcTime = (game['utc_time'] as String?)?.trim();
    if (utcDate != null &&
        utcDate.isNotEmpty &&
        utcTime != null &&
        utcTime.isNotEmpty) {
      final parsed = DateTime.tryParse('${utcDate}T${utcTime}Z');
      if (parsed != null) {
        return parsed.millisecondsSinceEpoch;
      }
    }
    return null;
  }

  Duration? _retryAfter(HttpClientResponse response) {
    final value = response.headers.value('retry-after');
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final seconds = int.tryParse(value.trim());
    if (seconds == null || seconds <= 0) {
      return null;
    }
    return Duration(seconds: seconds);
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
    final floorWait = wait < const Duration(seconds: 30)
        ? const Duration(seconds: 30)
        : wait;
    final candidate = DateTime.now().add(floorWait);
    if (candidate.isAfter(_nextAllowedRequestAt)) {
      _nextAllowedRequestAt = candidate;
    }
  }
}

class ChessComImportException implements Exception {
  const ChessComImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ChessComUserGamesResponse {
  const ChessComUserGamesResponse({
    required this.pgns,
    required this.newestGameAtMs,
  });

  final List<String> pgns;
  final int? newestGameAtMs;
}
