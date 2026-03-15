import 'package:chesscoach/domain/models/analysis_models.dart';

class WeeklyReportService {
  const WeeklyReportService();

  WeeklyReportSnapshot? buildSnapshot({
    required ProgressSnapshot? progress,
    required OpeningProfileSnapshot? opening,
    required WeeklyTrainingPlan? trainingPlan,
    required PuzzleFocusSnapshot? puzzleFocus,
  }) {
    if (progress == null &&
        opening == null &&
        trainingPlan == null &&
        puzzleFocus == null) {
      return null;
    }

    final title = progress?.period.label ?? 'Bu hafta';
    final summaryPoints = <String>[
      if (progress != null)
        '${progress.analyzedGames} analizli oyunda ortalama CPL ${progress.averageCentipawnLoss.toStringAsFixed(0)} seviyesinde.',
      if (progress != null)
        '${_phaseLabel(progress.weakestPhase)} tarafi su an en fazla puan kaybi uretiyor.',
      if (opening?.weakestOpening != null)
        '${opening!.weakestOpening!.eco} ${opening.weakestOpening!.openingName} repertuarda ilk oncelik olmali.',
      if (trainingPlan != null)
        'Planlanan haftalik yuk ${trainingPlan.totalMinutes} dakika ve ana odak ${trainingPlan.primaryFocus.toLowerCase()}.',
    ];

    final focusAreas = <String>[
      if (opening?.recommendations.isNotEmpty ?? false)
        opening!.recommendations.first,
      if (trainingPlan?.sessions.isNotEmpty ?? false)
        trainingPlan!.sessions.first.drill,
      if (puzzleFocus?.items.isNotEmpty ?? false)
        puzzleFocus!.items.first.drill,
    ];

    return WeeklyReportSnapshot(
      title: '$title raporu',
      headline: _buildHeadline(
        progress: progress,
        opening: opening,
        trainingPlan: trainingPlan,
      ),
      summaryPoints: summaryPoints.take(4).toList(),
      focusAreas: focusAreas.take(3).toList(),
      nextStep: _buildNextStep(
        trainingPlan: trainingPlan,
        puzzleFocus: puzzleFocus,
        opening: opening,
      ),
    );
  }

  String _buildHeadline({
    required ProgressSnapshot? progress,
    required OpeningProfileSnapshot? opening,
    required WeeklyTrainingPlan? trainingPlan,
  }) {
    if (progress != null && opening?.weakestOpening != null) {
      return '${progress.period.label} boyunca ana tema ${_phaseLabel(progress.weakestPhase).toLowerCase()} ile ${opening!.weakestOpening!.openingName.toLowerCase()} tekrarini birlestirmek.';
    }
    if (trainingPlan != null) {
      return 'Calisma temposu olustu; simdi odagi tek bir ana problem etrafinda sabitlemek gerekiyor.';
    }
    if (opening != null) {
      return 'Repertuar tarafinda net bir tekrar listesi olusmaya basladi.';
    }
    return 'Son analizler toparlanarak kisa bir antrenor raporuna donusturuldu.';
  }

  String _buildNextStep({
    required WeeklyTrainingPlan? trainingPlan,
    required PuzzleFocusSnapshot? puzzleFocus,
    required OpeningProfileSnapshot? opening,
  }) {
    if (trainingPlan?.sessions.isNotEmpty ?? false) {
      final firstSession = trainingPlan!.sessions.first;
      return 'Ilk olarak ${firstSession.title.toLowerCase()} seansini acip ${firstSession.focus.toLowerCase()} uzerinde calis.';
    }
    if (puzzleFocus?.items.isNotEmpty ?? false) {
      return puzzleFocus!.items.first.drill;
    }
    if (opening?.recommendations.isNotEmpty ?? false) {
      return opening!.recommendations.first;
    }
    return 'Yeni bir oyunu analiz ederek haftalik raporu taze veriyle guncelle.';
  }

  String _phaseLabel(GamePhase phase) {
    return switch (phase) {
      GamePhase.opening => 'Acilis',
      GamePhase.middlegame => 'Orta oyun',
      GamePhase.endgame => 'Oyun sonu',
    };
  }
}
