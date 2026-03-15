import 'dart:convert';
import 'dart:io';

class ChessComService {
  const ChessComService();

  Future<List<String>> fetchUserPgns({
    required String username,
    required int maxGames,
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
      for (final archiveUrl in archives.reversed) {
        if (pgns.length >= maxGames) {
          break;
        }

        final gamesResponse = await _getJson(client, Uri.parse(archiveUrl));
        final games = List<Map<String, dynamic>>.from(
            gamesResponse['games'] as List? ?? []);
        for (final game in games.reversed) {
          final pgn = game['pgn'] as String?;
          if (pgn == null || pgn.trim().isEmpty) {
            continue;
          }
          pgns.add(pgn);
          if (pgns.length >= maxGames) {
            break;
          }
        }
      }

      if (pgns.isEmpty) {
        throw ChessComImportException(
          '`$trimmedUsername` icin PGN iceren oyun bulunamadi.',
        );
      }

      return pgns;
    } on SocketException {
      throw const ChessComImportException(
        'Chess.com baglantisi kurulurken ag hatasi olustu.',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _getJson(HttpClient client, Uri uri) async {
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    request.headers.set(
      HttpHeaders.userAgentHeader,
      'chesscoach/0.1 desktop import',
    );
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();

    if (response.statusCode == 404) {
      throw ChessComImportException(
        'Chess.com uzerinde kullanici veya arsiv bulunamadi.',
      );
    }
    if (response.statusCode != 200) {
      throw ChessComImportException(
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
}

class ChessComImportException implements Exception {
  const ChessComImportException(this.message);

  final String message;

  @override
  String toString() => message;
}
