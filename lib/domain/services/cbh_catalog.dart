import 'package:chesscoach/data/chessbase/cb_database.dart';
import 'package:chesscoach/data/chessbase/cb_game.dart';

const int cbhDirectImportLimit = 250;
const int cbhBrowserPageSize = 12;
const int cbhImportBatchLimit = 200;

class CbhCatalogPage {
  const CbhCatalogPage({
    required this.path,
    required this.basename,
    required this.gameCount,
    required this.playerCount,
    required this.tournamentCount,
    required this.matchCount,
    required this.page,
    required this.pageSize,
    required this.query,
    required this.result,
    required this.eco,
    required this.entries,
  });

  final String path;
  final String basename;
  final int gameCount;
  final int playerCount;
  final int tournamentCount;
  final int matchCount;
  final int page;
  final int pageSize;
  final String query;
  final String result;
  final String eco;
  final List<CbCatalogEntry> entries;

  int get pageCount {
    if (matchCount <= 0) {
      return 1;
    }
    return (matchCount + pageSize - 1) ~/ pageSize;
  }
}

class CbhBrowserSession {
  const CbhBrowserSession({
    required this.page,
    this.selectedIndexes = const <int>[],
    this.isBusy = false,
    this.status,
  });

  final CbhCatalogPage page;
  final List<int> selectedIndexes;
  final bool isBusy;
  final String? status;

  CbhBrowserSession copyWith({
    CbhCatalogPage? page,
    List<int>? selectedIndexes,
    bool? isBusy,
    String? status,
    bool clearStatus = false,
  }) {
    return CbhBrowserSession(
      page: page ?? this.page,
      selectedIndexes: selectedIndexes ?? this.selectedIndexes,
      isBusy: isBusy ?? this.isBusy,
      status: clearStatus ? null : status ?? this.status,
    );
  }
}

bool cbhCatalogTextMatches(CbCatalogEntry entry, String query) {
  final tokens = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((token) => token.isNotEmpty)
      .toList(growable: false);
  if (tokens.isEmpty) {
    return true;
  }
  final haystack = <String>[
    entry.white,
    entry.black,
    entry.event,
    entry.site,
    entry.eco,
    entry.date,
    entry.result,
    entry.round,
  ].join(' ').toLowerCase();
  for (final token in tokens) {
    if (!haystack.contains(token)) {
      return false;
    }
  }
  return true;
}

bool _headerMatches(
  CbGameHeader header, {
  required String result,
  required String eco,
}) {
  if (result.isNotEmpty && header.result != result) {
    return false;
  }
  if (eco.isNotEmpty &&
      !header.eco.code.toLowerCase().startsWith(eco.toLowerCase())) {
    return false;
  }
  return true;
}

CbhCatalogPage readCbCatalogSync({
  required String cbhPath,
  String query = '',
  String result = '',
  String eco = '',
  int page = 0,
  int pageSize = cbhBrowserPageSize,
}) {
  final database = CbDatabase.openIndex(cbhPath);
  final info = database.info();
  final trimmedQuery = query.trim();
  final trimmedResult = result.trim();
  final trimmedEco = eco.trim();
  final safePageSize = pageSize < 1 ? cbhBrowserPageSize : pageSize;
  final safePage = page < 0 ? 0 : page;
  final start = safePage * safePageSize;
  final entries = <CbCatalogEntry>[];
  var matches = 0;

  for (var index = 0; index < database.count; index++) {
    final header = database.header(index);
    if (!_headerMatches(header, result: trimmedResult, eco: trimmedEco)) {
      continue;
    }
    if (trimmedQuery.isEmpty) {
      if (matches >= start && entries.length < safePageSize) {
        entries.add(database.catalogEntry(index));
      }
      matches++;
      continue;
    }
    final entry = database.catalogEntry(index);
    if (!cbhCatalogTextMatches(entry, trimmedQuery)) {
      continue;
    }
    if (matches >= start && entries.length < safePageSize) {
      entries.add(entry);
    }
    matches++;
  }

  final basename = Uri.file(database.basePath).pathSegments.isEmpty
      ? database.basePath
      : Uri.file(database.basePath).pathSegments.last;

  return CbhCatalogPage(
    path: cbhPath,
    basename: basename,
    gameCount: info.games,
    playerCount: info.players,
    tournamentCount: info.tournaments,
    matchCount: matches,
    page: safePage,
    pageSize: safePageSize,
    query: trimmedQuery,
    result: trimmedResult,
    eco: trimmedEco,
    entries: entries,
  );
}

List<int> findCbCatalogIndexesSync({
  required String cbhPath,
  String query = '',
  String result = '',
  String eco = '',
  int limit = cbhImportBatchLimit,
}) {
  final database = CbDatabase.openIndex(cbhPath);
  final trimmedQuery = query.trim();
  final trimmedResult = result.trim();
  final trimmedEco = eco.trim();
  final found = <int>[];
  final cap = limit < 1 ? 1 : limit;
  for (var index = 0; index < database.count && found.length < cap; index++) {
    final header = database.header(index);
    if (!_headerMatches(header, result: trimmedResult, eco: trimmedEco)) {
      continue;
    }
    if (trimmedQuery.isNotEmpty) {
      final entry = database.catalogEntry(index);
      if (!cbhCatalogTextMatches(entry, trimmedQuery)) {
        continue;
      }
    }
    found.add(index);
  }
  return found;
}
