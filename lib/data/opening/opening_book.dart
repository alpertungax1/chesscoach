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

  factory OpeningBookEntry.fromJson(Map<String, dynamic> json) => OpeningBookEntry(
        eco: json['eco'] as String,
        name: json['name'] as String,
        variation: json['variation'] as String? ?? '',
        moves: List<String>.from(json['moves'] as List<dynamic>),
      );
}

class OpeningBook {
  const OpeningBook(this.entries);

  final List<OpeningBookEntry> entries;

  static Future<OpeningBook> loadFromAssets() async {
    final source = await rootBundle.loadString('assets/openings/basic_openings.json');
    final payload = jsonDecode(source) as List<dynamic>;
    return OpeningBook(
      payload
          .map((item) => OpeningBookEntry.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(),
    );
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

