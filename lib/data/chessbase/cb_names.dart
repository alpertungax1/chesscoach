/// Fixed-record name tables: `.cbp` (players), `.cbt` (tournaments) and
/// `.cbe` (places / sources).
///
/// All three share one layout:
///
///   header 32 bytes: { u32 count, u32 version, u32 magic, u32 textWidth }
///   record = 9 fixed bytes + `textWidth` bytes of text
///
/// The text area is split into fixed-width, NUL-terminated fields padded with
/// 0xFE. Text is encoded as Windows-1252 by ChessBase.
library;

import 'dart:typed_data';

const int _nameHeaderSize = 32;
const int _nameMagic = 0x499602D2;

/// Windows-1252 bytes 0x80..0x9F. 0xA0..0xFF are identical to Latin-1.
const Map<int, int> _cp1252High = <int, int>{
  0x80: 0x20AC,
  0x82: 0x201A,
  0x83: 0x0192,
  0x84: 0x201E,
  0x85: 0x2026,
  0x86: 0x2020,
  0x87: 0x2021,
  0x88: 0x02C6,
  0x89: 0x2030,
  0x8A: 0x0160,
  0x8B: 0x2039,
  0x8C: 0x0152,
  0x8E: 0x017D,
  0x91: 0x2018,
  0x92: 0x2019,
  0x93: 0x201C,
  0x94: 0x201D,
  0x95: 0x2022,
  0x96: 0x2013,
  0x97: 0x2014,
  0x98: 0x02DC,
  0x99: 0x2122,
  0x9A: 0x0161,
  0x9B: 0x203A,
  0x9C: 0x0153,
  0x9E: 0x017E,
  0x9F: 0x0178,
};

/// Decode Windows-1252 bytes without depending on a platform codec.
String decodeCbCp1252(Uint8List bytes) {
  final buffer = StringBuffer();
  for (final byte in bytes) {
    final mapped = _cp1252High[byte];
    if (mapped != null) {
      buffer.writeCharCode(mapped);
    } else if (byte == 0x81 ||
        byte == 0x8D ||
        byte == 0x8F ||
        byte == 0x90 ||
        byte == 0x9D) {
      // Undefined code points in CP1252.
      buffer.write('\uFFFD');
    } else {
      buffer.writeCharCode(byte);
    }
  }
  return buffer.toString();
}

class CbNameRecord {
  const CbNameRecord({
    required this.index,
    required this.surname,
    required this.firstName,
    required this.tournament,
    required this.place,
  });

  final int index;
  final String surname;
  final String firstName;
  final String tournament;
  final String place;
}

class CbNameTable {
  const CbNameTable({
    required this.count,
    required this.version,
    required this.textWidth,
    required this.magicOk,
    required this.sizeOk,
    required this.records,
  });

  final int count;
  final int version;
  final int textWidth;
  final bool magicOk;
  final bool sizeOk;
  final List<CbNameRecord> records;
}

int _le32(Uint8List bytes, int offset) =>
    bytes[offset] |
    (bytes[offset + 1] << 8) |
    (bytes[offset + 2] << 16) |
    (bytes[offset + 3] << 24);

String _readField(
  Uint8List record,
  int start,
  int length,
) {
  var end = start;
  final limit = start + length;
  while (end < limit && record[end] != 0) {
    end++;
  }
  var stop = end;
  while (
      stop > start && (record[stop - 1] == 0xFE || record[stop - 1] == 0x20)) {
    stop--;
  }
  final bytes = Uint8List.sublistView(record, start, stop);
  return decodeCbCp1252(bytes).trim();
}

CbNameTable readCbNameTable(Uint8List bytes, String extension) {
  final isPlayers = extension == '.cbp';
  final isTournaments = extension == '.cbt';
  final isPlaces = extension == '.cbe';
  if (!isPlayers && !isTournaments && !isPlaces) {
    throw ArgumentError('unknown name table $extension');
  }
  if (bytes.length < _nameHeaderSize) {
    return const CbNameTable(
      count: 0,
      version: 0,
      textWidth: 0,
      magicOk: false,
      sizeOk: false,
      records: <CbNameRecord>[],
    );
  }
  final count = _le32(bytes, 0);
  final version = _le32(bytes, 4);
  final magic = _le32(bytes, 8);
  final textWidth = _le32(bytes, 12);
  final recordSize = 9 + textWidth;
  if (recordSize <= 0) {
    return CbNameTable(
      count: count,
      version: version,
      textWidth: textWidth,
      magicOk: magic == _nameMagic,
      sizeOk: false,
      records: const <CbNameRecord>[],
    );
  }
  final expected = _nameHeaderSize + count * recordSize;
  final usable = count < (bytes.length - _nameHeaderSize) ~/ recordSize
      ? count
      : (bytes.length - _nameHeaderSize) ~/ recordSize;
  final records = <CbNameRecord>[];
  for (var index = 0; index < usable; index++) {
    final offset = _nameHeaderSize + index * recordSize;
    final record = Uint8List.sublistView(bytes, offset, offset + recordSize);
    var fieldStart = 9;
    String surname = '';
    String firstName = '';
    String tournament = '';
    String place = '';
    if (isPlayers) {
      surname = _readField(record, fieldStart, 30);
      fieldStart += 30;
      firstName = _readField(record, fieldStart, 28);
    } else if (isTournaments) {
      tournament = _readField(record, fieldStart, 40);
      fieldStart += 40;
      place = _readField(record, fieldStart, 50);
    } else {
      place = _readField(record, fieldStart, 63);
    }
    records.add(CbNameRecord(
      index: index,
      surname: surname,
      firstName: firstName,
      tournament: tournament,
      place: place,
    ));
  }
  return CbNameTable(
    count: count,
    version: version,
    textWidth: textWidth,
    magicOk: magic == _nameMagic,
    sizeOk: bytes.length == expected,
    records: records,
  );
}

/// "Surname, First" (ChessBase display form).
String cbPlayerName(CbNameRecord? record) {
  if (record == null) {
    return '';
  }
  if (record.firstName.isEmpty) {
    return record.surname;
  }
  return '${record.surname}, ${record.firstName}';
}

/// "Tournament, Place", collapsing duplicates.
String cbTournamentName(CbNameRecord? record) {
  if (record == null) {
    return '';
  }
  if (record.tournament.isNotEmpty &&
      record.place.isNotEmpty &&
      record.tournament != record.place) {
    return '${record.tournament}, ${record.place}';
  }
  return record.tournament.isNotEmpty ? record.tournament : record.place;
}
