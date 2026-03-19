import 'dart:convert';
import 'dart:io';

class LichessService {
  const LichessService();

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
        },
      );

      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/x-ndjson');
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'chesscoach/0.1 desktop import',
      );
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();

      if (response.statusCode == 429) {
        throw const LichessImportException(
          'Lichess gecici olarak cok fazla istek algiladi. Lutfen 1 dakika bekleyip tekrar deneyin.',
        );
      }
      if (response.statusCode == 404) {
        throw LichessImportException(
          '`$trimmedUsername` icin Lichess kullanicisi bulunamadi.',
        );
      }
      if (response.statusCode != 200) {
        throw LichessImportException(
          'Lichess istegi basarisiz oldu. Kod: ${response.statusCode}',
        );
      }

      final pgns = <String>[];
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
        }
      }

      if (pgns.isEmpty) {
        throw LichessImportException(
          '`$trimmedUsername` icin uygun oyun bulunamadi.',
        );
      }

      return pgns;
    } on SocketException {
      throw const LichessImportException(
        'Lichess baglantisi kurulurken ag hatasi olustu.',
      );
    } finally {
      client.close(force: true);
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
