import 'package:chesscoach/domain/models/analysis_models.dart';

class ProgressService {
  const ProgressService();

  Map<ProgressPeriod, ProgressSnapshot?> buildSnapshots(
    List<StoredAnalysisBundle> bundles, {
    DateTime? now,
  }) {
    final normalized = _normalizedBundles(bundles);
    final referenceTime = now ?? DateTime.now();
    return <ProgressPeriod, ProgressSnapshot?>{
      for (final period in ProgressPeriod.values)
        period: buildSnapshot(
          normalized,
          period: period,
          now: referenceTime,
        ),
    };
  }

  ProgressSnapshot? buildSnapshot(
    List<StoredAnalysisBundle> bundles, {
    required ProgressPeriod period,
    DateTime? now,
  }) {
    final referenceTime = now ?? DateTime.now();
    final filteredBundles = _filterBundlesForPeriod(
      _normalizedBundles(bundles),
      period: period,
      now: referenceTime,
    );
    if (filteredBundles.isEmpty) {
      return null;
    }

    final annotations =
        filteredBundles.expand((bundle) => bundle.annotations).toList();
    final totalMoves = annotations.length;
    if (totalMoves == 0) {
      return null;
    }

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
    final distinctOpenings = filteredBundles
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

    final trendMetrics = _computeTrendMetrics(filteredBundles);
    final recommendations = _buildRecommendations(
      weakestPhase: sortedPhases.last.key,
      distinctOpenings: distinctOpenings,
      blunderRate: blunders / totalMoves,
      mistakeRate: mistakes / totalMoves,
      cplDelta: trendMetrics.cplDelta,
    );
    final windowStart = filteredBundles.first.game.createdAt ?? referenceTime;
    final windowEnd = filteredBundles.last.game.createdAt ?? referenceTime;

    return ProgressSnapshot(
      period: period,
      analyzedGames: filteredBundles.length,
      totalAnnotatedMoves: totalMoves,
      averageCentipawnLoss: totalCpl / totalMoves,
      blunderRate: blunders / totalMoves,
      mistakeRate: mistakes / totalMoves,
      distinctOpenings: distinctOpenings,
      weakestPhase: sortedPhases.last.key,
      strongestPhase: sortedPhases.first.key,
      trendDelta: trendMetrics.cplDelta,
      blunderTrendDelta: trendMetrics.blunderDelta,
      windowStart: windowStart,
      windowEnd: windowEnd,
      headline: _buildHeadline(
        period: period,
        trendDelta: trendMetrics.cplDelta,
        weakestPhase: sortedPhases.last.key,
      ),
      recommendations: recommendations,
      trendPoints: _buildTrendPoints(filteredBundles),
    );
  }

  List<StoredAnalysisBundle> _normalizedBundles(
    List<StoredAnalysisBundle> bundles,
  ) {
    final analyzedBundles =
        bundles.where((bundle) => bundle.annotations.isNotEmpty).toList();
    analyzedBundles.sort((a, b) {
      final aTime = a.game.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.game.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aTime.compareTo(bTime);
    });
    return analyzedBundles;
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

  double _averageCplForPhase(
    List<MoveAnnotation> annotations,
    GamePhase phase,
  ) {
    final phaseMoves =
        annotations.where((item) => item.phase == phase).toList();
    if (phaseMoves.isEmpty) {
      return 0;
    }
    final total = phaseMoves.fold<int>(
      0,
      (sum, item) => sum + item.centipawnLoss,
    );
    return total / phaseMoves.length;
  }

  _TrendMetrics _computeTrendMetrics(
      List<StoredAnalysisBundle> analyzedBundles) {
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

  List<ProgressTrendPoint> _buildTrendPoints(
      List<StoredAnalysisBundle> bundles) {
    if (bundles.length <= 8) {
      return bundles
          .map(
            (bundle) =>
                _buildTrendPointForBucket(<StoredAnalysisBundle>[bundle]),
          )
          .toList();
    }

    final bucketSize = (bundles.length / 8).ceil();
    final trendPoints = <ProgressTrendPoint>[];
    for (var start = 0; start < bundles.length; start += bucketSize) {
      final end = (start + bucketSize) > bundles.length
          ? bundles.length
          : start + bucketSize;
      trendPoints.add(_buildTrendPointForBucket(bundles.sublist(start, end)));
    }
    return trendPoints;
  }

  ProgressTrendPoint _buildTrendPointForBucket(
      List<StoredAnalysisBundle> bucket) {
    final firstGame = bucket.first.game;
    final lastGame = bucket.last.game;
    final firstDate =
        firstGame.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final lastDate = lastGame.createdAt ?? firstDate;

    return ProgressTrendPoint(
      label: _buildBucketLabel(firstDate, lastDate),
      timestamp: lastDate,
      gamesCount: bucket.length,
      averageCentipawnLoss: _averageBundleCpl(bucket),
      blunderRate: _averageBlunderRate(bucket),
    );
  }

  String _buildBucketLabel(DateTime start, DateTime end) {
    final startDay = start.day.toString().padLeft(2, '0');
    final startMonth = start.month.toString().padLeft(2, '0');
    final endDay = end.day.toString().padLeft(2, '0');
    final endMonth = end.month.toString().padLeft(2, '0');
    if (start.year == end.year &&
        start.month == end.month &&
        start.day == end.day) {
      return '$startDay/$startMonth';
    }
    return '$startDay/$startMonth-$endDay/$endMonth';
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
    required double cplDelta,
  }) {
    final items = <String>[
      '${_phaseLabel(weakestPhase)} icin 3 oyunluk hedef belirle ve her oyun sonrasi kritik pozisyonu tekrar et.',
    ];

    if (cplDelta <= -15) {
      items.add(
        'Son pencerede karar kalitesi geriliyor; hamle once 10 saniyelik aday hamle duragi ekle.',
      );
    } else if (blunderRate >= 0.12) {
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

    return items.take(3).toList();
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
