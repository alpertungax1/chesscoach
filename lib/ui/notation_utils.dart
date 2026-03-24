import 'package:chesscoach/domain/models/analysis_models.dart';

int moveNumberFromPly(int ply) => ((ply + 1) ~/ 2);

String formatMoveNumberValue(int ply) {
  if (ply <= 0) {
    return '-';
  }
  return '${moveNumberFromPly(ply)}';
}

String formatMoveReference(int ply) => '${moveNumberFromPly(ply)}. hamlede';

String formatNotationPair({
  required int moveNumber,
  String? whiteSan,
  String? blackSan,
}) {
  final normalizedWhite = whiteSan?.trim();
  final normalizedBlack = blackSan?.trim();
  final buffer = StringBuffer('$moveNumber. ');
  if (normalizedWhite != null && normalizedWhite.isNotEmpty) {
    buffer.write(normalizedWhite);
  } else if (normalizedBlack != null && normalizedBlack.isNotEmpty) {
    buffer.write('...');
  }
  if (normalizedBlack != null && normalizedBlack.isNotEmpty) {
    if (buffer.isNotEmpty) {
      buffer.write(' ');
    }
    buffer.write(normalizedBlack);
  }
  return buffer.toString().trim();
}

String formatNotationLine(
  List<ParsedMove> moves, {
  int? maxPairs,
}) {
  if (moves.isEmpty) {
    return '';
  }

  final buffer = <String>[];
  for (var index = 0; index < moves.length; index += 2) {
    final white = moves[index];
    final black = index + 1 < moves.length ? moves[index + 1] : null;
    buffer.add(
      formatNotationPair(
        moveNumber: moveNumberFromPly(white.ply),
        whiteSan: white.san,
        blackSan: black?.san,
      ),
    );
    if (maxPairs != null && buffer.length >= maxPairs) {
      break;
    }
  }
  return buffer.join(' ');
}
