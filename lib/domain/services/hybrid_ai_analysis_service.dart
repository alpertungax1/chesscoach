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
    required this.cloudEvalService,
    required this.tablebaseService,
    required this.openingExplorerService,
  });

  final CloudEvalService cloudEvalService;
  final TablebaseService tablebaseService;
  final OpeningExplorerService openingExplorerService;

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
          analysis: opening,
          source: 'opening-memory',
        );
      }
    }

    final tablebase = await tablebaseService.fetchExact(
      fen,
      multiPv: multiPv,
    );
    if (tablebase != null) {
      return HybridAnalysisResult(
        analysis: tablebase,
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
        analysis: cloud,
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
        analysis: local,
        source: 'local-engine',
      );
    }

    return null;
  }
}
