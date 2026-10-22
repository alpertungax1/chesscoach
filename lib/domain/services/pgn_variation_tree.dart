import 'package:dartchess/dartchess.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';

/// Builds the analysis variation tree from a PGN movetext.
///
/// The tree is keyed by the main-line ply *before* the branch. A variation
/// that replaces move 9 is stored at key 8, which is how the notation widgets
/// draw branches under the previous move. Nested parentheses stay inside the
/// branch instead of being pasted onto the main line.
Map<int, List<VariationNode>> variationTreeFromPgn(String pgn) {
  if (!pgn.contains('(')) {
    return const <int, List<VariationNode>>{};
  }
  try {
    final game = PgnGame.parsePgn(pgn);
    final rule = Rule.fromPgn(game.headers['Variant']) ?? Rule.chess;
    final setup = game.headers['FEN'] == null
        ? Setup.standard
        : Setup.parseFen(game.headers['FEN']!);
    final position = Position.setupPosition(rule, setup);
    return _branches(
      node: game.moves,
      position: position,
      plyBefore: 0,
    );
  } catch (_) {
    return const <int, List<VariationNode>>{};
  }
}

Map<int, List<VariationNode>> _branches({
  required PgnNode<PgnNodeData> node,
  required Position position,
  required int plyBefore,
}) {
  if (node.children.isEmpty) {
    return const <int, List<VariationNode>>{};
  }
  final tree = <int, List<VariationNode>>{};
  final main = node.children.first;
  final sidelines = node.children.skip(1).toList(growable: false);
  if (sidelines.isNotEmpty) {
    tree[plyBefore] = <VariationNode>[
      for (final child in sidelines)
        if (_toNode(child, position, plyBefore + 1) case final variation?)
          variation,
    ];
    if (tree[plyBefore]!.isEmpty) {
      tree.remove(plyBefore);
    }
  }

  final move = position.parseSan(main.data.san);
  if (move == null) {
    return tree;
  }
  final next = position.play(move);
  final nested = _branches(
    node: main,
    position: next,
    plyBefore: plyBefore + 1,
  );
  for (final entry in nested.entries) {
    final existing = tree[entry.key];
    if (existing == null) {
      tree[entry.key] = entry.value;
    } else {
      tree[entry.key] = <VariationNode>[...existing, ...entry.value];
    }
  }
  return tree;
}

VariationNode? _toNode(
  PgnChildNode<PgnNodeData> child,
  Position position,
  int ply,
) {
  final move = position.parseSan(child.data.san);
  if (move == null) {
    return null;
  }
  final (next, san) = position.makeSan(move);
  final parsed = ParsedMove(
    ply: ply,
    san: san,
    uci: move.uci,
    fenBefore: position.fen,
    fenAfter: next.fen,
    whiteMove: position.turn == Side.white,
  );
  final continuations = <VariationNode>[
    for (final grandchild in child.children)
      if (_toNode(grandchild, next, ply + 1) case final continuation?)
        continuation,
  ];
  return VariationNode(move: parsed, variations: continuations);
}
