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

  static const OpeningBook builtIn = OpeningBook(
    <OpeningBookEntry>[
      OpeningBookEntry(
        eco: 'C50',
        name: 'Italyan Oyunu',
        variation: 'Sakin varyant',
        moves: <String>['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4', 'f8c5'],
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
        variation: 'Acik varyant',
        moves: <String>['e2e4', 'c7c5'],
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
        variation: 'Ana varyant',
        moves: <String>['d2d4', 'd7d5', 'c2c4'],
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
      if (moves.length < entry.moves.length) {
        continue;
      }

      var matched = true;
      for (var i = 0; i < entry.moves.length; i++) {
        if (entry.moves[i] != moves[i]) {
          matched = false;
          break;
        }
      }

      if (matched && entry.moves.length > bestDepth) {
        best = entry;
        bestDepth = entry.moves.length;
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
