import 'package:chesscoach/data/repositories/analysis_repository.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/cloud_eval_service.dart';
import 'package:chesscoach/domain/services/opening_explorer_service.dart';
import 'package:chesscoach/domain/services/tablebase_service.dart';

class HybridAnalysisResult {
  const HybridAnalysisResult({
    required this.analysis,
    required this.source,
  });

  final PositionAnalysis analysis;
  final String source;
}

class HybridAiAnalysisService {
  const HybridAiAnalysisService({
    required this.repository,
    required this.cloudEvalService,
    required this.tablebaseService,
    required this.openingExplorerService,
  });

  final AnalysisRepository repository;
  final CloudEvalService cloudEvalService;
  final TablebaseService tablebaseService;
  final OpeningExplorerService openingExplorerService;

  /// Waterfall: opening (optional) → tablebase → cloud → local → memory fallback.
  /// Learned memory is no longer a hard override.
  Future<HybridAnalysisResult?> analyzePosition({
    required String fen,
    required int depth,
    required int multiPv,
    required Future<PositionAnalysis?> Function(
      String fen, {
      required int depth,
      required int multiPv,
    }) localAnalyze,
    bool preferOpeningBook = false,
    String? playerUsername,
  }) async {
    if (preferOpeningBook) {
      final opening = await openingExplorerService.fetchBookAnalysis(
        fen: fen,
        multiPv: multiPv,
        playerUsername: playerUsername,
      );
      if (opening != null) {
        return HybridAnalysisResult(
          analysis: opening.copyWith(source: opening.source ?? 'opening-explorer'),
          source: 'opening-explorer',
        );
      }
    }

    final tablebase = await tablebaseService.fetchExact(
      fen,
      multiPv: multiPv,
    );
    if (tablebase != null) {
      return HybridAnalysisResult(
        analysis: tablebase.copyWith(source: tablebase.source ?? 'tablebase'),
        source: 'tablebase',
      );
    }

    final cloud = await cloudEvalService.fetch(
      fen,
      multiPv: multiPv,
      minDepth: depth,
    );
    if (cloud != null) {
      return HybridAnalysisResult(
        analysis: cloud.copyWith(source: cloud.source ?? 'cloud'),
        source: 'cloud',
      );
    }

    final local = await localAnalyze(
      fen,
      depth: depth,
      multiPv: multiPv,
    );
    if (local != null) {
      return HybridAnalysisResult(
        analysis: local.copyWith(source: local.source ?? 'local-engine'),
        source: 'local-engine',
      );
    }

    // Soft fallback only when stronger sources failed.
    final learned = await repository.loadLearnedPositionMemory(fen);
    if (learned != null && learned.bestMove.trim().isNotEmpty) {
      // Require repeated exposure before trusting memory alone.
      if (learned.hitCount >= 2) {
        return HybridAnalysisResult(
          analysis: PositionAnalysis(
            fen: fen,
            depth: 1,
            source: 'memory-fallback',
            lines: <EngineLine>[
              EngineLine(
                multiPv: 1,
                depth: 1,
                score: EngineScore(centipawns: learned.scoreCp),
                principalVariation: <String>[learned.bestMove],
              ),
            ],
            bestMove: learned.bestMove,
          ),
          source: '${learned.phase.name}-memory',
        );
      }
    }

    return null;
  }
}
