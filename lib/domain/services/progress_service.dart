import 'package:chesscoach/domain/models/analysis_models.dart';

class ProgressService {
  const ProgressService();

  ProgressSnapshot? buildSnapshot(
    List<StoredAnalysisBundle> bundles, {
    required ProgressPeriod period,
  }) {
    final analyzedBundles = bundles
        .where((bundle) => bundle.annotations.isNotEmpty)
        .toList();
    if (analyzedBundles.isEmpty) {
      return null;
    }
    analyzedBundles.sort(
      (a, b) => (a.game.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0))
          .compareTo(
            b.game.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
          ),
    );

    final annotations = analyzedBundles
        .expand((bundle) => bundle.annotations)
        .toList();
    final totalMoves = annotations.length;
    final totalCpl = annotations.fold<int>(
      0,
      (sum, item) => sum + item.centipawnLoss,
    );
    final blunders = annotations
        .where((item) => item.severity == AnnotationSeverity.blunder)
        .length;
    final mistakes = annotations
        .where((item) => item.severity == AnnotationSeverity.mistake)
        .length;
    final distinctOpenings = analyzedBundles
        .map((bundle) => bundle.game.opening?.eco)
        .whereType<String>()
        .toSet()
        .length;

    final phaseAverages = <GamePhase, double>{
      for (final phase in GamePhase.values)
        phase: _averageCplForPhase(annotations, phase),
    };

    final sortedPhases = phaseAverages.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    final trendMetrics = _computeTrendMetrics(analyzedBundles);
    final recommendations = _buildRecommendations(
      weakestPhase: sortedPhases.last.key,
      distinctOpenings: distinctOpenings,
      blunderRate: blunders / totalMoves,
      mistakeRate: mistakes / totalMoves,
    );

    return ProgressSnapshot(
      period: period,
      analyzedGames: analyzedBundles.length,
      totalAnnotatedMoves: totalMoves,
      averageCentipawnLoss: totalCpl / totalMoves,
      blunderRate: blunders / totalMoves,
      mistakeRate: mistakes / totalMoves,
      distinctOpenings: distinctOpenings,
      weakestPhase: sortedPhases.last.key,
      strongestPhase: sortedPhases.first.key,
      trendDelta: trendMetrics.cplDelta,
      blunderTrendDelta: trendMetrics.blunderDelta,
      headline: _buildHeadline(
        period: period,
        trendDelta: trendMetrics.cplDelta,
        weakestPhase: sortedPhases.last.key,
      ),
      recommendations: recommendations,
      trendPoints: _buildTrendPoints(analyzedBundles),
    );
  }

  double _averageCplForPhase(
    List<MoveAnnotation> annotations,
    GamePhase phase,
  ) {
    final phaseMoves = annotations
        .where((item) => item.phase == phase)
        .toList();
    if (phaseMoves.isEmpty) {
      return 0;
    }
    final total = phaseMoves.fold<int>(
      0,
      (sum, item) => sum + item.centipawnLoss,
    );
    return total / phaseMoves.length;
  }

  _TrendMetrics _computeTrendMetrics(List<StoredAnalysisBundle> analyzedBundles) {
    if (analyzedBundles.length < 4) {
      return const _TrendMetrics(cplDelta: 0, blunderDelta: 0);
    }

    final midpoint = analyzedBundles.length ~/ 2;
    final previous = analyzedBundles.take(midpoint).toList();
    final recent = analyzedBundles.skip(midpoint).toList();
    if (recent.isEmpty || previous.isEmpty) {
      return const _TrendMetrics(cplDelta: 0, blunderDelta: 0);
    }

    final recentAverage = _averageBundleCpl(recent);
    final previousAverage = _averageBundleCpl(previous);
    final recentBlunderRate = _averageBlunderRate(recent);
    final previousBlunderRate = _averageBlunderRate(previous);
    return _TrendMetrics(
      cplDelta: previousAverage - recentAverage,
      blunderDelta: previousBlunderRate - recentBlunderRate,
    );
  }

  double _averageBundleCpl(List<StoredAnalysisBundle> bundles) {
    final annotations = bundles.expand((bundle) => bundle.annotations).toList();
    if (annotations.isEmpty) {
      return 0;
    }
    final total = annotations.fold<int>(
      0,
      (sum, item) => sum + item.centipawnLoss,
    );
    return total / annotations.length;
  }

  double _averageBlunderRate(List<StoredAnalysisBundle> bundles) {
    if (bundles.isEmpty) {
      return 0;
    }
    final totalRate = bundles.fold<double>(
      0,
      (sum, bundle) => sum + _blunderRateForBundle(bundle),
    );
    return totalRate / bundles.length;
  }

  double _blunderRateForBundle(StoredAnalysisBundle bundle) {
    if (bundle.annotations.isEmpty) {
      return 0;
    }
    final blunders = bundle.annotations
        .where((item) => item.severity == AnnotationSeverity.blunder)
        .length;
    return blunders / bundle.annotations.length;
  }

  List<ProgressTrendPoint> _buildTrendPoints(List<StoredAnalysisBundle> bundles) {
    final points = bundles.map((bundle) {
      final createdAt = bundle.game.createdAt;
      final label = createdAt == null
          ? bundle.game.title
          : '${createdAt.day.toString().padLeft(2, '0')}/${createdAt.month.toString().padLeft(2, '0')}';
      return ProgressTrendPoint(
        label: label,
        averageCentipawnLoss: _averageBundleCpl(<StoredAnalysisBundle>[bundle]),
        blunderRate: _blunderRateForBundle(bundle),
      );
    }).toList();

    if (points.length <= 8) {
      return points;
    }

    final sampled = <ProgressTrendPoint>[];
    final step = (points.length - 1) / 7;
    for (var i = 0; i < 8; i++) {
      sampled.add(points[(i * step).round()]);
    }
    return sampled;
  }

  String _buildHeadline({
    required ProgressPeriod period,
    required double trendDelta,
    required GamePhase weakestPhase,
  }) {
    final phaseLabel = _phaseLabel(weakestPhase);
    if (trendDelta >= 20) {
      return '${period.label} icinde oyun kalitesi toparlaniyor. En buyuk sonraki kazanc $phaseLabel uzerinde.';
    }
    if (trendDelta <= -20) {
      return '${period.label} icinde kayiplar artmis gorunuyor. Once $phaseLabel istikrarini toparlamak faydali olur.';
    }
    return '${period.label} tarafinda $phaseLabel performansi diger fazlara gore daha kirilgan. Kisa bir odak dongusu ile toparlanabilir.';
  }

  List<String> _buildRecommendations({
    required GamePhase weakestPhase,
    required int distinctOpenings,
    required double blunderRate,
    required double mistakeRate,
  }) {
    final items = <String>[
      '${_phaseLabel(weakestPhase)} icin 3 oyunluk hedef belirle ve her oyun sonrasi kritik pozisyonu tekrar et.',
    ];

    if (blunderRate >= 0.12) {
      items.add(
        'Blunder orani yuksek; analiz sonrasi 5 dakikalik taktik tekrar seansi ekle.',
      );
    } else if (mistakeRate >= 0.18) {
      items.add(
        'Mistake yogunlugu yuksek; hamle oncesi aday hamle kontrol listesi kullan.',
      );
    }

    if (distinctOpenings <= 2) {
      items.add(
        'Acilis havuzu dar; ayni yapida 1 ek yan varyant calisarak repertuari derinlestir.',
      );
    } else {
      items.add(
        'Acilis cesitliligi iyi; en cok kayip ureten ECO kodunu once sabitle.',
      );
    }

    return items;
  }

  String _phaseLabel(GamePhase phase) {
    return switch (phase) {
      GamePhase.opening => 'acilis',
      GamePhase.middlegame => 'orta oyun',
      GamePhase.endgame => 'oyun sonu',
    };
  }
}

class _TrendMetrics {
  const _TrendMetrics({required this.cplDelta, required this.blunderDelta});

  final double cplDelta;
  final double blunderDelta;
}
