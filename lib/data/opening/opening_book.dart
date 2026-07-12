import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';

class OpeningBookEntry {
  const OpeningBookEntry({
    required this.eco,
    required this.name,
    required this.variation,
    required this.moves,
  });

  final String eco;
  final String name;
  final String variation;
  final List<String> moves;

  factory OpeningBookEntry.fromJson(Map<String, dynamic> json) =>
      OpeningBookEntry(
        eco: json['eco'] as String,
        name: json['name'] as String,
        variation: json['variation'] as String? ?? '',
        moves: List<String>.from(json['moves'] as List<dynamic>),
      );
}

class OpeningBook {
  const OpeningBook(this.entries);

  final List<OpeningBookEntry> entries;

  /// Compact built-in fallback when asset load fails (full set lives in JSON).
  static const OpeningBook builtIn = OpeningBook(
    <OpeningBookEntry>[
      OpeningBookEntry(
        eco: 'C50',
        name: 'Italyan Oyunu',
        variation: 'Giuoco Piano',
        moves: <String>['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4', 'f8c5'],
      ),
      OpeningBookEntry(
        eco: 'C60',
        name: 'Ispanyol Acilisi',
        variation: 'Ruy Lopez',
        moves: <String>['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1b5'],
      ),
      OpeningBookEntry(
        eco: 'B10',
        name: 'Caro-Kann Savunmasi',
        variation: 'Ana varyant',
        moves: <String>['e2e4', 'c7c6'],
      ),
      OpeningBookEntry(
        eco: 'B20',
        name: 'Sicilya Savunmasi',
        variation: 'Temel',
        moves: <String>['e2e4', 'c7c5'],
      ),
      OpeningBookEntry(
        eco: 'C00',
        name: 'Fransiz Savunmasi',
        variation: 'Temel',
        moves: <String>['e2e4', 'e7e6'],
      ),
      OpeningBookEntry(
        eco: 'D02',
        name: 'Vezir piyonu oyunu',
        variation: 'Londra Sistemi',
        moves: <String>['d2d4', 'd7d5', 'c1f4'],
      ),
      OpeningBookEntry(
        eco: 'D06',
        name: 'Vezir Gambiti',
        variation: 'Temel',
        moves: <String>['d2d4', 'd7d5', 'c2c4'],
      ),
      OpeningBookEntry(
        eco: 'E60',
        name: 'Kral Hint Savunmasi',
        variation: 'Temel',
        moves: <String>['d2d4', 'g8f6', 'c2c4', 'g7g6'],
      ),
      OpeningBookEntry(
        eco: 'A10',
        name: 'Ingiliz Acilisi',
        variation: 'Temel',
        moves: <String>['c2c4'],
      ),
    ],
  );

  static Future<OpeningBook> loadFromAssets() async {
    final source =
        await rootBundle.loadString('assets/openings/basic_openings.json');
    final payload = jsonDecode(source) as List<dynamic>;
    return OpeningBook(
      payload
          .map((item) =>
              OpeningBookEntry.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(),
    );
  }

  static Future<OpeningBook> loadOrBuiltIn() async {
    try {
      return await loadFromAssets();
    } catch (_) {
      return builtIn;
    }
  }

  OpeningMatch? match(List<String> moves) {
    OpeningBookEntry? best;
    var bestDepth = 0;
    for (final entry in entries) {
      // Longest matching prefix (entry may be longer than played moves).
      final maxCompare = moves.length < entry.moves.length
          ? moves.length
          : entry.moves.length;
      if (maxCompare == 0) {
        continue;
      }

      var matchedDepth = 0;
      for (var i = 0; i < maxCompare; i++) {
        if (entry.moves[i] != moves[i]) {
          break;
        }
        matchedDepth = i + 1;
      }

      // Require the full entry OR a meaningful prefix of at least 2 plies
      // when the game is still shorter than the entry.
      final fullMatch = matchedDepth == entry.moves.length;
      final partialOk = moves.length < entry.moves.length &&
          matchedDepth == moves.length &&
          matchedDepth >= 2;
      if ((fullMatch || partialOk) && matchedDepth > bestDepth) {
        best = entry;
        bestDepth = matchedDepth;
      }
    }

    if (best == null) {
      return null;
    }

    return OpeningMatch(
      name: best.name,
      variation: best.variation,
      eco: best.eco,
      moveDepth: bestDepth,
    );
  }
}
