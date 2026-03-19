import 'package:collection/collection.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';

class ProfileCoachService {
  const ProfileCoachService();

  ProfileCoachSnapshot? buildSnapshot({
    required List<StoredAnalysisBundle> bundles,
    required ProgressSnapshot? progress,
    required OpeningProfileSnapshot? opening,
    required WeeklyTrainingPlan? trainingPlan,
    required PuzzleFocusSnapshot? puzzleFocus,
  }) {
    final analyzedBundles = bundles
        .where((bundle) => bundle.annotations.isNotEmpty)
        .toList(growable: false);
    if (analyzedBundles.isEmpty) {
      return null;
    }

    final annotations = analyzedBundles
        .expand((bundle) => bundle.annotations)
        .toList(growable: false);
    if (annotations.isEmpty) {
      return null;
    }

    final phaseBuckets =
        groupBy<MoveAnnotation, GamePhase>(annotations, (item) => item.phase);
    final weakestPhase = progress?.weakestPhase ??
        _phaseAverageLoss(phaseBuckets)
            .entries
            .sorted((a, b) => a.value.compareTo(b.value))
            .last
            .key;
    final strongestPhase = progress?.strongestPhase ??
        _phaseAverageLoss(phaseBuckets)
            .entries
            .sorted((a, b) => a.value.compareTo(b.value))
            .first
            .key;
    final severityBuckets = groupBy<MoveAnnotation, AnnotationSeverity>(
      annotations,
      (item) => item.severity,
    );
    final blunderRate = progress?.blunderRate ??
        ((severityBuckets[AnnotationSeverity.blunder]?.length ?? 0) /
            annotations.length);
    final mistakeRate = progress?.mistakeRate ??
        ((severityBuckets[AnnotationSeverity.mistake]?.length ?? 0) /
            annotations.length);

    final recurringMistakes = _buildRecurringMistakes(
      progress: progress,
      opening: opening,
      weakestPhase: weakestPhase,
      blunderRate: blunderRate,
      mistakeRate: mistakeRate,
      annotations: annotations,
    );
    final strengths = _buildStrengths(
      progress: progress,
      strongestPhase: strongestPhase,
      opening: opening,
      analyzedBundles: analyzedBundles,
    );
    final openingAdvice = _buildOpeningAdvice(opening);
    final gameAdvice = _buildGameAdvice(
      weakestPhase: weakestPhase,
      blunderRate: blunderRate,
      mistakeRate: mistakeRate,
      progress: progress,
      annotations: annotations,
    );
    final trainingBlueprint = _buildTrainingBlueprint(
      trainingPlan: trainingPlan,
      puzzleFocus: puzzleFocus,
    );
    final specialFocus = _buildSpecialFocus(
      weakestPhase: weakestPhase,
      opening: opening,
      puzzleFocus: puzzleFocus,
    );

    return ProfileCoachSnapshot(
      analyzedGames: analyzedBundles.length,
      totalAnnotatedMoves: annotations.length,
      headline: _buildHeadline(
        analyzedGames: analyzedBundles.length,
        weakestPhase: weakestPhase,
        opening: opening,
      ),
      playerProfile: _buildPlayerProfile(
        progress: progress,
        weakestPhase: weakestPhase,
        strongestPhase: strongestPhase,
        opening: opening,
      ),
      overallAssessment: _buildOverallAssessment(
        progress: progress,
        weakestPhase: weakestPhase,
        strongestPhase: strongestPhase,
        opening: opening,
        blunderRate: blunderRate,
      ),
      recurringMistakes: recurringMistakes,
      strengths: strengths,
      openingAdvice: openingAdvice,
      gameAdvice: gameAdvice,
      trainingBlueprint: trainingBlueprint,
      specialFocus: specialFocus,
      confidenceNote: analyzedBundles.length < 4
          ? 'Profil raporu erken asamada. Daha fazla analiz geldikce tavsiyeler keskinlesecek.'
          : 'Profil raporu tum analizli oyunlardaki ortak kaliplari birlestirerek uretiliyor.',
    );
  }

  Map<GamePhase, double> _phaseAverageLoss(
    Map<GamePhase, List<MoveAnnotation>> buckets,
  ) {
    return <GamePhase, double>{
      for (final phase in GamePhase.values)
        phase: () {
          final items = buckets[phase] ?? const <MoveAnnotation>[];
          if (items.isEmpty) {
            return 0.0;
          }
          final total = items.fold<int>(
            0,
            (sum, item) => sum + item.centipawnLoss,
          );
          return total / items.length;
        }(),
    };
  }

  List<String> _buildRecurringMistakes({
    required ProgressSnapshot? progress,
    required OpeningProfileSnapshot? opening,
    required GamePhase weakestPhase,
    required double blunderRate,
    required double mistakeRate,
    required List<MoveAnnotation> annotations,
  }) {
    final items = <String>[
      'Tekrarlayan ana kirilma ${_phaseLabel(weakestPhase).toLowerCase()} tarafinda birikiyor.',
      if (opening?.weakestOpening != null)
        '${opening!.weakestOpening!.openingName} cikislarinda erken kalite kaybi tekrar ediyor.',
      if (blunderRate >= 0.08)
        'Agir hata yogunlugu yuksek; hamle oncesi tehdit kontrolu atlaniyor.',
      if (mistakeRate >= 0.16)
        'Aday hamle seciminde plansiz veya acele kararlar tekrar ediyor.',
    ];

    final recurringTheme = _recurringTheme(annotations);
    if (recurringTheme != null) {
      items.add(recurringTheme);
    }

    if ((progress?.trendDelta ?? 0) < 0) {
      items.add(
        'Son donemde CPL geriye gidiyor; kritik pozisyonlari oyundan sonra yeniden kurmak gerekli.',
      );
    }
    return items.take(4).toList();
  }

  List<String> _buildStrengths({
    required ProgressSnapshot? progress,
    required GamePhase strongestPhase,
    required OpeningProfileSnapshot? opening,
    required List<StoredAnalysisBundle> analyzedBundles,
  }) {
    final items = <String>[
      '${_phaseLabel(strongestPhase)} tarafi su an en stabil bolge gibi gorunuyor.',
      if ((progress?.trendDelta ?? 0) > 0)
        'Genel karar kalitesi son oyunlarda toparlanma isareti veriyor.',
      if (opening?.topOpenings.isNotEmpty ?? false)
        '${opening!.topOpenings.first.openingName} repertuarda en oturmus cizgi olarak one cikiyor.',
      if (analyzedBundles.length >= 8)
        'Yeterli analiz hacmi olustu; artik calisma plani veriyle desteklenebiliyor.',
    ];
    return items.take(3).toList();
  }

  List<String> _buildOpeningAdvice(OpeningProfileSnapshot? opening) {
    if (opening == null) {
      return const <String>[
        'Acilis tavsiyesi icin biraz daha analizli oyuna ihtiyac var.',
      ];
    }

    final items = <String>[
      if (opening.weakestOpening != null)
        '${opening.weakestOpening!.eco} ${opening.weakestOpening!.openingName} icin 2 model oyun ve kisa varyant notu cikar.',
      ...opening.recommendations,
    ];
    return items.take(3).toList();
  }

  List<String> _buildGameAdvice({
    required GamePhase weakestPhase,
    required double blunderRate,
    required double mistakeRate,
    required ProgressSnapshot? progress,
    required List<MoveAnnotation> annotations,
  }) {
    final items = <String>[
      'Her hamleden once rakibin tehditlerini bir cumleyle adlandir.',
      switch (weakestPhase) {
        GamePhase.opening =>
          'Acilista gelisim, merkez ve sah guvenligini bozan hamleleri gerekcesiz tekrarlama.',
        GamePhase.middlegame =>
          'Orta oyunda en kotu tasini iyilestirmeden taktik zorlama arama.',
        GamePhase.endgame =>
          'Oyun sonunda piyon yapisi ve sah aktivitesini her pozisyonda oncele.',
      },
      if (blunderRate >= 0.08)
        'Zorunlu olmayan taktik karmasalara girmeden once aday hamle kontrol listesi kullan.',
      if (mistakeRate >= 0.16)
        'Karar oncesi en az iki aday hamleyi kisa karsilastir.',
    ];

    final topLoss = annotations
        .sorted((a, b) => b.centipawnLoss.compareTo(a.centipawnLoss))
        .firstOrNull;
    if (topLoss != null) {
      items.add(
        '${_moveStepFromPly(topLoss.ply)}. hamledeki kirilim tipini tekrar tahtada oyna ve nedenini not et.',
      );
    }

    if ((progress?.recommendations.isNotEmpty ?? false)) {
      items.add(progress!.recommendations.first);
    }
    return items.take(4).toList();
  }

  List<String> _buildTrainingBlueprint({
    required WeeklyTrainingPlan? trainingPlan,
    required PuzzleFocusSnapshot? puzzleFocus,
  }) {
    final items = <String>[
      if (trainingPlan?.sessions.isNotEmpty ?? false)
        ...trainingPlan!.sessions
            .take(3)
            .map((session) => '${session.title}: ${session.drill}'),
      if (puzzleFocus?.items.isNotEmpty ?? false)
        'Puzzle odagi: ${puzzleFocus!.items.first.drill}',
    ];
    if (items.isEmpty) {
      items.add(
        'Yeni analizli oyunlar geldikce burada otomatik antrenman plani olusacak.',
      );
    }
    return items.take(4).toList();
  }

  List<String> _buildSpecialFocus({
    required GamePhase weakestPhase,
    required OpeningProfileSnapshot? opening,
    required PuzzleFocusSnapshot? puzzleFocus,
  }) {
    final items = <String>[
      '${_phaseLabel(weakestPhase)} odagi bu donemin birinci onceligi.',
      if (opening?.weakestOpening != null)
        'Ozel acilis odagi: ${opening!.weakestOpening!.openingName}.',
      if (puzzleFocus?.items.isNotEmpty ?? false)
        'Taktik odagi: ${puzzleFocus!.items.first.title}.',
    ];
    return items.take(3).toList();
  }

  String _buildHeadline({
    required int analyzedGames,
    required GamePhase weakestPhase,
    required OpeningProfileSnapshot? opening,
  }) {
    if (opening?.weakestOpening != null) {
      return '$analyzedGames analizli oyuna gore ana kirilma ${_phaseLabel(weakestPhase).toLowerCase()} ve ${opening!.weakestOpening!.openingName.toLowerCase()} etrafinda toplaniyor.';
    }
    return '$analyzedGames analizli oyuna gore oyuncu profili en cok ${_phaseLabel(weakestPhase).toLowerCase()} tarafinda destek istiyor.';
  }

  String _buildPlayerProfile({
    required ProgressSnapshot? progress,
    required GamePhase weakestPhase,
    required GamePhase strongestPhase,
    required OpeningProfileSnapshot? opening,
  }) {
    final trend = (progress?.trendDelta ?? 0) > 0 ? 'toparlanan' : 'dalgali';
    final openingLabel =
        opening?.weakestOpening?.openingName ?? 'acilis tercihlerine';
    return '$trend bir oyuncu profili var; ${_phaseLabel(strongestPhase).toLowerCase()} tarafi daha guvenli, ${_phaseLabel(weakestPhase).toLowerCase()} ve $openingLabel ise daha fazla rehberlik istiyor.';
  }

  String _buildOverallAssessment({
    required ProgressSnapshot? progress,
    required GamePhase weakestPhase,
    required GamePhase strongestPhase,
    required OpeningProfileSnapshot? opening,
    required double blunderRate,
  }) {
    final trend = (progress?.trendDelta ?? 0) > 0
        ? 'Son oyunlarda kalite artisi var.'
        : 'Son oyunlarda kalite dalgalaniyor.';
    final blunderNote = blunderRate >= 0.08
        ? 'Agir hata frekansi hala ciddi bir yuk olusturuyor.'
        : 'Agir hata frekansi kontrol edilebilir seviyede.';
    final openingNote = opening?.weakestOpening == null
        ? 'Acilis tavsiyesi su an genel prensip seviyesinde kaliyor.'
        : '${opening!.weakestOpening!.openingName} bu profilin en net ozel calisma alani.';
    return '$trend En guclu alan ${_phaseLabel(strongestPhase).toLowerCase()}, en kirilgan alan ${_phaseLabel(weakestPhase).toLowerCase()}. $blunderNote $openingNote';
  }

  String? _recurringTheme(List<MoveAnnotation> annotations) {
    final notes = annotations
        .map((item) => item.note.toLowerCase())
        .where((item) => item.trim().isNotEmpty)
        .toList(growable: false);
    final themes = <String, int>{
      'sah guvenligi': notes.where((item) => item.contains('sah')).length,
      'taktik tarama': notes
          .where(
            (item) =>
                item.contains('fork') ||
                item.contains('catal') ||
                item.contains('pin') ||
                item.contains('taktik'),
          )
          .length,
      'varyant hesabi': notes
          .where(
            (item) =>
                item.contains('hesap') ||
                item.contains('varyant') ||
                item.contains('kombinasyon'),
          )
          .length,
    };
    final top =
        themes.entries.sorted((a, b) => b.value.compareTo(a.value)).first;
    if (top.value <= 1) {
      return null;
    }
    return 'Tekrarlayan ozel tema: ${top.key}; bu baslik ayri calisma seansi hak ediyor.';
  }

  String _phaseLabel(GamePhase phase) {
    return switch (phase) {
      GamePhase.opening => 'Acilis',
      GamePhase.middlegame => 'Orta oyun',
      GamePhase.endgame => 'Oyun sonu',
    };
  }
}

int _moveStepFromPly(int ply) => ((ply + 1) ~/ 2);
