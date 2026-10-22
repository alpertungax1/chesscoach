/// `.cba` annotation text extraction (experimental).
///
/// Only text runs are recovered. The format binds rich annotation runs to move
/// ranges with fields that are not fully decoded, so this library does not
/// attach comments to individual moves. Callers can still display the text as a
/// game-level note or use it for search.
library;

import 'dart:typed_data';

import 'package:chesscoach/data/chessbase/cb_names.dart';

class CbAnnotationText {
  const CbAnnotationText({
    required this.offset,
    required this.raw,
    required this.text,
  });

  final int offset;
  final String raw;
  final String text;
}

bool _isTextByte(int value) =>
    (value >= 32 && value != 127) || value == 10 || value == 13 || value >= 128;

List<CbAnnotationText> readCbAnnotationText(
  Uint8List buffer,
  int start,
  int end,
) {
  final output = <CbAnnotationText>[];
  if (start <= 0 || end <= start || start >= buffer.length) {
    return output;
  }
  final limit = end < buffer.length ? end : buffer.length;
  var index = start;
  while (index < limit) {
    if (!_isTextByte(buffer[index])) {
      index++;
      continue;
    }
    final from = index;
    while (index < limit && _isTextByte(buffer[index])) {
      index++;
    }
    if (index - from < 4) {
      continue;
    }
    final raw = decodeCbCp1252(
      Uint8List.sublistView(buffer, from, index),
    );
    var text = raw;
    if (raw.length > 1 &&
        raw.codeUnitAt(0) < 0x41 &&
        RegExp(r'[A-Za-z(]').hasMatch(raw[1])) {
      text = raw.substring(1);
    }
    text = text.replaceAll(RegExp(r'\r\n?'), '\n').trim();
    if (text.isEmpty) {
      continue;
    }
    output.add(CbAnnotationText(offset: from, raw: raw, text: text));
  }
  return output;
}
