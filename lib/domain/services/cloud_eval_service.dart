import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

class CloudEvalService {
  CloudEvalService(this._database);

  static DateTime _nextAllowedRequestAt =
      DateTime.fromMillisecondsSinceEpoch(0);
  static Future<void> _serialQueue = Future<void>.value();

  final AppDatabase _database;

  Future<PositionAnalysis?> fetch(
    String fen, {
    required int multiPv,
    required int minDepth,
  }) async {
    final normalizedFen = fen.trim();
    if (normalizedFen.isEmpty || multiPv <= 0) {
      return null;
    }

    final cached = await _database.loadCloudEvalCache(
      fen: normalizedFen,
      multiPv: multiPv,
      minDepth: minDepth,
    );
    if (cached != null) {
      return cached.copyWith(source: cached.source ?? 'cloud');
    }

    // Shallow cache hit: do not re-hit the network every ply.
    final knownShallow = await _database.loadCloudEvalCache(
      fen: normalizedFen,
      multiPv: multiPv,
    );
    if (knownShallow != null && knownShallow.depth < minDepth) {
      return null;
    }

    final remote = await _enqueueSingleRequest(
      () => _fetchRemote(
        normalizedFen,
        multiPv: multiPv,
      ),
    );
    if (remote == null) {
      return null;
    }
    final tagged = remote.copyWith(source: remote.source ?? 'cloud');
    await _database.saveCloudEvalCache(
      analysis: tagged,
      multiPv: multiPv,
    );
    return tagged.depth >= minDepth ? tagged : null;
  }

  Future<PositionAnalysis?> _enqueueSingleRequest(
    Future<PositionAnalysis?> Function() action,
  ) {
    final completer = Completer<PositionAnalysis?>();
    _serialQueue = _serialQueue.then((_) async {
      try {
        final result = await action().timeout(const Duration(seconds: 20));
        completer.complete(result);
      } catch (_) {
        completer.complete(null);
      }
    });
    return completer.future;
  }

  Future<PositionAnalysis?> _fetchRemote(
    String fen, {
    required int multiPv,
  }) async {
    await _waitForRateWindow();
    final client = HttpClient();
    try {
      final uri = Uri.https(
        'lichess.org',
        '/api/cloud-eval',
        <String, String>{
          'fen': fen,
          'multiPv': '$multiPv',
        },
      );
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'chesscoach/0.1 cloud-eval',
      );
      final token = (await _database.cloudEvalToken())?.trim();
      if (token != null && token.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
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
      final pvs = decoded['pvs'];
      if (pvs is! List || pvs.isEmpty) {
        return null;
      }

      final depth = (decoded['depth'] as int?) ??
          pvs
              .whereType<Map>()
              .map((item) => (item['depth'] as int?) ?? 0)
              .fold<int>(0, (a, b) => b > a ? b : a);
      final lines = <EngineLine>[];
      for (var index = 0; index < pvs.length; index++) {
        final item = pvs[index];
        if (item is! Map) {
          continue;
        }
        final map = Map<String, dynamic>.from(item);
        final cp = map['cp'] as int?;
        final mate = map['mate'] as int?;
        if (cp == null && mate == null) {
          continue;
        }
        final moves = (map['moves'] as String? ?? '')
            .trim()
            .split(RegExp(r'\s+'))
            .where((token) => token.isNotEmpty)
            .toList(growable: false);
        if (moves.isEmpty) {
          continue;
        }
        lines.add(
          EngineLine(
            multiPv: index + 1,
            depth: (map['depth'] as int?) ?? depth,
            score: EngineScore(centipawns: cp, mate: mate),
            principalVariation: moves,
          ),
        );
      }

      if (lines.isEmpty) {
        return null;
      }

      return PositionAnalysis(
        fen: fen,
        depth: depth,
        lines: lines,
        bestMove: lines.first.principalVariation.first,
      );
    } on SocketException {
      return null;
    } finally {
      client.close(force: true);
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
