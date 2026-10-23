import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/cbh_catalog.dart';

class AnalysisState {
  const AnalysisState({
    this.isLoading = false,
    this.isAnalyzing = false,
    this.analysisRunId = 0,
    this.liveAnalysisRunId = 0,
    this.batchAnalysisCurrentGame = 0,
    this.batchAnalysisTotalGames = 0,
    this.batchGames = const <StoredGame>[],
    this.batchSelectedIndex = -1,
    this.batchFailedGameKeys = const <String>[],
    this.batchRequestedGamesCount = 0,
    this.error,
    this.importMessage,
    this.importDebugInfo,
    this.analysisStepLabel,
    this.analysisCurrentStep = 0,
    this.analysisTotalSteps = 0,
    this.game,
    this.currentPly = 0,
    this.analyses = const <PositionAnalysis>[],
    this.annotations = const <MoveAnnotation>[],
    this.summary,
    this.manualLine = const <ParsedMove>[],
    this.moveTree = const <int, List<VariationNode>>{},
    this.currentManualPly = 0,
    this.isReplayPlaying = false,
    this.replaySpeed = 1,
    this.livePositionAnalysis,
    this.liveAnalysisSource,
    this.isLiveAnalyzing = false,
    this.cbhBrowser,
  });

  final bool isLoading;
  final bool isAnalyzing;
  final int analysisRunId;
  final int liveAnalysisRunId;
  final int batchAnalysisCurrentGame;
  final int batchAnalysisTotalGames;
  final List<StoredGame> batchGames;
  final int batchSelectedIndex;
  final List<String> batchFailedGameKeys;
  final int batchRequestedGamesCount;
  final String? error;
  final String? importMessage;
  final String? importDebugInfo;
  final String? analysisStepLabel;
  final int analysisCurrentStep;
  final int analysisTotalSteps;
  final StoredGame? game;
  final int currentPly;
  final List<PositionAnalysis> analyses;
  final List<MoveAnnotation> annotations;
  final GameAnalysisSummary? summary;
  final List<ParsedMove> manualLine;
  final Map<int, List<VariationNode>> moveTree;
  final int currentManualPly;
  final bool isReplayPlaying;
  final double replaySpeed;
  final PositionAnalysis? livePositionAnalysis;
  final String? liveAnalysisSource;
  final bool isLiveAnalyzing;
  final CbhBrowserSession? cbhBrowser;

  AnalysisState copyWith({
    bool? isLoading,
    bool? isAnalyzing,
    int? analysisRunId,
    int? liveAnalysisRunId,
    int? batchAnalysisCurrentGame,
    int? batchAnalysisTotalGames,
    List<StoredGame>? batchGames,
    int? batchSelectedIndex,
    List<String>? batchFailedGameKeys,
    int? batchRequestedGamesCount,
    String? error,
    bool clearError = false,
    String? importMessage,
    bool clearImportMessage = false,
    String? importDebugInfo,
    bool clearImportDebugInfo = false,
    String? analysisStepLabel,
    int? analysisCurrentStep,
    int? analysisTotalSteps,
    bool clearAnalysisProgress = false,
    bool clearBatchSession = false,
    StoredGame? game,
    int? currentPly,
    List<PositionAnalysis>? analyses,
    List<MoveAnnotation>? annotations,
    GameAnalysisSummary? summary,
    List<ParsedMove>? manualLine,
    Map<int, List<VariationNode>>? moveTree,
    int? currentManualPly,
    bool? isReplayPlaying,
    double? replaySpeed,
    PositionAnalysis? livePositionAnalysis,
    String? liveAnalysisSource,
    bool? isLiveAnalyzing,
    bool clearLiveAnalysis = false,
    CbhBrowserSession? cbhBrowser,
    bool clearCbhBrowser = false,
  }) {
    return AnalysisState(
      isLoading: isLoading ?? this.isLoading,
      isAnalyzing: isAnalyzing ?? this.isAnalyzing,
      analysisRunId: analysisRunId ?? this.analysisRunId,
      liveAnalysisRunId:
          clearLiveAnalysis ? 0 : liveAnalysisRunId ?? this.liveAnalysisRunId,
      batchAnalysisCurrentGame: clearAnalysisProgress
          ? 0
          : batchAnalysisCurrentGame ?? this.batchAnalysisCurrentGame,
      batchAnalysisTotalGames: clearAnalysisProgress
          ? 0
          : batchAnalysisTotalGames ?? this.batchAnalysisTotalGames,
      batchGames: clearBatchSession
          ? const <StoredGame>[]
          : batchGames ?? this.batchGames,
      batchSelectedIndex: clearBatchSession
          ? -1
          : batchSelectedIndex ?? this.batchSelectedIndex,
      batchFailedGameKeys: clearBatchSession
          ? const <String>[]
          : batchFailedGameKeys ?? this.batchFailedGameKeys,
      batchRequestedGamesCount: clearBatchSession
          ? 0
          : batchRequestedGamesCount ?? this.batchRequestedGamesCount,
      error: clearError ? null : error ?? this.error,
      importMessage:
          clearImportMessage ? null : importMessage ?? this.importMessage,
      importDebugInfo:
          clearImportDebugInfo ? null : importDebugInfo ?? this.importDebugInfo,
      analysisStepLabel: clearAnalysisProgress
          ? null
          : analysisStepLabel ?? this.analysisStepLabel,
      analysisCurrentStep: clearAnalysisProgress
          ? 0
          : analysisCurrentStep ?? this.analysisCurrentStep,
      analysisTotalSteps: clearAnalysisProgress
          ? 0
          : analysisTotalSteps ?? this.analysisTotalSteps,
      game: game ?? this.game,
      currentPly: currentPly ?? this.currentPly,
      analyses: analyses ?? this.analyses,
      annotations: annotations ?? this.annotations,
      summary: summary ?? this.summary,
      manualLine: manualLine ?? this.manualLine,
      moveTree: moveTree ?? this.moveTree,
      currentManualPly: currentManualPly ?? this.currentManualPly,
      isReplayPlaying: isReplayPlaying ?? this.isReplayPlaying,
      replaySpeed: replaySpeed ?? this.replaySpeed,
      livePositionAnalysis: clearLiveAnalysis
          ? null
          : livePositionAnalysis ?? this.livePositionAnalysis,
      liveAnalysisSource: clearLiveAnalysis
          ? null
          : liveAnalysisSource ?? this.liveAnalysisSource,
      isLiveAnalyzing:
          clearLiveAnalysis ? false : isLiveAnalyzing ?? this.isLiveAnalyzing,
      cbhBrowser: clearCbhBrowser ? null : cbhBrowser ?? this.cbhBrowser,
    );
  }

  ParsedMove? get selectedMove {
    if (manualLine.isNotEmpty && currentManualPly > 0) {
      if (currentManualPly <= manualLine.length) {
        return manualLine[currentManualPly - 1];
      }
      return manualLine.last;
    }
    final currentGame = game;
    if (currentGame == null ||
        currentPly <= 0 ||
        currentPly > currentGame.moves.length) {
      return null;
    }
    return currentGame.moves[currentPly - 1];
  }

  /// Effective ply shown on the board. When a variation is being played,
  /// [currentPly] anchors the branch and [currentManualPly] advances inside it.
  int get replayPly => currentPly + currentManualPly;

  /// Last selectable position for the current line. A variation can extend
  /// beyond the end of the main game, so both ends have to be considered.
  int get replayMaxPly {
    final lineEnd = currentPly + manualLine.length;
    final gameEnd = game?.moves.length ?? 0;
    return lineEnd > gameEnd ? lineEnd : gameEnd;
  }

  bool get canReplayBackward => replayPly > 0;

  bool get canReplayForward {
    if (manualLine.isNotEmpty && currentManualPly >= manualLine.length) {
      return false;
    }
    return replayPly < (game?.moves.length ?? 0);
  }

  bool get isAtVariationEnd =>
      manualLine.isNotEmpty && currentManualPly >= manualLine.length;

  double get replayProgress {
    if (replayMaxPly <= 0) {
      return 0;
    }
    final progress = replayPly / replayMaxPly;
    if (progress < 0) {
      return 0;
    }
    if (progress > 1) {
      return 1;
    }
    return progress;
  }

  String get currentFen {
    if (manualLine.isNotEmpty && currentManualPly > 0) {
      if (currentManualPly <= manualLine.length) {
        return manualLine[currentManualPly - 1].fenAfter;
      }
      return manualLine.last.fenAfter;
    }
    final currentGame = game;
    if (currentGame == null || currentGame.moves.isEmpty) {
      if (currentGame != null) {
        return currentGame.initialFen;
      }
      return kStartFen;
    }
    if (currentPly == 0) {
      return currentGame.initialFen;
    }
    return currentGame.moves[currentPly - 1].fenAfter;
  }

  double? get analysisProgress {
    if (analysisTotalSteps <= 0) {
      return null;
    }
    final progress = analysisCurrentStep / analysisTotalSteps;
    if (progress < 0) {
      return 0;
    }
    if (progress > 1) {
      return 1;
    }
    return progress;
  }

  int? get analysisProgressPercent {
    final progress = analysisProgress;
    if (progress == null) {
      return null;
    }
    return (progress * 100).round().clamp(0, 100);
  }

  bool get isBatchAnalyzing => batchAnalysisTotalGames > 1;
  bool get hasBatchSession =>
      batchRequestedGamesCount > 0 ||
      batchGames.isNotEmpty ||
      batchAnalysisTotalGames > 0;

  StoredGame? get selectedBatchGame {
    if (batchSelectedIndex < 0 || batchSelectedIndex >= batchGames.length) {
      return null;
    }
    return batchGames[batchSelectedIndex];
  }

  int get completedBatchGamesCount =>
      batchGames.where((game) => game.summary != null).length;

  int get failedBatchGamesCount => batchFailedGameKeys.length;

  int get skippedBatchGamesCount =>
      (batchRequestedGamesCount - batchGames.length).clamp(
        0,
        batchRequestedGamesCount,
      );

  int get pendingBatchGamesCount =>
      (batchGames.length - completedBatchGamesCount - failedBatchGamesCount)
          .clamp(0, batchGames.length);

  double? get overallAnalysisProgress {
    if (batchAnalysisTotalGames <= 0) {
      return analysisProgress;
    }
    final currentProgress = analysisProgress ?? 0;
    final completedGames = (batchAnalysisCurrentGame - 1).clamp(
      0,
      batchAnalysisTotalGames,
    );
    final progress =
        (completedGames + currentProgress) / batchAnalysisTotalGames;
    if (progress < 0) {
      return 0;
    }
    if (progress > 1) {
      return 1;
    }
    return progress;
  }

  int? get overallAnalysisProgressPercent {
    final progress = overallAnalysisProgress;
    if (progress == null) {
      return null;
    }
    return (progress * 100).round().clamp(0, 100);
  }
}
