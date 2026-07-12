import 'dart:convert';
import 'dart:io';

import 'package:chesscoach/domain/models/analysis_models.dart';

class LichessService {
  const LichessService();
  static DateTime _nextAllowedRequestAt =
      DateTime.fromMillisecondsSinceEpoch(0);

  Future<List<LichessTopPlayer>> fetchTopPlayers({
    required String perfType,
    int limit = 20,
  }) async {
    final client = HttpClient();
    try {
      final uri = Uri.https(
        'lichess.org',
        '/api/player/top/$limit/$perfType',
      );

      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'chesscoach/0.1 gm puzzle source',
      );
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();

      if (response.statusCode != 200) {
        throw LichessImportException(
          'Lichess top oyuncu istegi basarisiz oldu. Kod: ${response.statusCode}',
        );
      }

      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) {
        return const <LichessTopPlayer>[];
      }

      final users = json['users'];
      if (users is! List) {
        return const <LichessTopPlayer>[];
      }

      return users
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .map((item) {
            final perfs =
                Map<String, dynamic>.from(item['perfs'] as Map? ?? const {});
            final perf = Map<String, dynamic>.from(
              perfs[perfType] as Map? ?? const {},
            );
            return LichessTopPlayer(
              username: item['username'] as String? ?? '',
              title: item['title'] as String?,
              rating: perf['rating'] as int? ?? 0,
            );
          })
          .where((player) => player.username.trim().isNotEmpty)
          .toList(growable: false);
    } on SocketException {
      throw const LichessImportException(
        'Lichess baglantisi kurulurken ag hatasi olustu.',
      );
    } finally {
      client.close(force: true);
    }
  }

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

  Future<LichessUserGamesResponse> fetchUserGames({
    required String username,
    required int maxGames,
    int? sinceMs,
    int? untilMs,
  }) async {
    final trimmedUsername = username.trim();
    if (trimmedUsername.isEmpty) {
      throw const LichessImportException('Lichess kullanici adi bos olamaz.');
    }
    if (maxGames <= 0) {
      throw const LichessImportException(
        'Iceri aktarma icin oyun adedi 1 veya daha buyuk olmali.',
      );
    }

    final client = HttpClient();
    try {
      final uri = Uri.https(
        'lichess.org',
        '/api/games/user/$trimmedUsername',
        <String, String>{
          'max': '$maxGames',
          'moves': 'true',
          'opening': 'true',
          'pgnInJson': 'true',
          'clocks': 'false',
          'evals': 'false',
          if (sinceMs != null && sinceMs > 0) 'since': '$sinceMs',
          if (untilMs != null && untilMs > 0) 'until': '$untilMs',
        },
      );

      HttpClientResponse? response;
      String body = '';
      LichessImportException? retryError;

      for (var attempt = 0; attempt < 3; attempt++) {
        await _waitForRateWindow();
        final request = await client.getUrl(uri);
        request.headers.set(
          HttpHeaders.acceptHeader,
          'application/x-ndjson',
        );
        request.headers.set(
          HttpHeaders.userAgentHeader,
          'chesscoach/0.1 desktop import',
        );
        response = await request.close();
        body = await response.transform(utf8.decoder).join();

        if (response.statusCode == 429) {
          final wait = _retryAfter(response) ?? const Duration(minutes: 1);
          _markRateLimited(wait);
          retryError = LichessImportException(
            'Lichess gecici olarak cok fazla istek algiladi. Yaklasik ${wait.inSeconds} saniye sonra tekrar deneyin.',
          );
          if (attempt < 2) {
            continue;
          }
          throw retryError;
        }
        break;
      }

      if (response == null) {
        throw const LichessImportException(
          'Lichess yaniti alinamadi. Lutfen tekrar deneyin.',
        );
      }
      if (response.statusCode == 404) {
        throw LichessImportException(
          '`$trimmedUsername` icin Lichess kullanicisi bulunamadi.',
        );
      }
      if (response.statusCode != 200) {
        throw retryError ??
            LichessImportException(
              'Lichess istegi basarisiz oldu. Kod: ${response.statusCode}',
            );
      }

      final pgns = <String>[];
      int? newestCreatedAtMs;
      for (final rawLine in const LineSplitter().convert(body)) {
        final line = rawLine.trim();
        if (line.isEmpty) {
          continue;
        }
        final json = jsonDecode(line);
        if (json is Map<String, dynamic>) {
          final pgn = json['pgn'] as String?;
          if (pgn != null && pgn.trim().isNotEmpty) {
            pgns.add(pgn);
          }
          final createdAt = json['createdAt'];
          if (createdAt is int) {
            if (newestCreatedAtMs == null || createdAt > newestCreatedAtMs) {
              newestCreatedAtMs = createdAt;
            }
          }
        }
      }

      if (pgns.isEmpty) {
        // Cursor/smart sync with sinceMs: empty means "no new games", not an error.
        if (sinceMs != null && sinceMs > 0) {
          return LichessUserGamesResponse(
            pgns: const <String>[],
            newestCreatedAtMs: newestCreatedAtMs,
          );
        }
        throw LichessImportException(
          '`$trimmedUsername` icin uygun oyun bulunamadi.',
        );
      }

      return LichessUserGamesResponse(
        pgns: pgns,
        newestCreatedAtMs: newestCreatedAtMs,
      );
    } on SocketException {
      throw const LichessImportException(
        'Lichess baglantisi kurulurken ag hatasi olustu.',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<LichessProgressSnapshot?> fetchProgressSnapshot({
    required String username,
  }) async {
    final trimmedUsername = username.trim();
    if (trimmedUsername.isEmpty) {
      return null;
    }
    final client = HttpClient();
    try {
      final userJson = await _getJson(
        client,
        Uri.https('lichess.org', '/api/user/$trimmedUsername'),
      );
      final historyJson = await _getJson(
        client,
        Uri.https('lichess.org', '/api/user/$trimmedUsername/rating-history'),
      );
      if (userJson == null || historyJson == null) {
        return null;
      }
      if (historyJson is! List) {
        return null;
      }

      final perfs =
          Map<String, dynamic>.from(userJson['perfs'] as Map? ?? const {});
      final totalGames = (Map<String, dynamic>.from(
            userJson['count'] as Map? ?? const {},
          )['all'] as int?) ??
          0;
      final series = <LichessRatingSeries>[];
      final historyEntries = List<dynamic>.from(historyJson);
      final supported = <String, String>{
        'rapid': 'Rapid',
        'blitz': 'Blitz',
        'classical': 'Classical',
      };

      for (final perf in supported.entries) {
        final points = <LichessRatingPoint>[];
        final history = historyEntries
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .firstWhere(
              (item) =>
                  (item['name'] as String? ?? '').toLowerCase() == perf.key,
              orElse: () => const <String, dynamic>{},
            );
        final rawPoints = List<dynamic>.from(
          history['points'] as List? ?? const <dynamic>[],
        );
        for (final point in rawPoints) {
          if (point is! List || point.length < 4) {
            continue;
          }
          final year = point[0] is int ? point[0] as int : null;
          final month = point[1] is int ? point[1] as int : null;
          final day = point[2] is int ? point[2] as int : null;
          final rating = point[3] is int ? point[3] as int : null;
          if (year == null || month == null || day == null || rating == null) {
            continue;
          }
          points.add(
            LichessRatingPoint(
              timestamp: DateTime(year, month + 1, day),
              rating: rating,
            ),
          );
        }
        if (points.isEmpty) {
          continue;
        }

        points.sort((a, b) => a.timestamp.compareTo(b.timestamp));
        final perfJson = Map<String, dynamic>.from(
          perfs[perf.key] as Map? ?? const {},
        );
        final latestRating = (perfJson['rating'] as int?) ?? points.last.rating;
        final games = (perfJson['games'] as int?) ?? 0;
        series.add(
          LichessRatingSeries(
            perfKey: perf.key,
            label: perf.value,
            latestRating: latestRating,
            delta30d: _deltaLast30Days(points),
            games: games,
            points: points,
          ),
        );
      }

      if (series.isEmpty) {
        return null;
      }
      series.sort((a, b) => b.games.compareTo(a.games));
      final dominant = series.first;
      final trendText = dominant.delta30d > 0
          ? '+${dominant.delta30d}'
          : '${dominant.delta30d}';
      return LichessProgressSnapshot(
        username: trimmedUsername,
        totalGames: totalGames,
        series: series,
        headline:
            'Lichess ${dominant.label} ritmi $trendText puan (30 gun). Yerel analiz metrikleriyle birlikte takip edin.',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<dynamic> _getJson(HttpClient client, Uri uri) async {
    HttpClientResponse? response;
    String body = '';
    for (var attempt = 0; attempt < 3; attempt++) {
      await _waitForRateWindow();
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'chesscoach/0.1 lichess profile',
      );
      response = await request.close();
      body = await response.transform(utf8.decoder).join();
      if (response.statusCode == 429) {
        _markRateLimited(const Duration(minutes: 1));
        if (attempt < 2) {
          continue;
        }
      }
      break;
    }
    if (response == null || response.statusCode != 200) {
      return null;
    }
    return jsonDecode(body);
  }

  int _deltaLast30Days(List<LichessRatingPoint> points) {
    if (points.length < 2) {
      return 0;
    }
    final latest = points.last;
    final cutoff = latest.timestamp.subtract(const Duration(days: 30));
    var baseline = points.first;
    for (final point in points) {
      if (!point.timestamp.isAfter(cutoff)) {
        baseline = point;
      }
    }
    return latest.rating - baseline.rating;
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
    final floorWait =
        wait < const Duration(minutes: 1) ? const Duration(minutes: 1) : wait;
    final candidate = DateTime.now().add(floorWait);
    if (candidate.isAfter(_nextAllowedRequestAt)) {
      _nextAllowedRequestAt = candidate;
    }
  }
}

class LichessImportException implements Exception {
  const LichessImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class LichessTopPlayer {
  const LichessTopPlayer({
    required this.username,
    required this.title,
    required this.rating,
  });

  final String username;
  final String? title;
  final int rating;
}

class LichessUserGamesResponse {
  const LichessUserGamesResponse({
    required this.pgns,
    required this.newestCreatedAtMs,
  });

  final List<String> pgns;
  final int? newestCreatedAtMs;
}
