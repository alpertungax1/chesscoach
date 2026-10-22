import 'dart:convert';
import 'dart:io';

import 'package:chesscoach/data/chessbase/cb_database.dart';

/// Verify a ChessBase database with the native Dart decoder.
///
/// Usage:
///   `dart run tool/chessbase_verify.dart <base-or-.cbh> [--limit N] [--json]`
///
/// Prints record counts, full-consumption counts, ply totals and timing. This is
/// the same measurement the reference JavaScript decoder uses, so the two can
/// be compared directly.
void main(List<String> arguments) {
  if (arguments.isEmpty) {
    stderr.writeln(
      'usage: dart run tool/chessbase_verify.dart <base-or-.cbh> '
      '[--limit N] [--json]',
    );
    exitCode = 64;
    return;
  }

  var path = arguments.first;
  var limit = 1 << 62;
  var json = false;
  for (var i = 1; i < arguments.length; i++) {
    final argument = arguments[i];
    if (argument == '--json') {
      json = true;
    } else if (argument == '--limit') {
      if (i + 1 >= arguments.length) {
        stderr.writeln('--limit needs a value');
        exitCode = 64;
        return;
      }
      limit = int.parse(arguments[++i]);
    } else {
      stderr.writeln('unknown argument: $argument');
      exitCode = 64;
      return;
    }
  }

  final database = CbDatabase.open(path);
  final info = database.info();
  final stopwatch = Stopwatch()..start();

  var ok = 0;
  var failed = 0;
  var recovered = 0;
  var fullyConsumed = 0;
  var totalPlies = 0;
  var mainPlies = 0;
  var variationGames = 0;
  var chess960Games = 0;
  var maxNodes = 0;
  final failures = <String>[];

  final count = limit < info.games ? limit : info.games;
  for (var index = 0; index < count; index++) {
    final game = database.game(index);
    if (!game.ok) {
      failed++;
      if (failures.length < 10) {
        failures.add('#$index ${game.reason ?? 'unknown'}');
      }
      continue;
    }
    ok++;
    if (game.recovered) {
      recovered++;
    }
    if (game.consumed == game.size) {
      fullyConsumed++;
    }
    totalPlies += game.plies;
    mainPlies += game.mainPlies;
    if (game.moves?.any((move) => move.variations != null) ?? false) {
      variationGames++;
    }
    if (game.isChess960) {
      chess960Games++;
    }
    if (game.nodes > maxNodes) {
      maxNodes = game.nodes;
    }
  }

  stopwatch.stop();
  final elapsedMs = stopwatch.elapsedMilliseconds;
  final result = <String, Object>{
    'basePath': info.basePath,
    'games': info.games,
    'examined': count,
    'ok': ok,
    'failed': failed,
    'recovered': recovered,
    'fullyConsumed': fullyConsumed,
    'variationGames': variationGames,
    'chess960Games': chess960Games,
    'totalPlies': totalPlies,
    'mainPlies': mainPlies,
    'maxNodes': maxNodes,
    'elapsedMs': elapsedMs,
    'gamesPerSecond': elapsedMs == 0 ? 0 : ok * 1000 / elapsedMs,
    'failures': failures,
  };

  if (json) {
    stdout.writeln(jsonEncode(result));
    return;
  }

  stdout.writeln('base: ${info.basePath}');
  stdout.writeln('games: ${info.games}, examined: $count');
  stdout.writeln(
    'ok: $ok, failed: $failed, recovered: $recovered, '
    'fullyConsumed: $fullyConsumed',
  );
  stdout.writeln(
    'variation games: $variationGames, chess960 games: $chess960Games',
  );
  stdout.writeln('plies: $totalPlies (main line: $mainPlies)');
  stdout.writeln(
    'elapsed: ${elapsedMs}ms, ${(ok * 1000 / (elapsedMs == 0 ? 1 : elapsedMs)).toStringAsFixed(1)} games/s',
  );
  if (failures.isNotEmpty) {
    stdout.writeln('failures:');
    for (final failure in failures) {
      stdout.writeln('  $failure');
    }
  }
}
