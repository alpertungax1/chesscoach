import 'package:collection/collection.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';

abstract class CoachService {
  GameAnalysisSummary buildSummary({
    required StoredGame game,
    required List<MoveAnnotation> annotations,
    required OpeningMatch? opening,
  });
}

class RuleBasedCoachService implements CoachService {
  const RuleBasedCoachService();

  @override
  GameAnalysisSummary buildSummary({
    required StoredGame game,
    required List<MoveAnnotation> annotations,
    required OpeningMatch? opening,
  }) {
    final byPhase =
        groupBy<MoveAnnotation, GamePhase>(annotations, (item) => item.phase);
    final sorted = [...annotations]
      ..sort((a, b) => b.centipawnLoss.compareTo(a.centipawnLoss));
    final topLosses = sorted.take(3).toList();
    final blunderCount = annotations
        .where((item) => item.severity == AnnotationSeverity.blunder)
        .length;

    final insights = <CoachingInsight>[
      if (opening != null)
        CoachingInsight(
          title: 'Acilis profili',
          body:
              '${opening.localizedDisplayName} (${opening.eco}) cizgisinde ${opening.moveDepth}. hamleye kadar eslesme bulundu.',
          priority: 1,
        ),
      if (blunderCount > 0)
        CoachingInsight(
          title: 'Kritik hata baskisi',
          body:
              'Bu oyunda $blunderCount adet buyuk kirilim var. Hamle yapmadan once rakibin dogrudan tehdidini adlandirmak ciddi fayda saglayacak.',
          priority: 3,
        ),
      if ((byPhase[GamePhase.opening]?.length ?? 0) > 0)
        CoachingInsight(
          title: 'Acilista ekonomi',
          body:
              'Acilis evresindeki kayiplar tas gelisimi ve merkez gerilimi yonetiminde daha disiplinli olunmasi gerektigini gosteriyor.',
          priority: 2,
        ),
      if ((byPhase[GamePhase.middlegame]?.length ?? 0) > 0)
        CoachingInsight(
          title: 'Orta oyun plani',
          body:
              'Orta oyunda degerlendirme dususleri plansizliktan geliyor olabilir. Taslarin en kotu tasini iyilestirmeyi birinci kontrol olarak kullan.',
          priority: 2,
        ),
    ];

    final nextGameRules = <String>[
      'Her hamleden once rakibin son hamlesinin tehdidini tanimla.',
      'Aday hamle secmeden once en az bir taktik tarama yap.',
      'Acilista ayni tasla ikinci kez oynamadan once bunun gerekcesini sorgula.',
      if (topLosses.isNotEmpty)
        '${_moveStepFromPly(topLosses.first.ply)}. hamledeki kirilimi tekrar tahtada oyna.',
      'Avantajliyken zorunlu olmayan taktik karmasadan kac.',
    ];

    final trainingFocus = <String>[
      'Gunde 15 dakika motif tabanli taktik',
      'Bu oyunun en buyuk 3 degerlendirme dususunu yeniden oynama',
      if (opening != null)
        '${opening.name} tipik planlari icin 20 dakika model oyun inceleme',
      'Sah guvenligi ve tas koordinasyonu uzerine not cikarma',
    ];

    final confidenceNote = game.moves.length < 12
        ? 'Oyun kisa oldugu icin antrenor guven seviyesi dusuktur.'
        : 'Ozet, motor degerlendirme degisimleri ve yerel sezgisel kurallara dayaniyor.';

    final summary = topLosses.isEmpty
        ? 'Buyuk kirilimdan cok kucuk dogruluk kayiplari one cikiyor.'
        : 'En buyuk performans kaybi ${_moveStepFromPly(topLosses.first.ply)}. hamlede goruluyor. Oyun boyunca tekrar eden karar kalitesi dususleri var.';

    return GameAnalysisSummary(
      summary: summary,
      insights: insights,
      nextGameRules: nextGameRules.take(5).toList(),
      trainingFocus: trainingFocus.take(4).toList(),
      confidenceNote: confidenceNote,
    );
  }
}

int _moveStepFromPly(int ply) => ((ply + 1) ~/ 2);
