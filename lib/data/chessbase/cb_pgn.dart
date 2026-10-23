/// PGN rendering for decoded ChessBase game trees.
///
/// SAN is produced from the position stored with every move, so the renderer
/// does not replay the game. Variations keep their order and are wrapped in
/// parentheses exactly like the reference implementation.
library;

import 'package:chesscoach/data/chessbase/cb_game.dart';
import 'package:chesscoach/data/chessbase/cb_tables.dart';

String _escapeTag(String value) =>
    value.replaceAll('\\', '\\\\').replaceAll('"', '\\"');

String cbFormatDate(CbDate date) {
  if (date.year == 0) {
    return '????.??.??';
  }
  final month = date.month == 0 ? '??' : date.month.toString().padLeft(2, '0');
  final day = date.day == 0 ? '??' : date.day.toString().padLeft(2, '0');
  return '${date.year.toString().padLeft(4, '0')}.$month.$day';
}

String cbFormatRound(CbGameHeader header) {
  if (header.round == 0 && header.subRound == 0) {
    return '?';
  }
  if (header.subRound != 0) {
    return '${header.round}.${header.subRound}';
  }
  return header.round.toString();
}

void _renderList(
  List<CbMoveNode> list,
  List<String> output,
  bool forceNumber,
  bool withSuffix,
  int startPly,
) {
  var firstOfList = forceNumber;
  for (var index = 0; index < list.length; index++) {
    final move = list[index];
    final position = move.before;
    final ply = startPly + index;
    final moveNumber = ply ~/ 2 + 1;
    final whiteToMove = ply % 2 == 0;
    if (whiteToMove) {
      output.add('$moveNumber.');
    } else if (firstOfList) {
      output.add('$moveNumber...');
    }
    output.add(
      move.nullMove ? '--' : position.toSan(move.move, withSuffix: withSuffix),
    );
    firstOfList = false;
    final variations = move.variations;
    if (variations != null && variations.isNotEmpty) {
      final inner = <String>[];
      _renderList(variations, inner, true, withSuffix, ply);
      output.add('(${inner.join(' ')})');
    }
  }
}

/// Movetext tokens (no line breaks, no result).
String cbMovetext(
  List<CbMoveNode> moves, {
  bool withSuffix = true,
  int startPly = 0,
}) {
  final output = <String>[];
  _renderList(moves, output, true, withSuffix, startPly);
  return output.join(' ');
}

/// Wrap movetext at [width] characters without breaking tokens.
String cbWrap(String text, {int width = 80}) {
  final words = text.split(' ');
  final lines = <String>[];
  var line = '';
  for (final word in words) {
    if (line.isEmpty) {
      line = word;
      continue;
    }
    if (line.length + 1 + word.length <= width) {
      line += ' $word';
    } else {
      lines.add(line);
      line = word;
    }
  }
  if (line.isNotEmpty) {
    lines.add(line);
  }
  return lines.join('\n');
}

/// Build a complete PGN document from ordered tags and a move tree.
String cbBuildPgn({
  required List<MapEntry<String, String>> tags,
  required List<CbMoveNode>? moves,
  required String result,
  int width = 80,
}) {
  final head =
      tags.map((tag) => '[${tag.key} "${_escapeTag(tag.value)}"]').join('\n');
  // Stream plies include variations. PGN numbering starts at the FEN's
  // fullmove number and side to move, then follows the depth of each branch.
  final start = moves != null && moves.isNotEmpty ? moves.first.before : null;
  final startPly = start == null
      ? 0
      : (start.fullMove - 1) * 2 + (start.turn == cbBlack ? 1 : 0);
  final body = moves != null && moves.isNotEmpty
      ? '${cbMovetext(moves, startPly: startPly)} $result'
      : result;
  return '$head\n\n${cbWrap(body, width: width)}\n';
}
