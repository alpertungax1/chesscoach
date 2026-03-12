import 'package:dartchess/dartchess.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/data/repositories/analysis_repository.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/coach_service.dart';
import 'package:chesscoach/domain/services/opening_service.dart';
import 'package:chesscoach/domain/services/pgn_service.dart';
import 'package:chesscoach/engine/chess_engine.dart';

class AnalysisController extends StateNotifier<AnalysisState> {
  AnalysisController({
    required this.repository,
    required this.engine,
    required this.pgnImportService,
    required this.openingService,
    required this.coachService,
    required this.onLibraryChanged,
  }) : super(const AnalysisState());

  final AnalysisRepository repository;
  final ChessEngine engine;
  final PgnImportService pgnImportService;
  final OpeningService openingService;
  final CoachService coachService;
  final Future<void> Function() onLibraryChanged;

  Future<void> pickAndImportPgn() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const <String>['pgn'],
        withData: true,
      );
      if (result == null || result.files.single.bytes == null) {
        state = state.copyWith(isLoading: false);
        return;
      }

      final raw = String.fromCharCodes(result.files.single.bytes!);
      final imported = pgnImportService.importSingleGame(raw);
      final opening = openingService.detect(imported.moves.map((move) => move.uci).toList());
      final enriched = imported.copyWith(opening: opening);
      final id = await repository.saveGame(enriched);
      await onLibraryChanged();

      state = state.copyWith(
        isLoading: false,
        game: enriched.copyWith(id: id),
        currentPly: 0,
        analyses: const <PositionAnalysis>[],
        annotations: const <MoveAnnotation>[],
        summary: null,
        clearAnalysisProgress: true,
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(error),
      );
    }
  }

  Future<void> loadDemoGame() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final imported = pgnImportService.importSingleGame(PgnImportService.samplePgn);
      final opening = openingService.detect(imported.moves.map((move) => move.uci).toList());
      final enriched = imported.copyWith(opening: opening);
      final id = await repository.saveGame(enriched);
      await onLibraryChanged();
      state = state.copyWith(
        isLoading: false,
        game: enriched.copyWith(id: id),
        currentPly: 0,
        analyses: const <PositionAnalysis>[],
        annotations: const <MoveAnnotation>[],
        summary: null,
        clearAnalysisProgress: true,
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(error),
      );
    }
  }

  Future<void> loadGame(StoredGame storedGame) async {
    StoredGame game = storedGame;
    List<PositionAnalysis> analyses = const <PositionAnalysis>[];
    List<MoveAnnotation> annotations = const <MoveAnnotation>[];
    GameAnalysisSummary? summary = storedGame.summary;

    if (storedGame.id != null) {
      final bundle = await repository.loadGameBundle(storedGame.id!);
      if (bundle != null) {
        game = bundle.game;
        analyses = bundle.analyses;
        annotations = bundle.annotations;
        summary = bundle.summary;
      }
    }

    if (game.moves.isEmpty) {
      game = pgnImportService.importSingleGame(storedGame.pgn).copyWith(
            id: storedGame.id,
            opening: storedGame.opening,
            summary: summary ?? storedGame.summary,
            createdAt: storedGame.createdAt,
          );
    }

    state = state.copyWith(
      game: game,
      currentPly: 0,
      analyses: analyses,
      annotations: annotations,
      summary: summary ?? game.summary,
      clearError: true,
      clearAnalysisProgress: true,
    );
  }

  Future<void> analyzeCurrentGame({int depth = 18, int multiPv = 3}) async {
    final game = state.game;
    if (game == null) {
      return;
    }

    state = state.copyWith(
      isAnalyzing: true,
      clearError: true,
      analysisStepLabel: 'Motor hazirlaniyor',
      analysisCurrentStep: 0,
      analysisTotalSteps: game.moves.length,
    );
    try {
      await engine.start();
      await engine.newGame();

      final analyses = <PositionAnalysis>[];
      for (var index = 0; index < game.moves.length; index++) {
        final move = game.moves[index];
        state = state.copyWith(
          analysisStepLabel: '${move.ply}. ply analiz ediliyor',
          analysisCurrentStep: index,
          analysisTotalSteps: game.moves.length,
        );
        await engine.setPosition(fen: move.fenBefore);
        analyses.add(await engine.analyze(depth: depth, multiPv: multiPv));
        state = state.copyWith(
          analysisCurrentStep: index + 1,
          analysisTotalSteps: game.moves.length,
        );
      }

      state = state.copyWith(analysisStepLabel: 'Koçluk ozeti hazirlaniyor');
      final annotations = _buildAnnotations(game.moves, analyses);
      final summary = coachService.buildSummary(
        game: game,
        annotations: annotations,
        opening: game.opening,
      );

      if (game.id != null) {
        await repository.saveAnalysisBundle(
          gameId: game.id!,
          moves: game.moves,
          analyses: analyses,
          annotations: annotations,
          summary: summary,
        );
        await onLibraryChanged();
      }

      state = state.copyWith(
        isAnalyzing: false,
        analyses: analyses,
        annotations: annotations,
        summary: summary,
        game: game.copyWith(summary: summary),
        clearAnalysisProgress: true,
      );
    } catch (error) {
      state = state.copyWith(
        isAnalyzing: false,
        error: _friendlyError(error),
        clearAnalysisProgress: true,
      );
    }
  }

  Future<void> analyzeStartPosition() async {
    state = state.copyWith(
      isAnalyzing: true,
      clearError: true,
      analysisStepLabel: 'Baslangic pozisyonu analiz ediliyor',
      analysisCurrentStep: 0,
      analysisTotalSteps: 1,
    );
    try {
      await engine.start();
      await engine.setPosition(fen: Chess.initial.fen);
      final analysis = await engine.analyze(depth: 18, multiPv: 3);
      state = state.copyWith(
        isAnalyzing: false,
        analyses: <PositionAnalysis>[analysis],
        annotations: const <MoveAnnotation>[],
        currentPly: 0,
        analysisCurrentStep: 1,
        analysisTotalSteps: 1,
        clearAnalysisProgress: true,
      );
    } catch (error) {
      state = state.copyWith(
        isAnalyzing: false,
        error: _friendlyError(error),
        clearAnalysisProgress: true,
      );
    }
  }

  void jumpToPly(int ply) {
    // Normal ana hamleye zıplanıyor
    // Ancak eğer zıplanılan hamlede halihazırda tam bir varyasyon varsa da EN BAŞINDAN başlatmak daha mantıklı olabilir
    // Kullanıcının "hamle siliniyor" diyebilmesinin sebebi, oraya gidince otomatik varyantın EN SONUNA atlaması olabilir!
    // Bu yüzden zıpladığımızda manualLine'i boşaltalım, ancak varyant varsa stepForward ile girebilsinler.
    // YA DA varyantı olduğu gibi yükleyip sonuna gitsinler? Kullanıcı varyantın başında olmak ister!
    state = state.copyWith(
      currentPly: ply,
      manualLine: const <ParsedMove>[],
    );
  }

  void playManualMove(Move move) {
    final fen = state.currentFen;
    final position = Chess.fromSetup(Setup.parseFen(fen));
    
    if (!position.isLegal(move)) return;
    
    final (nextPosition, san) = position.makeSan(move);
    
    final newMove = ParsedMove(
      ply: state.currentPly + state.manualLine.length + 1,
      san: san,
      uci: move.uci,
      fenBefore: fen,
      fenAfter: nextPosition.fen,
      whiteMove: position.turn == Side.white, 
    );
    
    final newManualLine = [...state.manualLine, newMove];
    state = state.copyWith(
      manualLine: newManualLine,
      manualVariations: {
        ...state.manualVariations,
        state.currentPly: newManualLine,
      },
    );
  }

  void deleteVariation(int rootPly) {
    final updatedVariations = Map<int, List<ParsedMove>>.from(state.manualVariations);
    updatedVariations.remove(rootPly);

    state = state.copyWith(
        manualVariations: updatedVariations,
      manualLine: state.currentPly == rootPly ? const <ParsedMove>[] : state.manualLine,
    );
  }

  void stepBackward() {
    if (state.manualLine.isNotEmpty) {
      final newLine = List<ParsedMove>.from(state.manualLine)..removeLast();
      state = state.copyWith(manualLine: newLine);
    } else if (state.currentPly > 0) {
      jumpToPly(state.currentPly - 1);
    }
  }

  void stepForward() {
    final savedVariation = state.manualVariations[state.currentPly];
    if (savedVariation != null && savedVariation.length > state.manualLine.length) {
      // Varyasyonda ileri git
      final nextMove = savedVariation[state.manualLine.length];
      state = state.copyWith(manualLine: [...state.manualLine, nextMove]);
    } else {
      // Ana oyunda ileri git
      final currentGame = state.game;
      if (currentGame != null && state.currentPly < currentGame.moves.length) {
        jumpToPly(state.currentPly + 1);
      }
    }
  }

  List<MoveAnnotation> _buildAnnotations(
    List<ParsedMove> moves,
    List<PositionAnalysis> analyses,
  ) {
    final results = <MoveAnnotation>[];
    for (var i = 0; i < moves.length; i++) {
      final before = analyses[i].primaryLine?.score.toWhitePerspective(moves[i].whiteMove) ?? 0;
      final after = i + 1 < analyses.length
          ? analyses[i + 1].primaryLine?.score.toWhitePerspective(!moves[i].whiteMove) ?? before
          : before;
      final loss = (before - after).abs();
      final severity = switch (loss) {
        >= 250 => AnnotationSeverity.blunder,
        >= 120 => AnnotationSeverity.mistake,
        >= 60 => AnnotationSeverity.inaccuracy,
        _ => AnnotationSeverity.good,
      };

      results.add(
        MoveAnnotation(
          ply: moves[i].ply,
          san: moves[i].san,
          uci: moves[i].uci,
          phase: _phaseForPly(moves[i].ply),
          severity: severity,
          evalBefore: before,
          evalAfter: after,
          centipawnLoss: loss,
          note: _noteFor(severity, moves[i].whiteMove),
        ),
      );
    }
    return results;
  }

  GamePhase _phaseForPly(int ply) {
    if (ply <= 16) {
      return GamePhase.opening;
    }
    if (ply <= 60) {
      return GamePhase.middlegame;
    }
    return GamePhase.endgame;
  }

  String _noteFor(AnnotationSeverity severity, bool whiteMove) {
    final side = whiteMove ? 'Beyaz' : 'Siyah';
    return switch (severity) {
      AnnotationSeverity.good => '$side kabul edilebilir kaliteyi korudu.',
      AnnotationSeverity.inaccuracy => '$side daha etkin bir devam yolu kacirdi.',
      AnnotationSeverity.mistake => '$side burada somut eval kaybi verdi.',
      AnnotationSeverity.blunder => '$side kritik bir taktik veya savunma fikrini atladi.',
    };
  }

  String _friendlyError(Object error) {
    if (error is PgnImportException) {
      return error.message;
    }
    return error.toString();
  }
}
