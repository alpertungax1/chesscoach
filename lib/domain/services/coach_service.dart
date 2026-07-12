import 'package:collection/collection.dart';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/util/chess_phase.dart';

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
    final topLosses = sorted
        .where((item) => item.severity != AnnotationSeverity.good)
        .take(3)
        .toList();
    final blunderCount = annotations
        .where((item) => item.severity == AnnotationSeverity.blunder)
        .length;
    final mistakeCount = annotations
        .where((item) => item.severity == AnnotationSeverity.mistake)
        .length;

    final openingLosses = byPhase[GamePhase.opening]
            ?.where((item) => item.severity != AnnotationSeverity.good)
            .length ??
        0;
    final middlegameLosses = byPhase[GamePhase.middlegame]
            ?.where((item) => item.severity != AnnotationSeverity.good)
            .length ??
        0;
    final endgameLosses = byPhase[GamePhase.endgame]
            ?.where((item) => item.severity != AnnotationSeverity.good)
            .length ??
        0;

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
      if (mistakeCount > 0 && blunderCount == 0)
        CoachingInsight(
          title: 'Orta seviye kayiplar',
          body:
              '$mistakeCount adet mistake tespit edildi. Aday hamle listesi ve 10 sn duraklama bu kayiplari azaltabilir.',
          priority: 2,
        ),
      if (openingLosses > 0)
        CoachingInsight(
          title: 'Acilista ekonomi',
          body:
              'Acilis evresinde $openingLosses hata var. Tas gelisimi, merkez ve sah guvenligi sirasini koru.',
          priority: 2,
        ),
      if (middlegameLosses > 0)
        CoachingInsight(
          title: 'Orta oyun plani',
          body:
              'Orta oyunda $middlegameLosses kalite dususu var. En kotu tasini iyilestirmeyi ve rakip tehdidini birlestirerek plan kur.',
          priority: 2,
        ),
      if (endgameLosses > 0)
        CoachingInsight(
          title: 'Oyun sonu teknik',
          body:
              'Oyun sonunda $endgameLosses kayip var. Aktivite, piyon yapi ve sah aktivasyonu uzerine calis.',
          priority: 2,
        ),
      if (topLosses.isNotEmpty)
        CoachingInsight(
          title: 'En pahali an',
          body:
              '${ChessPhase.moveStepFromPly(topLosses.first.ply)}. hamlede (${topLosses.first.san}) ${topLosses.first.centipawnLoss} cp kayip. Not: ${topLosses.first.note}',
          priority: 3,
        ),
    ];

    final nextGameRules = <String>[
      'Her hamleden once rakibin son hamlesinin tehdidini tanimla.',
      'Aday hamle secmeden once en az bir taktik tarama yap.',
      'Acilista ayni tasla ikinci kez oynamadan once bunun gerekcesini sorgula.',
      if (topLosses.isNotEmpty)
        '${ChessPhase.moveStepFromPly(topLosses.first.ply)}. hamledeki kirilimi tekrar tahtada oyna.',
      if (blunderCount >= 2)
        'Buyuk hatalardan once 5 sn sah guvenligi kontrolu ekle.',
      'Avantajliyken zorunlu olmayan taktik karmasadan kac.',
    ];

    final trainingFocus = <String>[
      if (blunderCount > 0) 'Gunde 15 dakika motif tabanli taktik',
      if (topLosses.isNotEmpty)
        'Bu oyunun en buyuk ${topLosses.length} degerlendirme dususunu yeniden oynama',
      if (opening != null)
        '${opening.name} tipik planlari icin 20 dakika model oyun inceleme',
      if (endgameLosses > middlegameLosses)
        'Temel oyun sonu teknik (kale + piyon, karsi renkli fil)',
      'Sah guvenligi ve tas koordinasyonu uzerine not cikarma',
    ];

    final confidenceNote = game.moves.length < 12
        ? 'Oyun kisa oldugu icin antrenor guven seviyesi dusuktur.'
        : 'Ozet, motor degerlendirme degisimleri ve yerel sezgisel kurallara dayaniyor.';

    final summary = topLosses.isEmpty
        ? 'Buyuk kirilimdan cok kucuk dogruluk kayiplari one cikiyor.'
        : 'En buyuk performans kaybi ${ChessPhase.moveStepFromPly(topLosses.first.ply)}. hamlede (${topLosses.first.san}, ${topLosses.first.centipawnLoss} cp). Blunder: $blunderCount, mistake: $mistakeCount.';

    return GameAnalysisSummary(
      summary: summary,
      insights: insights,
      nextGameRules: nextGameRules.take(5).toList(),
      trainingFocus: trainingFocus.take(4).toList(),
      confidenceNote: confidenceNote,
    );
  }
}
