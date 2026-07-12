import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chesscoach/domain/models/analysis_models.dart';

enum ExplorerSource { player, lichess, masters }

class OpeningExplorerService {
  const OpeningExplorerService();

  static DateTime _nextAllowedRequestAt =
      DateTime.fromMillisecondsSinceEpoch(0);
  static Future<void> _serialQueue = Future<void>.value();

  Future<PositionAnalysis?> fetchBookAnalysis({
    required String fen,
    required int multiPv,
    String? playerUsername,
  }) {
    final normalizedFen = fen.trim();
    final normalizedUser = playerUsername?.trim();
    if (normalizedFen.isEmpty || multiPv <= 0) {
      return Future<PositionAnalysis?>.value(null);
    }

    final completer = Completer<PositionAnalysis?>();
    _serialQueue = _serialQueue.then((_) async {
      try {
        final analysis = await _fetchSequential(
          fen: normalizedFen,
          multiPv: multiPv,
          playerUsername: (normalizedUser == null || normalizedUser.isEmpty)
              ? null
              : normalizedUser,
        );
        completer.complete(analysis);
      } catch (_) {
        completer.complete(null);
      }
    });
    return completer.future;
  }

  Future<PositionAnalysis?> _fetchSequential({
    required String fen,
    required int multiPv,
    String? playerUsername,
  }) async {
    final sources = <ExplorerSource>[
      if (playerUsername != null) ExplorerSource.player,
      ExplorerSource.lichess,
      ExplorerSource.masters,
    ];
    for (final source in sources) {
      final moves = await _fetchSourceMoves(
        source: source,
        fen: fen,
        playerUsername: playerUsername,
      );
      if (moves.isEmpty) {
        continue;
      }
      return _toAnalysis(
        fen: fen,
        whiteToMove: _sideToMove(fen),
        moves: moves.take(multiPv).toList(growable: false),
      );
    }
    return null;
  }

  Future<List<_ExplorerMove>> _fetchSourceMoves({
    required ExplorerSource source,
    required String fen,
    String? playerUsername,
  }) async {
    final client = HttpClient();
    try {
      final endpoints = _candidateEndpoints(
        source: source,
        fen: fen,
        playerUsername: playerUsername,
      );
      for (final uri in endpoints) {
        await _waitForRateWindow();
        final request = await client.getUrl(uri);
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        request.headers.set(
          HttpHeaders.userAgentHeader,
          'chesscoach/0.1 opening-explorer',
        );
        final response = await request.close();
        final body = await response.transform(utf8.decoder).join();
        _updateRateWindowFromHeaders(response);

        if (response.statusCode == 429) {
          _markRateLimited(const Duration(minutes: 1));
          return const <_ExplorerMove>[];
        }
        if (response.statusCode != 200) {
          continue;
        }
        final decoded = jsonDecode(body);
        if (decoded is! Map<String, dynamic>) {
          continue;
        }
        final rawMoves = List<dynamic>.from(
          decoded['moves'] as List? ?? const <dynamic>[],
        );
        final parsed = rawMoves
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .map(_ExplorerMove.fromJson)
            .where((move) => move.uci.trim().isNotEmpty)
            .toList(growable: false);
        if (parsed.isEmpty) {
          continue;
        }
        final sorted = parsed.toList()
          ..sort((a, b) => b.games.compareTo(a.games));
        return sorted;
      }
      return const <_ExplorerMove>[];
    } on SocketException {
      return const <_ExplorerMove>[];
    } finally {
      client.close(force: true);
    }
  }

  List<Uri> _candidateEndpoints({
    required ExplorerSource source,
    required String fen,
    String? playerUsername,
  }) {
    final queries = <String, String>{
      'fen': fen,
      if (source == ExplorerSource.player && playerUsername != null)
        'player': playerUsername,
      'moves': '12',
      'topGames': '0',
      'recentGames': '0',
    };
    return <Uri>[
      if (source == ExplorerSource.masters)
        Uri.https('explorer.lichess.org', '/masters', queries),
      if (source == ExplorerSource.lichess)
        Uri.https('explorer.lichess.org', '/lichess', queries),
      if (source == ExplorerSource.player)
        Uri.https('explorer.lichess.org', '/player', queries),
      if (source == ExplorerSource.masters)
        Uri.https('lichess.org', '/api/explorer/master', queries),
      if (source == ExplorerSource.lichess)
        Uri.https('lichess.org', '/api/explorer/lichess', queries),
      if (source == ExplorerSource.player)
        Uri.https('lichess.org', '/api/explorer/player', queries),
    ];
  }

  PositionAnalysis _toAnalysis({
    required String fen,
    required bool whiteToMove,
    required List<_ExplorerMove> moves,
  }) {
    final lines = <EngineLine>[];
    for (var index = 0; index < moves.length; index++) {
      final move = moves[index];
      final total = move.games == 0 ? 1 : move.games;
      final balance = whiteToMove
          ? (move.white - move.black) / total
          : (move.black - move.white) / total;
      final cp = (balance * 700).round().clamp(-600, 600);
      lines.add(
        EngineLine(
          multiPv: index + 1,
          depth: 60,
          score: EngineScore(centipawns: cp),
          principalVariation: <String>[move.uci],
        ),
      );
    }
    return PositionAnalysis(
      fen: fen,
      depth: 60,
      lines: lines,
      bestMove: lines.first.principalVariation.first,
      source: 'opening-explorer',
    );
  }

  bool _sideToMove(String fen) {
    final parts = fen.split(' ');
    if (parts.length < 2) {
      return true;
    }
    return parts[1].trim().toLowerCase() == 'w';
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

class _ExplorerMove {
  const _ExplorerMove({
    required this.uci,
    required this.white,
    required this.black,
    required this.draws,
  });

  final String uci;
  final int white;
  final int black;
  final int draws;

  int get games => white + black + draws;

  factory _ExplorerMove.fromJson(Map<String, dynamic> json) {
    return _ExplorerMove(
      uci: json['uci'] as String? ?? '',
      white: (json['white'] as int?) ?? 0,
      black: (json['black'] as int?) ?? 0,
      draws: (json['draws'] as int?) ?? 0,
    );
  }
}
