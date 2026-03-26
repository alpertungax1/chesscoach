import 'package:chesscoach/domain/models/analysis_models.dart';

class TrainingKnowledgeService {
  const TrainingKnowledgeService();

  static const Set<String> _phaseTags = <String>{
    'opening',
    'middlegame',
    'endgame',
  };

  List<TrainingKnowledgeEntry> buildEntries(
      TrainingDataIndexSnapshot snapshot) {
    return snapshot.documents
        .where((document) => document.scope == 'shared')
        .map(_toEntry)
        .toList(growable: false);
  }

  TrainingKnowledgeEntry _toEntry(TrainingDataDocumentSummary document) {
    final phase = _resolvePhase(document);
    final themes = document.tags
        .where((tag) => !_phaseTags.contains(tag))
        .take(6)
        .toList(growable: false);
    return TrainingKnowledgeEntry(
      sourceId: document.id,
      scope: document.scope,
      bucketKey: document.bucketKey,
      bucketLabel: document.bucketLabel,
      title: document.title,
      relativePath: document.relativePath,
      phase: phase,
      themes: themes,
      summary: document.preview,
      updatedAt: document.modifiedAt,
    );
  }

  GamePhase _resolvePhase(TrainingDataDocumentSummary document) {
    if (document.tags.contains('opening') || document.bucketKey == 'openings') {
      return GamePhase.opening;
    }
    if (document.tags.contains('endgame') || document.bucketKey == 'endgames') {
      return GamePhase.endgame;
    }
    if (document.tags.contains('middlegame') ||
        document.bucketKey == 'middlegame') {
      return GamePhase.middlegame;
    }
    if (document.bucketKey == 'tactics' ||
        document.bucketKey == 'master_commentaries' ||
        document.bucketKey == 'annotated_games') {
      return GamePhase.middlegame;
    }
    return GamePhase.middlegame;
  }
}
