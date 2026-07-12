import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/util/player_side_filter.dart';

class OpeningIntelligenceService {
  const OpeningIntelligenceService();

  OpeningProfileSnapshot? buildSnapshot(
    List<StoredAnalysisBundle> bundles, {
    required ProgressPeriod period,
    DateTime? now,
    String? playerUsername,
  }) {
    final referenceTime = now ?? DateTime.now();
    final filtered = _filterBundlesForPeriod(
      bundles.where((bundle) => bundle.game.opening != null).toList(),
      period: period,
      now: referenceTime,
    );
    if (filtered.isEmpty) {
      return null;
    }

    final grouped = <String, List<StoredAnalysisBundle>>{};
    for (final bundle in filtered) {
      final opening = bundle.game.opening!;
      final key = '${opening.eco}|${opening.displayName}';
      grouped.putIfAbsent(key, () => <StoredAnalysisBundle>[]).add(bundle);
    }

    final entries = grouped.entries.map((entry) {
      final first = entry.value.first.game.opening!;
      // Only opening-phase moves count toward opening strength.
      final annotations = entry.value
          .expand(
            (bundle) => PlayerSideFilter.filterAnnotations(
              game: bundle.game,
              annotations: bundle.annotations,
              playerUsername: playerUsername,
            ),
          )
          .where((item) => item.phase == GamePhase.opening)
          .toList();
      final totalCpl =
          annotations.fold<int>(0, (sum, item) => sum + item.centipawnLoss);
      final totalMoves = annotations.length;
      final blunders = annotations
          .where((item) => item.severity == AnnotationSeverity.blunder)
          .length;

      return OpeningStanding(
        eco: first.eco,
        openingName: first.localizedDisplayName,
        gamesCount: entry.value.length,
        averageCentipawnLoss: totalMoves == 0 ? 0 : totalCpl / totalMoves,
        blunderRate: totalMoves == 0 ? 0 : blunders / totalMoves,
      );
    }).toList()
      ..sort((a, b) {
        final frequencyCompare = b.gamesCount.compareTo(a.gamesCount);
        if (frequencyCompare != 0) {
          return frequencyCompare;
        }
        return a.averageCentipawnLoss.compareTo(b.averageCentipawnLoss);
      });

    final weakest = entries
        .where((entry) => entry.gamesCount >= 1)
        .fold<OpeningStanding?>(null, (current, entry) {
      if (current == null) {
        return entry;
      }
      return entry.averageCentipawnLoss > current.averageCentipawnLoss
          ? entry
          : current;
    });

    final primaryShare =
        entries.isEmpty ? 0.0 : entries.first.gamesCount / filtered.length;

    return OpeningProfileSnapshot(
      period: period,
      analyzedGames: filtered.length,
      distinctOpenings: entries.length,
      topOpenings: entries.take(3).toList(),
      weakestOpening: weakest,
      repertoireTree: _buildRepertoireTree(filtered),
      headline: _buildHeadline(
        primaryShare: primaryShare,
        weakestOpening: weakest,
        period: period,
      ),
      recommendations: _buildRecommendations(
        entries: entries,
        primaryShare: primaryShare,
        weakestOpening: weakest,
      ),
    );
  }

  List<StoredAnalysisBundle> _filterBundlesForPeriod(
    List<StoredAnalysisBundle> bundles, {
    required ProgressPeriod period,
    required DateTime now,
  }) {
    final lookback = period.lookback;
    if (lookback == null) {
      return bundles;
    }

    final cutoff = now.subtract(lookback);
    return bundles.where((bundle) {
      final createdAt = bundle.game.createdAt;
      return createdAt != null && !createdAt.isBefore(cutoff);
    }).toList();
  }

  String _buildHeadline({
    required double primaryShare,
    required OpeningStanding? weakestOpening,
    required ProgressPeriod period,
  }) {
    if (weakestOpening == null) {
      return '${period.label} icin acilis verisi sinirli ama repertuar okunmaya basladi.';
    }
    if (primaryShare >= 0.6) {
      return '${period.label} icinde repertuar tek bir cizgiye yaslaniyor. ${weakestOpening.openingName} su an en pahali acilis.';
    }
    if (weakestOpening.averageCentipawnLoss >= 90) {
      return '${period.label} icinde ${weakestOpening.openingName} erken kayip uretmis. Bu varyant ilk odak olmali.';
    }
    return '${period.label} icinde repertuar dengeli gorunuyor. ${weakestOpening.openingName} yine de ekstra calisma isteyebilir.';
  }

  List<String> _buildRecommendations({
    required List<OpeningStanding> entries,
    required double primaryShare,
    required OpeningStanding? weakestOpening,
  }) {
    final items = <String>[];

    if (weakestOpening != null) {
      items.add(
        '${weakestOpening.eco} ${weakestOpening.openingName} icin 3 model oyun ve 1 kisa varyant notu cikar.',
      );
    }

    if (primaryShare >= 0.6 && entries.isNotEmpty) {
      items.add(
        'Tek ana acilisa fazla bagimlilik var; ayni yapida bir yan varyant ekleyerek repertuar riskini azalt.',
      );
    } else if (entries.length <= 2) {
      items.add(
        'Repertuar havuzu dar gorunuyor; beyaz veya siyah icin 1 ek tamamlayici acilis sec.',
      );
    }

    OpeningStanding? highRiskOpening;
    for (final entry in entries) {
      if (entry.blunderRate >= 0.10) {
        highRiskOpening = entry;
        break;
      }
    }
    if (highRiskOpening != null) {
      items.add(
        '${highRiskOpening.openingName} icinde agir hata orani yuksek; teori cikis hamlesini ayri tekrar et.',
      );
    }

    if (items.isEmpty && entries.isNotEmpty) {
      items.add(
        '${entries.first.openingName} ana cizgisinde tipik planlari notlayip tekrar oyunu oynayarak pekistir.',
      );
    }

    return items.take(3).toList();
  }

  List<OpeningTreeNode> _buildRepertoireTree(
      List<StoredAnalysisBundle> bundles) {
    final root = <String, _MutableOpeningTreeNode>{};

    for (final bundle in bundles) {
      final moves = bundle.game.moves.take(6).toList();
      var currentLevel = root;

      for (final move in moves) {
        final key = move.san;
        final node = currentLevel.putIfAbsent(
          key,
          () => _MutableOpeningTreeNode(move: move.san),
        );
        node.frequency += 1;
        currentLevel = node.children;
      }
    }

    final nodes = root.values.map(_toImmutableNode).toList()
      ..sort((a, b) => b.frequency.compareTo(a.frequency));
    return nodes.take(3).toList();
  }

  OpeningTreeNode _toImmutableNode(_MutableOpeningTreeNode node) {
    final children = node.children.values.map(_toImmutableNode).toList()
      ..sort((a, b) => b.frequency.compareTo(a.frequency));
    return OpeningTreeNode(
      move: node.move,
      frequency: node.frequency,
      children: children.take(3).toList(),
    );
  }
}

class _MutableOpeningTreeNode {
  _MutableOpeningTreeNode({required this.move});

  final String move;
  int frequency = 0;
  final Map<String, _MutableOpeningTreeNode> children = {};
}
