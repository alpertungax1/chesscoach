import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

class TablebaseService {
  TablebaseService(this._database);

  static DateTime _nextAllowedRequestAt =
      DateTime.fromMillisecondsSinceEpoch(0);
  static Future<void> _serialQueue = Future<void>.value();

  final AppDatabase _database;

  Future<PositionAnalysis?> fetchExact(String fen, {int multiPv = 3}) async {
    final normalizedFen = fen.trim();
    if (normalizedFen.isEmpty || !_isTablebaseEligible(normalizedFen)) {
      return null;
    }

    final cached = await _database.loadTablebaseCache(normalizedFen);
    if (cached != null) {
      return _takeMultiPv(cached, multiPv);
    }

    final remote = await _enqueueSingleRequest(
      () => _fetchRemote(normalizedFen, multiPv: multiPv),
    );
    if (remote != null) {
      await _database.saveTablebaseCache(remote);
    }
    return remote;
  }

  Future<PositionAnalysis?> _enqueueSingleRequest(
    Future<PositionAnalysis?> Function() action,
  ) {
    final completer = Completer<PositionAnalysis?>();
    _serialQueue = _serialQueue.then((_) async {
      try {
        final result = await action().timeout(const Duration(seconds: 15));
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
      final endpoints = <Uri>[
        Uri.https('tablebase.lichess.org', '/standard', <String, String>{
          'fen': fen,
        }),
        Uri.https('tablebase.lichess.ovh', '/standard', <String, String>{
          'fen': fen,
        }),
        Uri.https('lichess.org', '/api/tablebase', <String, String>{
          'fen': fen,
        }),
      ];
      for (final uri in endpoints) {
        final request = await client.getUrl(uri);
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        request.headers.set(
          HttpHeaders.userAgentHeader,
          'chesscoach/0.1 tablebase',
        );
        final response = await request.close();
        final body = await response.transform(utf8.decoder).join();
        _updateRateWindowFromHeaders(response);
        if (response.statusCode == 429) {
          _markRateLimited(const Duration(minutes: 1));
          return null;
        }
        if (response.statusCode != 200) {
          continue;
        }
        final decoded = jsonDecode(body);
        if (decoded is! Map<String, dynamic>) {
          continue;
        }
        final parsed = _parseAnalysis(decoded, fen, multiPv: multiPv);
        if (parsed != null) {
          return parsed;
        }
      }
      return null;
    } on SocketException {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  PositionAnalysis? _parseAnalysis(
    Map<String, dynamic> json,
    String fen, {
    required int multiPv,
  }) {
    final moves = List<Map<String, dynamic>>.from(
      (json['moves'] as List? ?? const []),
    );
    final rootCategory = (json['category'] as String?)?.trim().toLowerCase();
    final rootDtm = json['dtm'] as int?;

    final lines = <EngineLine>[];
    for (var index = 0;
        index < moves.length && lines.length < multiPv;
        index++) {
      final item = moves[index];
      final uci = (item['uci'] as String?)?.trim();
      if (uci == null || uci.isEmpty) {
        continue;
      }
      final category =
          (item['category'] as String?)?.trim().toLowerCase() ?? rootCategory;
      final dtm = item['dtm'] as int? ?? rootDtm;
      lines.add(
        EngineLine(
          multiPv: lines.length + 1,
          depth: 99,
          score: _scoreFor(category, dtm),
          principalVariation: <String>[uci],
        ),
      );
    }

    if (lines.isEmpty) {
      if (rootCategory == null) {
        return null;
      }
      lines.add(
        EngineLine(
          multiPv: 1,
          depth: 99,
          score: _scoreFor(rootCategory, rootDtm),
          principalVariation: const <String>[],
        ),
      );
    }

    return PositionAnalysis(
      fen: fen,
      depth: 99,
      lines: lines,
      bestMove: lines.first.principalVariation.isEmpty
          ? null
          : lines.first.principalVariation.first,
    );
  }

  EngineScore _scoreFor(String? category, int? dtm) {
    final normalized = category?.toLowerCase() ?? '';
    final isWinning =
        normalized.contains('win') && !normalized.contains('loss');
    final isLosing = normalized.contains('loss');

    if (dtm != null && dtm != 0) {
      if (isWinning) {
        return EngineScore(mate: dtm.abs());
      }
      if (isLosing) {
        return EngineScore(mate: -dtm.abs());
      }
    }

    if (isWinning) {
      return const EngineScore(centipawns: 30000);
    }
    if (isLosing) {
      return const EngineScore(centipawns: -30000);
    }
    return const EngineScore(centipawns: 0);
  }

  PositionAnalysis _takeMultiPv(PositionAnalysis analysis, int multiPv) {
    if (multiPv <= 0 || analysis.lines.length <= multiPv) {
      return analysis;
    }
    final limited = analysis.lines.take(multiPv).toList(growable: false);
    return PositionAnalysis(
      fen: analysis.fen,
      depth: analysis.depth,
      lines: limited,
      bestMove: limited.first.principalVariation.isEmpty
          ? null
          : limited.first.principalVariation.first,
    );
  }

  bool _isTablebaseEligible(String fen) {
    final board = fen.split(' ').first;
    final pieceCount = RegExp(r'[prnbqkPRNBQK]').allMatches(board).length;
    return pieceCount > 0 && pieceCount <= 7;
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
