import 'package:chesscoach/domain/models/analysis_models.dart';

class ParsedInfoLine {
  const ParsedInfoLine({
    required this.depth,
    required this.multiPv,
    required this.score,
    required this.pv,
  });

  final int depth;
  final int multiPv;
  final EngineScore score;
  final List<String> pv;
}

class UciParser {
  ParsedInfoLine? parseInfo(String line) {
    if (!line.startsWith('info ')) {
      return null;
    }

    final tokens = line.trim().split(RegExp(r'\s+'));
    var depth = 0;
    var multiPv = 1;
    int? centipawns;
    int? mate;
    var hasBound = false;
    final pv = <String>[];

    for (var i = 0; i < tokens.length; i++) {
      switch (tokens[i]) {
        case 'depth':
          if (i + 1 < tokens.length) {
            depth = int.tryParse(tokens[i + 1]) ?? depth;
          }
        case 'multipv':
          if (i + 1 < tokens.length) {
            multiPv = int.tryParse(tokens[i + 1]) ?? multiPv;
          }
        case 'score':
          if (i + 2 < tokens.length) {
            final kind = tokens[i + 1];
            final value = int.tryParse(tokens[i + 2]);
            if (kind == 'cp') {
              centipawns = value;
            } else if (kind == 'mate') {
              mate = value;
            }
            // lowerbound / upperbound scores are incomplete; skip line.
            if (i + 3 < tokens.length &&
                (tokens[i + 3] == 'lowerbound' ||
                    tokens[i + 3] == 'upperbound')) {
              hasBound = true;
            }
          }
        case 'lowerbound':
        case 'upperbound':
          hasBound = true;
        case 'pv':
          pv
            ..clear()
            ..addAll(tokens.sublist(i + 1));
          i = tokens.length;
      }
    }

    if (hasBound ||
        depth == 0 ||
        pv.isEmpty ||
        (centipawns == null && mate == null)) {
      return null;
    }

    return ParsedInfoLine(
      depth: depth,
      multiPv: multiPv,
      score: EngineScore(centipawns: centipawns, mate: mate),
      pv: pv,
    );
  }

  String? parseBestMove(String line) {
    if (!line.startsWith('bestmove ')) {
      return null;
    }
    final tokens = line.trim().split(RegExp(r'\s+'));
    if (tokens.length < 2 || tokens[1] == '(none)') {
      return null;
    }
    return tokens[1];
  }
}
