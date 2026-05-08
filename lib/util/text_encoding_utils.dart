import 'dart:convert';


bool looksCorruptedChessText(String value) {
  return value.contains('�') ||
      value.contains('ï¿½') ||
      value.contains('ï') ||
      value.contains('¿') ||
      value.contains('½') ||
      value.contains('Ã') ||
      value.contains('Â') ||
      value.contains('Ä') ||
      value.contains('Å') ||
      value.contains('Ð') ||
      value.contains('Ý') ||
      value.contains('Þ') ||
      value.contains('ð') ||
      value.contains('ý') ||
      value.contains('þ');
}
String decodeChessTextBytes(List<int> bytes) {
  final candidates = <String>[
    utf8.decode(bytes, allowMalformed: true),
    latin1.decode(bytes),
    _decodeWindows1254(bytes),
  ];

  String best = candidates.first;
  var bestScore = _encodingScore(best);
  for (final candidate in candidates.skip(1)) {
    final score = _encodingScore(candidate);
    if (score > bestScore) {
      best = candidate;
      bestScore = score;
    }
  }
  return repairChessText(best);
}

String repairChessText(String text) {
  var value = text;

  for (var pass = 0; pass < 3; pass++) {
    final normalized = _normalizeMojibakeSequences(value);
    final repairedUtf8 = _tryRepairUtf8Latin1(normalized);
    final shouldUseRepaired = looksCorruptedChessText(normalized) &&
            !looksCorruptedChessText(repairedUtf8) ||
        _encodingScore(repairedUtf8) > _encodingScore(normalized);
    final nextValue = shouldUseRepaired ? repairedUtf8 : normalized;
    if (nextValue == value) {
      value = nextValue;
      break;
    }
    value = nextValue;
  }

  // Repair common Windows-1254 bytes that were decoded as ISO-8859-1.
  value = value
      .replaceAll('\u00d0', '\u011e')
      .replaceAll('\u00f0', '\u011f')
      .replaceAll('\u00dd', '\u0130')
      .replaceAll('\u00fd', '\u0131')
      .replaceAll('\u00de', '\u015e')
      .replaceAll('\u00fe', '\u015f');

  value = _repairReplacementCharacters(value);
  value = _normalizeTurkishLetters(value);
  return value;
}

String _tryRepairUtf8Latin1(String value) {
  try {
    return utf8.decode(
      latin1.encode(value),
      allowMalformed: true,
    );
  } on ArgumentError {
    return value;
  }
}


String _normalizeMojibakeSequences(String value) {
  return value
      .replaceAll('ï¿½', '�')
      .replaceAll('\u00ef\u00bf\u00bd', '�')
      .replaceAll('\u00ef', '�')
      .replaceAll('\u00bf', '�')
      .replaceAll('\u00bd', '�')
      .replaceAll('Â', '')
      .replaceAll('Ã§', 'ç')
      .replaceAll('Ã‡', 'Ç')
      .replaceAll('Ã¶', 'ö')
      .replaceAll('Ã–', 'Ö')
      .replaceAll('Ã¼', 'ü')
      .replaceAll('Ãœ', 'Ü')
      .replaceAll('ÄŸ', 'ğ')
      .replaceAll('Äž', 'Ğ')
      .replaceAll('ÅŸ', 'ş')
      .replaceAll('Åž', 'Ş')
      .replaceAll('Ä±', 'ı')
      .replaceAll('Ä°', 'İ');
}
String _normalizeTurkishLetters(String value) {
  return value
      .replaceAll('ç', 'c')
      .replaceAll('Ç', 'C')
      .replaceAll('ğ', 'g')
      .replaceAll('Ğ', 'G')
      .replaceAll('ı', 'i')
      .replaceAll('İ', 'I')
      .replaceAll('ö', 'o')
      .replaceAll('Ö', 'O')
      .replaceAll('ş', 's')
      .replaceAll('Ş', 'S')
      .replaceAll('ü', 'u')
      .replaceAll('Ü', 'U');
}
Map<String, String> repairChessHeaders(Map<String, String> headers) {
  return <String, String>{
    for (final entry in headers.entries) entry.key: repairChessText(entry.value),
  };
}

String _repairReplacementCharacters(String input) {
  if (!input.contains('�')) {
    return input;
  }
  final tokenPattern = RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü�]+');
  return input.replaceAllMapped(
    tokenPattern,
    (match) => _repairSuspiciousToken(match.group(0)!),
  );
}

String _repairSuspiciousToken(String token) {
  if (!token.contains('�')) {
    return token;
  }

  final positions = <int>[];
  for (var index = 0; index < token.length; index++) {
    if (token[index] == '�') {
      positions.add(index);
    }
  }
  if (positions.isEmpty) {
    return token;
  }
  if (positions.length > 4) {
    return _repairLongSuspiciousToken(token, positions);
  }

  const replacements = <String>[
    'ç',
    'ğ',
    'ı',
    'ö',
    'ş',
    'ü',
    'Ç',
    'Ğ',
    'İ',
    'Ö',
    'Ş',
    'Ü',
    'c',
    'g',
    'i',
    'o',
    's',
    'u',
    'C',
    'G',
    'I',
    'O',
    'S',
    'U',
  ];

  var best = token;
  var bestScore = _replacementCandidateScore(token);
  final chars = token.split('');

  void explore(int depth) {
    if (depth == positions.length) {
      final candidate = chars.join();
      final score = _replacementCandidateScore(candidate);
      if (score > bestScore) {
        best = candidate;
        bestScore = score;
      }
      return;
    }

    final position = positions[depth];
    for (final replacement in replacements) {
      chars[position] = replacement;
      explore(depth + 1);
    }
    chars[position] = '�';
  }

  explore(0);
  return best;
}


String _repairLongSuspiciousToken(String token, List<int> positions) {
  var candidate = token;
  for (final position in positions) {
    candidate = _replaceAt(
      candidate,
      position,
      _bestAsciiReplacement(candidate, position),
    );
  }
  return candidate;
}

String _bestAsciiReplacement(String token, int position) {
  const replacements = <String>[
    'c',
    'g',
    'i',
    'o',
    's',
    'u',
    'C',
    'G',
    'I',
    'O',
    'S',
    'U',
  ];
  var best = 'i';
  var bestScore = -1073741824;
  for (final replacement in replacements) {
    final candidate = _replaceAt(token, position, replacement);
    final score = _replacementCandidateScore(candidate);
    if (score > bestScore) {
      best = replacement;
      bestScore = score;
    }
  }
  return best;
}

String _replaceAt(String value, int index, String replacement) {
  return value.substring(0, index) + replacement + value.substring(index + 1);
}
int _replacementCandidateScore(String value) {
  var score = _encodingScore(value);
  if (value.contains('�')) {
    score -= 40;
  }

  if (RegExp(r'^[A-ZÇĞİÖŞÜ][a-zçğıöşü]+$').hasMatch(value)) {
    score += 8;
  }

  final lower = value.toLowerCase();
  final asciiLower = _normalizeTurkishLetters(value).toLowerCase();
  const weightedPatterns = <String, int>{
    'öz': 18,
    'uğ': 18,
    'ğu': 14,
    'gü': 14,
    'gö': 14,
    'kü': 10,
    'kö': 10,
    'yük': 16,
    'büy': 16,
    'şa': 8,
    'şi': 8,
    'şı': 8,
    'çi': 8,
    'çiğ': 10,
    'ğr': 10,
    'ür': 10,
    'ör': 10,
    'baş': 12,
    'taş': 12,
    'türk': 14,
    'oğlu': 16,
    'açık': 16,
    'şamp': 10,
    'turnuva': 8,
    'güng': 22,
    'ngö': 18,
    'uğu': 20,
    'zka': 4,
    'irem': 6,
    'ece': 6,
    'efe': 6,
    'biyik': 24,
    'biyikci': 28,
    'yikci': 20,
    'gungor': 28,
    'ugur': 24,
    'ozkan': 24,
    'buyuk': 24,
    'onbasi': 20,
    'engin': 12,
    'cagla': 26,
    'kerem': 12,
    'ruzgar': 26,
    'ergen': 16,
    'onur': 14,
    'uygur': 18,
  };

  weightedPatterns.forEach((pattern, weight) {
    if (lower.contains(pattern) || asciiLower.contains(pattern)) {
      score += weight;
    }
  });

  return score;
}

String _decodeWindows1254(List<int> bytes) {
  final buffer = StringBuffer();
  for (final byte in bytes) {
    buffer.write(_windows1254Map[byte] ?? String.fromCharCode(byte));
  }
  return buffer.toString();
}

int _encodingScore(String value) {
  var score = 0;
  score += RegExp(r'^\[Event\s+"', multiLine: true).allMatches(value).length * 8;
  score += RegExp(r'[A-Za-z0-9\[\]"\.\-:,/ ]').allMatches(value).length;
  score += RegExp(r'[ÇĞİÖŞÜçğıöşü]').allMatches(value).length * 6;
  score -= RegExp(r'[�ÃÄÅ]').allMatches(value).length * 8;
  score -= RegExp(r'[ÐÝÞðýþ]').allMatches(value).length * 5;
  return score;
}

const Map<int, String> _windows1254Map = <int, String>{
  0x80: '\u20ac',
  0x82: '\u201a',
  0x83: '\u0192',
  0x84: '\u201e',
  0x85: '\u2026',
  0x86: '\u2020',
  0x87: '\u2021',
  0x88: '\u02c6',
  0x89: '\u2030',
  0x8a: '\u0160',
  0x8b: '\u2039',
  0x8c: '\u0152',
  0x91: '\u2018',
  0x92: '\u2019',
  0x93: '\u201c',
  0x94: '\u201d',
  0x95: '\u2022',
  0x96: '\u2013',
  0x97: '\u2014',
  0x98: '\u02dc',
  0x99: '\u2122',
  0x9a: '\u0161',
  0x9b: '\u203a',
  0x9c: '\u0153',
  0x9f: '\u0178',
  0xd0: '\u011e',
  0xdd: '\u0130',
  0xde: '\u015e',
  0xf0: '\u011f',
  0xfd: '\u0131',
  0xfe: '\u015f',
};





