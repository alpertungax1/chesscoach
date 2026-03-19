import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/lichess_service.dart';
import 'package:chesscoach/domain/services/pgn_service.dart';

class GmPuzzleService {
  const GmPuzzleService();

  Future<PuzzleWorkspaceSnapshot?> buildSnapshot({
    required LichessService lichessService,
    required PgnImportService pgnImportService,
  }) async {
    final candidatePlayers = await _loadCandidatePlayers(lichessService);
    if (candidatePlayers.isEmpty) {
      return null;
    }

    final exercises = <_RankedPuzzleExercise>[];
    final seenFens = <String>{};

    for (final player in candidatePlayers.take(4)) {
      try {
        final pgns = await lichessService.fetchUserPgns(
          username: player.username,
          maxGames: 2,
        );
        for (final pgn in pgns) {
          try {
            final game = pgnImportService.importSingleGame(pgn);
            for (final candidate in _extractCandidates(game)) {
              if (seenFens.add(candidate.exercise.fen)) {
                exercises.add(candidate);
              }
            }
          } catch (_) {
            continue;
          }
        }
      } catch (_) {
        continue;
      }
    }

    if (exercises.isEmpty) {
      return null;
    }

    exercises.sort((a, b) => b.score.compareTo(a.score));
    return PuzzleWorkspaceSnapshot(
      headline:
          'Lichess GM havuzundan secilen son oyun konumlari. Gercek ustalik oyunlarindan puzzle tekrar yapabilirsiniz.',
      exercises: exercises
          .take(8)
          .map((entry) => entry.exercise)
          .toList(growable: false),
    );
  }

  Future<List<LichessTopPlayer>> _loadCandidatePlayers(
    LichessService lichessService,
  ) async {
    final rapid = await _safeTopPlayers(lichessService, 'rapid');
    final blitz = await _safeTopPlayers(lichessService, 'blitz');
    final classical = await _safeTopPlayers(lichessService, 'classical');

    final merged = <String, LichessTopPlayer>{};
    for (final player in <LichessTopPlayer>[
      ...rapid,
      ...blitz,
      ...classical,
    ]) {
      if (player.title != 'GM') {
        continue;
      }
      final current = merged[player.username];
      if (current == null || player.rating > current.rating) {
        merged[player.username] = player;
      }
    }

    final values = merged.values.toList()
      ..sort((a, b) => b.rating.compareTo(a.rating));
    return values;
  }

  Future<List<LichessTopPlayer>> _safeTopPlayers(
    LichessService lichessService,
    String perfType,
  ) async {
    try {
      return await lichessService.fetchTopPlayers(
        perfType: perfType,
        limit: 20,
      );
    } catch (_) {
      return const <LichessTopPlayer>[];
    }
  }

  List<_RankedPuzzleExercise> _extractCandidates(StoredGame game) {
    final moves = game.moves;
    if (moves.length < 16) {
      return const <_RankedPuzzleExercise>[];
    }

    final candidates = <_RankedPuzzleExercise>[];
    for (var index = 10; index < moves.length - 4; index++) {
      final move = moves[index];
      final san = move.san;
      final tacticalScore = _tacticalScore(san);
      if (tacticalScore < 35) {
        continue;
      }

      final variation = moves
          .skip(index)
          .take(5)
          .map((entry) => entry.uci)
          .toList(growable: false);
      final phase = _phaseForPly(move.ply);
      candidates.add(
        _RankedPuzzleExercise(
          score: tacticalScore + (phase == GamePhase.middlegame ? 15 : 0),
          exercise: PuzzleExercise(
            title: _titleFor(move, phase),
            prompt: 'Bu GM oyununda en kuvvetli devam hamlesini bul.',
            phase: phase,
            fen: move.fenBefore,
            expectedMove: move.uci,
            principalVariation: variation,
            sourceMoveLabel: '${((move.ply + 1) ~/ 2)}. hamle',
            sourceGame: game,
            note:
                'Bu pozisyon ${game.localizedTitle} oyunundan secildi. Oynanan guclu devam ${move.san}.',
          ),
        ),
      );
    }
    return candidates;
  }

  int _tacticalScore(String san) {
    var score = 0;
    if (san.contains('x')) {
      score += 35;
    }
    if (san.contains('+')) {
      score += 22;
    }
    if (san.contains('#')) {
      score += 40;
    }
    if (san.contains('=')) {
      score += 24;
    }
    if (san.startsWith('N') || san.startsWith('B') || san.startsWith('R')) {
      score += 10;
    }
    if (san.startsWith('Q')) {
      score += 14;
    }
    return score;
  }

  GamePhase _phaseForPly(int ply) {
    final moveStep = ((ply + 1) ~/ 2);
    if (moveStep <= 12) {
      return GamePhase.opening;
    }
    if (moveStep <= 35) {
      return GamePhase.middlegame;
    }
    return GamePhase.endgame;
  }

  String _titleFor(ParsedMove move, GamePhase phase) {
    if (move.san.contains('#') || move.san.contains('+')) {
      return 'GM saldiri hamlesi';
    }
    if (move.san.contains('x')) {
      return switch (phase) {
        GamePhase.opening => 'GM acilis kirilisi',
        GamePhase.middlegame => 'GM taktik karari',
        GamePhase.endgame => 'GM oyun sonu hassasiyeti',
      };
    }
    return 'GM dogru devami';
  }
}

class _RankedPuzzleExercise {
  const _RankedPuzzleExercise({
    required this.score,
    required this.exercise,
  });

  final int score;
  final PuzzleExercise exercise;
}
