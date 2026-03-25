import 'dart:convert';
import 'dart:io';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/pgn_service.dart';

class LichessBroadcastTour {
  const LichessBroadcastTour({
    required this.id,
    required this.name,
    required this.slug,
    required this.url,
    required this.defaultRoundId,
    required this.rounds,
  });

  final String id;
  final String name;
  final String slug;
  final String url;
  final String defaultRoundId;
  final List<LichessBroadcastRound> rounds;
}

class LichessBroadcastRound {
  const LichessBroadcastRound({
    required this.id,
    required this.name,
    required this.slug,
    required this.url,
    required this.ongoing,
  });

  final String id;
  final String name;
  final String slug;
  final String url;
  final bool ongoing;
}

class LichessBroadcastRoundSnapshot {
  const LichessBroadcastRoundSnapshot({
    required this.round,
    required this.games,
    required this.pgnSize,
  });

  final LichessBroadcastRound round;
  final List<StoredGame> games;
  final int pgnSize;
}

class LichessBroadcastService {
  const LichessBroadcastService(this._pgnImportService);

  final PgnImportService _pgnImportService;

  Future<List<LichessBroadcastTour>> fetchBroadcasts({int limit = 24}) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(
        Uri.https('lichess.org', '/api/broadcast'),
      );
      request.headers.set(HttpHeaders.acceptHeader, 'application/x-ndjson');
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'chesscoach/0.1 lichess-broadcast',
      );
      final response = await request.close();
      if (response.statusCode != 200) {
        return const <LichessBroadcastTour>[];
      }
      final body = await response.transform(utf8.decoder).join();
      final lines = const LineSplitter()
          .convert(body)
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty);
      final tours = <LichessBroadcastTour>[];
      for (final line in lines) {
        final decoded = jsonDecode(line);
        if (decoded is! Map<String, dynamic>) {
          continue;
        }
        final tour = Map<String, dynamic>.from(
          decoded['tour'] as Map? ?? const <String, dynamic>{},
        );
        final rounds = List<Map<String, dynamic>>.from(
          decoded['rounds'] as List? ?? const <Map<String, dynamic>>[],
        );
        final parsedRounds = rounds
            .map(
              (item) => LichessBroadcastRound(
                id: item['id'] as String? ?? '',
                name: item['name'] as String? ?? '-',
                slug: item['slug'] as String? ?? '',
                url: item['url'] as String? ?? '',
                ongoing: item['ongoing'] as bool? ?? false,
              ),
            )
            .where((item) => item.id.isNotEmpty && item.url.isNotEmpty)
            .toList(growable: false);
        final defaultRoundId = decoded['defaultRoundId'] as String? ?? '';
        if (parsedRounds.isEmpty || (tour['id'] as String? ?? '').isEmpty) {
          continue;
        }
        tours.add(
          LichessBroadcastTour(
            id: tour['id'] as String? ?? '',
            name: tour['name'] as String? ?? 'Lichess Broadcast',
            slug: tour['slug'] as String? ?? '',
            url: tour['url'] as String? ?? '',
            defaultRoundId: defaultRoundId,
            rounds: parsedRounds,
          ),
        );
        if (tours.length >= limit) {
          break;
        }
      }
      return tours;
    } on SocketException {
      return const <LichessBroadcastTour>[];
    } finally {
      client.close(force: true);
    }
  }

  Future<LichessBroadcastRoundSnapshot?> fetchRoundSnapshot(
    LichessBroadcastRound round,
  ) async {
    final pgn = await _fetchRoundPgn(round);
    if (pgn.trim().isEmpty) {
      return null;
    }
    try {
      final games = _pgnImportService.importGames(pgn);
      if (games.isEmpty) {
        return null;
      }
      return LichessBroadcastRoundSnapshot(
        round: round,
        games: games,
        pgnSize: pgn.length,
      );
    } catch (_) {
      return null;
    }
  }

  Future<String> _fetchRoundPgn(LichessBroadcastRound round) async {
    final client = HttpClient();
    try {
      final raw = round.url.trim();
      if (raw.isEmpty) {
        return '';
      }
      final normalized =
          raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
      final candidates = <Uri>[
        Uri.parse(normalized.endsWith('.pgn') ? normalized : '$normalized.pgn'),
        Uri.parse(normalized),
      ];
      for (final uri in candidates) {
        final request = await client.getUrl(uri);
        request.headers.set(
          HttpHeaders.acceptHeader,
          'application/x-chess-pgn, text/plain, */*',
        );
        request.headers.set(
          HttpHeaders.userAgentHeader,
          'chesscoach/0.1 lichess-broadcast',
        );
        final response = await request.close();
        if (response.statusCode != 200) {
          continue;
        }
        final payload = await response.transform(utf8.decoder).join();
        if (payload.contains('[Event "') && payload.contains('\n1.')) {
          return payload;
        }
      }
      return '';
    } on SocketException {
      return '';
    } finally {
      client.close(force: true);
    }
  }
}
