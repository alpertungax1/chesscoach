import 'package:chesscoach/domain/models/analysis_models.dart';

class PuzzleFocusService {
  const PuzzleFocusService();

  PuzzleFocusSnapshot? buildSnapshot(
    List<StoredAnalysisBundle> bundles, {
    required ProgressPeriod period,
    DateTime? now,
  }) {
    final referenceTime = now ?? DateTime.now();
    final filtered =
        _filterBundlesForPeriod(bundles, period: period, now: referenceTime);
    final annotations = filtered.expand((bundle) => bundle.annotations).toList()
      ..sort((a, b) => b.centipawnLoss.compareTo(a.centipawnLoss));

    if (annotations.isEmpty) {
      return null;
    }

    final items = annotations.take(3).map((annotation) {
      final title = _inferTheme(annotation);
      return PuzzleFocusItem(
        title: title,
        sampleMove: '${((annotation.ply + 1) ~/ 2)}. hamle ${annotation.san}',
        phase: annotation.phase,
        drill: _buildDrill(title, annotation.phase),
      );
    }).toList();

    return PuzzleFocusSnapshot(
      headline:
          '${period.label} icin kisisel taktik odaklari secildi. En pahali hamlelerden kisa puzzle tekrarleri uretilebilir.',
      items: items,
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

  String _inferTheme(MoveAnnotation annotation) {
    final note = annotation.note.toLowerCase();
    final san = annotation.san.toLowerCase();
    if (note.contains('catal') || note.contains('fork')) {
      return 'Catal motifi';
    }
    if (note.contains('pin') || note.contains('civi')) {
      return 'Civi baskisi';
    }
    if (note.contains('back rank') || note.contains('arka yatay')) {
      return 'Arka yatay zafiyeti';
    }
    if (san.contains('#') ||
        note.contains('mat') ||
        (san.contains('+') && annotation.centipawnLoss >= 120)) {
      return 'Sah guvenligi';
    }
    if (san.contains('x') && annotation.centipawnLoss >= 120) {
      return 'Malzeme/alma hesabi';
    }
    if (note.contains('motor tercihi') || note.contains('devam yolu')) {
      return 'Aday hamle secimi';
    }
    return switch (annotation.phase) {
      GamePhase.opening => 'Acilista taktik farkindalik',
      GamePhase.middlegame => 'Orta oyunda taktik tarama',
      GamePhase.endgame => 'Oyun sonunda hesaplama temizligi',
    };
  }

  String _buildDrill(String title, GamePhase phase) {
    if (title == 'Catal motifi') {
      return '3 catal temali puzzle coz ve at/sah kombinasyonlarini ayri not et.';
    }
    if (title == 'Civi baskisi') {
      return 'Civi fikri iceren 3 pozisyonu yeniden kur, savunan tasi kaldirma fikrini ara.';
    }
    if (title == 'Arka yatay zafiyeti') {
      return 'Arka yatay mat kaliplarini 5 dakikalik mini tekrar seansinda calis.';
    }
    return switch (phase) {
      GamePhase.opening =>
        'Acilista gelisim hamlelerinden sonra gelen taktik imkanlari 10 dakika tarayarak tekrar et.',
      GamePhase.middlegame =>
        'Orta oyunda zorlayici hamleleri gormek icin 3 kritik konumda aday hamle listesi cikart.',
      GamePhase.endgame =>
        'Oyun sonu hesaplama icin 3 kisa varyanti motora bakmadan sonuna kadar hesapla.',
    };
  }
}
