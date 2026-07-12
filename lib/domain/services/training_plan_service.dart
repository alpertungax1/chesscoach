import 'package:chesscoach/domain/models/analysis_models.dart';

class TrainingPlanService {
  const TrainingPlanService();

  WeeklyTrainingPlan? buildPlan({
    required ProgressSnapshot? progress,
    required OpeningProfileSnapshot? opening,
  }) {
    if (progress == null && opening == null) {
      return null;
    }

    final primaryFocus = _buildPrimaryFocus(progress, opening);
    final blunderHeavy = (progress?.blunderRate ?? 0) >= 0.10;
    final sessions = <TrainingPlanSession>[
      TrainingPlanSession(
        title: 'Oturum 1',
        focus: _phaseFocus(progress),
        durationMinutes: blunderHeavy ? 40 : 35,
        drill: _phaseDrill(progress),
      ),
      TrainingPlanSession(
        title: 'Oturum 2',
        focus: blunderHeavy ? 'Taktik motif tekrari' : _openingFocus(opening),
        durationMinutes: blunderHeavy ? 35 : 30,
        drill: blunderHeavy
            ? 'Puzzle focus listesinden 12 pozisyon coz; her hatada motif notu yaz.'
            : _openingDrill(opening),
      ),
      TrainingPlanSession(
        title: 'Oturum 3',
        focus: _mistakeFocus(progress),
        durationMinutes: 25,
        drill: _mistakeDrill(progress),
      ),
      TrainingPlanSession(
        title: 'Oturum 4',
        focus: 'Uygulama oyunu',
        durationMinutes: progress != null && progress.averageCentipawnLoss > 80
            ? 25
            : 30,
        drill:
            '15+10 tempoda 1 oyun oyna ve bitince sadece en kritik 3 hamleyi tekrar incele.',
      ),
    ];

    return WeeklyTrainingPlan(
      headline: _buildHeadline(progress, opening, primaryFocus),
      totalMinutes:
          sessions.fold<int>(0, (sum, item) => sum + item.durationMinutes),
      primaryFocus: primaryFocus,
      sessions: sessions,
    );
  }

  String _buildPrimaryFocus(
    ProgressSnapshot? progress,
    OpeningProfileSnapshot? opening,
  ) {
    final weakestOpening = opening?.weakestOpening;
    if (weakestOpening != null && weakestOpening.averageCentipawnLoss >= 90) {
      return '${weakestOpening.eco} ${weakestOpening.openingName} stabilizasyonu';
    }

    if (progress != null) {
      return switch (progress.weakestPhase) {
        GamePhase.opening => 'Acilis disiplini',
        GamePhase.middlegame => 'Orta oyun planlari',
        GamePhase.endgame => 'Oyun sonu teknigi',
      };
    }

    return 'Temel karar kalitesi';
  }

  String _buildHeadline(
    ProgressSnapshot? progress,
    OpeningProfileSnapshot? opening,
    String primaryFocus,
  ) {
    if (progress != null && opening != null) {
      return '${progress.period.label} icin plan hazir: $primaryFocus odagina acilis tekrarini ekliyoruz.';
    }
    if (progress != null) {
      return '${progress.period.label} icin plan hazir: ana odak $primaryFocus.';
    }
    return 'Son analizlere gore acilis merkezli kisa bir calisma plani olusturuldu.';
  }

  String _phaseFocus(ProgressSnapshot? progress) {
    if (progress == null) {
      return 'Kritik konum tekrar';
    }
    return switch (progress.weakestPhase) {
      GamePhase.opening => 'Acilis karar kalitesi',
      GamePhase.middlegame => 'Orta oyun plan kurma',
      GamePhase.endgame => 'Oyun sonu teknigi',
    };
  }

  String _phaseDrill(ProgressSnapshot? progress) {
    if (progress == null) {
      return 'Son 2 oyundaki kritik konumlari tekrar kur ve en iyi fikri yaz.';
    }
    return switch (progress.weakestPhase) {
      GamePhase.opening =>
        'Son 3 oyunda teori disina ciktigin ilk hamleyi bul ve ayni cizgi icin 10 dakikalik tekrar yap.',
      GamePhase.middlegame =>
        'En kirilgan orta oyun pozisyonlarini sec, her pozisyon icin 2 aday plan yaz.',
      GamePhase.endgame =>
        'Son oyunlardan 3 oyun sonu pozisyonu sec ve motor bakmadan teknik kazanclari dene.',
    };
  }

  String _openingFocus(OpeningProfileSnapshot? opening) {
    final weakest = opening?.weakestOpening;
    if (weakest == null) {
      return 'Acilis repertuari';
    }
    return '${weakest.eco} ${weakest.openingName}';
  }

  String _openingDrill(OpeningProfileSnapshot? opening) {
    final weakest = opening?.weakestOpening;
    if (weakest == null) {
      return 'Ana oynadigin acilis icin 2 model oyun ve tipik plan notu cikar.';
    }
    return '${weakest.openingName} icin 2 model oyun incele, tipik planlari 5 madde halinde not et.';
  }

  String _mistakeFocus(ProgressSnapshot? progress) {
    if (progress == null) {
      return 'Taktik temizlik';
    }
    if (progress.blunderRate >= 0.10) {
      return 'Agir hata azaltma';
    }
    if (progress.mistakeRate >= 0.18) {
      return 'Hata yogunlugu temizligi';
    }
    return 'Karar oncesi kontrol listesi';
  }

  String _mistakeDrill(ProgressSnapshot? progress) {
    if (progress == null) {
      return '10 dakikalik taktik seti coz ve hatali motifleri etiketle.';
    }
    if (progress.blunderRate >= 0.10) {
      return '10 dakikalik taktik seansi yap; her yanlista neden gormedigini bir cumleyle yaz.';
    }
    if (progress.mistakeRate >= 0.18) {
      return 'Hamle oncesi aday hamle kontrol listesi ile 5 kritik pozisyonu yeniden oyna.';
    }
    return 'Bu hafta her uzun hamle oncesi sah guvenligi ve tas aktivitesini iki maddede kontrol et.';
  }
}
