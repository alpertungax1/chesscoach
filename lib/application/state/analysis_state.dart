import 'package:chesscoach/domain/models/analysis_models.dart';

class AnalysisState {
  const AnalysisState({
    this.isLoading = false,
    this.isAnalyzing = false,
    this.error,
    this.analysisStepLabel,
    this.analysisCurrentStep = 0,
    this.analysisTotalSteps = 0,
    this.game,
    this.currentPly = 0,
    this.analyses = const <PositionAnalysis>[],
    this.annotations = const <MoveAnnotation>[],
    this.summary,
  });

  final bool isLoading;
  final bool isAnalyzing;
  final String? error;
  final String? analysisStepLabel;
  final int analysisCurrentStep;
  final int analysisTotalSteps;
  final StoredGame? game;
  final int currentPly;
  final List<PositionAnalysis> analyses;
  final List<MoveAnnotation> annotations;
  final GameAnalysisSummary? summary;

  AnalysisState copyWith({
    bool? isLoading,
    bool? isAnalyzing,
    String? error,
    bool clearError = false,
    String? analysisStepLabel,
    int? analysisCurrentStep,
    int? analysisTotalSteps,
    bool clearAnalysisProgress = false,
    StoredGame? game,
    int? currentPly,
    List<PositionAnalysis>? analyses,
    List<MoveAnnotation>? annotations,
    GameAnalysisSummary? summary,
  }) {
    return AnalysisState(
      isLoading: isLoading ?? this.isLoading,
      isAnalyzing: isAnalyzing ?? this.isAnalyzing,
      error: clearError ? null : error ?? this.error,
      analysisStepLabel:
          clearAnalysisProgress ? null : analysisStepLabel ?? this.analysisStepLabel,
      analysisCurrentStep:
          clearAnalysisProgress ? 0 : analysisCurrentStep ?? this.analysisCurrentStep,
      analysisTotalSteps:
          clearAnalysisProgress ? 0 : analysisTotalSteps ?? this.analysisTotalSteps,
      game: game ?? this.game,
      currentPly: currentPly ?? this.currentPly,
      analyses: analyses ?? this.analyses,
      annotations: annotations ?? this.annotations,
      summary: summary ?? this.summary,
    );
  }

  ParsedMove? get selectedMove {
    final currentGame = game;
    if (currentGame == null || currentPly <= 0 || currentPly > currentGame.moves.length) {
      return null;
    }
    return currentGame.moves[currentPly - 1];
  }

  String get currentFen {
    final currentGame = game;
    if (currentGame == null || currentGame.moves.isEmpty) {
      return kStartFen;
    }
    if (currentPly == 0) {
      return currentGame.initialFen;
    }
    return selectedMove!.fenAfter;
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
}
