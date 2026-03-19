import 'package:collection/collection.dart';

import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

class CoachChatService {
  const CoachChatService();

  CoachChatReply buildWelcome({
    required AnalysisState analysisState,
    required ProgressSnapshot? progress,
    required OpeningProfileSnapshot? opening,
    required WeeklyTrainingPlan? trainingPlan,
    required PuzzleFocusSnapshot? puzzleFocus,
    required ProfileCoachSnapshot? profileCoach,
  }) {
    final focus = trainingPlan?.primaryFocus ??
        profileCoach?.specialFocus.firstOrNull ??
        opening?.weakestOpening?.openingName ??
        'karar kalitesi';
    return CoachChatReply(
      answer:
          'Hazirim. Su an en mantikli baslangic noktasi $focus odagini netlestirmek ve bunu son analizlerle baglamak.',
      supportingPoints: [
        if (profileCoach != null) profileCoach.headline,
        if (analysisState.summary != null) analysisState.summary!.summary,
        if (progress != null) progress.headline,
        if (opening != null) opening.headline,
      ].take(3).toList(),
      followUpPrompts: const [
        'Bu hafta neye calismaliyim?',
        'Acilista en zayif noktam ne?',
        'Hangi puzzle temasina odaklanayim?',
      ],
    );
  }

  CoachChatReply respond({
    required String query,
    required AnalysisState analysisState,
    required ProgressSnapshot? progress,
    required OpeningProfileSnapshot? opening,
    required WeeklyTrainingPlan? trainingPlan,
    required PuzzleFocusSnapshot? puzzleFocus,
    required ProfileCoachSnapshot? profileCoach,
  }) {
    final normalized = query.toLowerCase();

    if (_matches(normalized, ['acilis', 'repertuar', 'eco'])) {
      return _openingReply(opening, trainingPlan);
    }
    if (_matches(normalized, ['puzzle', 'taktik', 'motif'])) {
      return _puzzleReply(puzzleFocus);
    }
    if (_matches(normalized, ['plan', 'hafta', 'calisma', 'antrenman'])) {
      return _trainingReply(trainingPlan, progress);
    }
    if (_matches(normalized, ['gelisim', 'ilerleme', 'cpl', 'blunder'])) {
      return _progressReply(progress);
    }
    if (_matches(
        normalized, ['genel', 'profil', 'tekrar', 'hata', 'antrenor'])) {
      return _profileReply(profileCoach);
    }
    if (_matches(normalized, ['oyun', 'hamle', 'analiz', 'secili'])) {
      return _gameReply(analysisState);
    }

    return _generalReply(
      analysisState: analysisState,
      progress: progress,
      opening: opening,
      trainingPlan: trainingPlan,
      puzzleFocus: puzzleFocus,
      profileCoach: profileCoach,
    );
  }

  bool _matches(String normalized, List<String> terms) {
    for (final term in terms) {
      if (normalized.contains(term)) {
        return true;
      }
    }
    return false;
  }

  CoachChatReply _openingReply(
    OpeningProfileSnapshot? opening,
    WeeklyTrainingPlan? trainingPlan,
  ) {
    if (opening == null) {
      return const CoachChatReply(
        answer:
            'Acilis tarafi icin daha fazla analizli oyuna ihtiyacim var. Birkac oyun daha eklenince repertuar resmi netlesecek.',
        supportingPoints: <String>[],
        followUpPrompts: <String>[
          'Bu hafta neye calismaliyim?',
          'Mevcut oyunumdan ne ogrendik?',
        ],
      );
    }

    final weakest = opening.weakestOpening;
    return CoachChatReply(
      answer: weakest == null
          ? opening.headline
          : '${weakest.eco} ${weakest.openingName} su an acilista ilk calisma noktasi. Burada erken kalite kaybi birikiyor.',
      supportingPoints: [
        opening.headline,
        if (weakest != null)
          'Ort. CPL ${weakest.averageCentipawnLoss.toStringAsFixed(0)} ve agir hata orani %${(weakest.blunderRate * 100).toStringAsFixed(1)}.',
        if (trainingPlan != null)
          'Haftalik plan bu alani ${trainingPlan.primaryFocus.toLowerCase()} ile bagliyor.',
        ...opening.recommendations.take(2),
      ],
      followUpPrompts: const [
        'Bu varyant icin nasil calisayim?',
        'Bu hafta hangi model oyuna bakayim?',
      ],
    );
  }

  CoachChatReply _puzzleReply(PuzzleFocusSnapshot? puzzleFocus) {
    if (puzzleFocus == null || puzzleFocus.items.isEmpty) {
      return const CoachChatReply(
        answer:
            'Puzzle odagi cikarmak icin yeterli kritik hata birikimi yok. Yeni analizlerden sonra daha net tema cikarabilirim.',
        supportingPoints: <String>[],
        followUpPrompts: <String>[
          'Bu hafta neye calismaliyim?',
          'Acilista en zayif noktam ne?',
        ],
      );
    }

    final top = puzzleFocus.items.first;
    return CoachChatReply(
      answer:
          '${top.title} su an en verimli puzzle temasi gibi gorunuyor. En pahali hamlelerin oraya toplaniyor.',
      supportingPoints: [
        puzzleFocus.headline,
        '${top.sampleMove} etrafindaki tekrarlar dogrudan geri donus saglayabilir.',
        top.drill,
      ],
      followUpPrompts: const [
        'Puzzle ekraninda hangi pozisyonla baslayayim?',
        'Bu temayi oyuna nasil tasirim?',
      ],
    );
  }

  CoachChatReply _trainingReply(
    WeeklyTrainingPlan? trainingPlan,
    ProgressSnapshot? progress,
  ) {
    if (trainingPlan == null) {
      return const CoachChatReply(
        answer:
            'Net bir calisma plani icin once ilerleme veya acilis verisini biraz daha buyutmem gerekiyor.',
        supportingPoints: <String>[],
        followUpPrompts: <String>[
          'Gelisimde ana problem ne?',
          'Acilista en zayif noktam ne?',
        ],
      );
    }

    return CoachChatReply(
      answer:
          'Bu hafta ana omurga ${trainingPlan.primaryFocus.toLowerCase()}. Toplam yuk ${trainingPlan.totalMinutes} dakika olarak dengelenmis durumda.',
      supportingPoints: [
        if (progress != null) progress.headline,
        ...trainingPlan.sessions
            .take(3)
            .map((session) => '${session.title}: ${session.focus}'),
      ],
      followUpPrompts: const [
        'Ilk oturumda tam olarak ne yapayim?',
        'Bu plana puzzle nasil eklenir?',
      ],
    );
  }

  CoachChatReply _progressReply(ProgressSnapshot? progress) {
    if (progress == null) {
      return const CoachChatReply(
        answer:
            'Ilerleme okumasi icin daha fazla analizli oyun gerekiyor. Ilk pencere dolunca trendleri net gosterebilirim.',
        supportingPoints: <String>[],
        followUpPrompts: <String>[
          'Bu hafta neye calismaliyim?',
          'Mevcut oyunumdan ne ogrendik?',
        ],
      );
    }

    return CoachChatReply(
      answer:
          '${progress.periodLabel} icinde temel tablo su: ${progress.headline}',
      supportingPoints: [
        '${progress.analyzedGames} analizli oyun, ortalama CPL ${progress.averageCentipawnLoss.toStringAsFixed(0)}.',
        'En zayif faz ${_phaseLabel(progress.weakestPhase)}, en guclu faz ${_phaseLabel(progress.strongestPhase)}.',
        ...progress.recommendations.take(2),
      ],
      followUpPrompts: const [
        'Bu dususu nasil toparlarim?',
        'Haftalik plani buna gore ozetle',
      ],
    );
  }

  CoachChatReply _profileReply(ProfileCoachSnapshot? profileCoach) {
    if (profileCoach == null) {
      return const CoachChatReply(
        answer:
            'Genel oyuncu profili icin yeterli analizli oyun yok. Birkaç tam analizden sonra tekrar eden hatalari guclu bicimde cikarabilirim.',
        supportingPoints: <String>[],
        followUpPrompts: <String>[
          'Bu hafta neye calismaliyim?',
          'Acilista en zayif noktam ne?',
        ],
      );
    }

    return CoachChatReply(
      answer: profileCoach.overallAssessment,
      supportingPoints: [
        profileCoach.playerProfile,
        ...profileCoach.recurringMistakes.take(2),
        ...profileCoach.specialFocus.take(1),
      ],
      followUpPrompts: const [
        'Tekrarlayan hatalari ozetle',
        'Buna gore haftalik plan yap',
        'Acilis tavsiyelerini ver',
      ],
    );
  }

  CoachChatReply _gameReply(AnalysisState analysisState) {
    if (analysisState.game == null) {
      return const CoachChatReply(
        answer:
            'Su an acik bir oyun yok. Bir oyun sectiginizde hamle ve ozet uzerinden daha somut yardim verebilirim.',
        supportingPoints: <String>[],
        followUpPrompts: <String>[
          'Bu hafta neye calismaliyim?',
          'Acilista en zayif noktam ne?',
        ],
      );
    }

    return CoachChatReply(
      answer: analysisState.summary?.summary ??
          'Oyun yuklu ama tam antrenor ozeti henuz uretilmemis.',
      supportingPoints: [
        'Gecerli oyun: ${analysisState.game!.localizedTitle}',
        'Secili hamle: ${analysisState.selectedMove?.san ?? 'Baslangic pozisyonu'}',
        if (analysisState.summary != null)
          ...analysisState.summary!.nextGameRules.take(2),
      ],
      followUpPrompts: const [
        'Bu oyundan en onemli ders ne?',
        'Secili hamlede neyi kacirdim?',
      ],
    );
  }

  CoachChatReply _generalReply({
    required AnalysisState analysisState,
    required ProgressSnapshot? progress,
    required OpeningProfileSnapshot? opening,
    required WeeklyTrainingPlan? trainingPlan,
    required PuzzleFocusSnapshot? puzzleFocus,
    required ProfileCoachSnapshot? profileCoach,
  }) {
    final focus = <String>[
      if (profileCoach != null) profileCoach.headline,
      if (trainingPlan != null)
        'Ana odak ${trainingPlan.primaryFocus.toLowerCase()}.',
      if (opening?.weakestOpening != null)
        'Acilista ${opening!.weakestOpening!.openingName.toLowerCase()} tekrar istiyor.',
      if (puzzleFocus?.items.isNotEmpty ?? false)
        'Puzzle tarafinda ${puzzleFocus!.items.first.title.toLowerCase()} one cikiyor.',
      if (analysisState.summary != null) analysisState.summary!.summary,
    ];

    return CoachChatReply(
      answer: profileCoach?.overallAssessment ??
          'Genel tabloya gore tek noktaya vurmak daha dogru: once acilis veya orta oyun tarafindaki en pahali karar kalitesini temizleyelim.',
      supportingPoints: focus.take(4).toList(),
      followUpPrompts: const [
        'Bunu haftalik plana cevir',
        'Acilis tarafini ozetle',
        'Puzzle odagini soyle',
      ],
    );
  }

  String _phaseLabel(GamePhase phase) {
    return switch (phase) {
      GamePhase.opening => 'acilis',
      GamePhase.middlegame => 'orta oyun',
      GamePhase.endgame => 'oyun sonu',
    };
  }
}
