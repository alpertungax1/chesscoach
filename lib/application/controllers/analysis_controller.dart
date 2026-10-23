import 'dart:async';
import 'dart:io' as io;
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:dartchess/dartchess.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/application/state/replay_timing.dart';
import 'package:chesscoach/data/repositories/analysis_repository.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/cbh_catalog.dart';
import 'package:chesscoach/domain/services/cbh_import_service.dart';
import 'package:chesscoach/domain/services/cbh_game_mapper.dart';
import 'package:chesscoach/domain/services/pgn_variation_tree.dart';
import 'package:chesscoach/domain/services/chesscom_service.dart';
import 'package:chesscoach/domain/services/cloud_eval_service.dart';
import 'package:chesscoach/domain/services/coach_service.dart';
import 'package:chesscoach/domain/services/hybrid_ai_analysis_service.dart';
import 'package:chesscoach/domain/services/lichess_service.dart';
import 'package:chesscoach/domain/services/learning_memory_service.dart';
import 'package:chesscoach/domain/services/opening_service.dart';
import 'package:chesscoach/domain/services/opening_explorer_service.dart';
import 'package:chesscoach/domain/services/pgn_service.dart';
import 'package:chesscoach/domain/services/tablebase_service.dart';
import 'package:chesscoach/engine/chess_engine.dart';
import 'package:chesscoach/engine/desktop_stockfish.dart';
import 'package:chesscoach/ui/notation_utils.dart';
import 'package:chesscoach/ui/platform/platform_utils.dart';
import 'package:chesscoach/util/centipawn_loss.dart';
import 'package:chesscoach/util/chess_phase.dart';
import 'package:chesscoach/util/text_encoding_utils.dart';

class AnalysisController extends StateNotifier<AnalysisState> {
  AnalysisController({
    required this.repository,
    required this.engine,
    required this.pgnImportService,
    required this.cbhImportService,
    required this.chessComService,
    required this.lichessService,
    required this.cloudEvalService,
    required this.tablebaseService,
    required this.openingExplorerService,
    required this.hybridAiAnalysisService,
    required this.learningMemoryService,
    required this.openingService,
    required this.coachService,
    required this.onLibraryChanged,
  }) : super(const AnalysisState());

  final AnalysisRepository repository;
  final ChessEngine engine;
  final PgnImportService pgnImportService;
  final CbhImportService cbhImportService;
  final ChessComService chessComService;
  final LichessService lichessService;
  final CloudEvalService cloudEvalService;
  final TablebaseService tablebaseService;
  final OpeningExplorerService openingExplorerService;
  final HybridAiAnalysisService hybridAiAnalysisService;
  final LearningMemoryService learningMemoryService;
  final OpeningService openingService;
  final CoachService coachService;
  final Future<void> Function() onLibraryChanged;
  int _analysisSequence = 0;
  Timer? _replayTimer;

  bool get hasCbhBrowser => state.cbhBrowser != null;
  int _liveAnalysisSequence = 0;

  @override
  void dispose() {
    _cancelReplayTimer();
    super.dispose();
  }

  Future<void> stopActiveAnalysis() async {
    _analysisSequence++;
    await engine.cancelAnalysis();
    await engine.stop();
    state = state.copyWith(
      isAnalyzing: false,
      analysisStepLabel: 'Analiz durduruldu',
      clearError: true,
      clearAnalysisProgress: true,
    );
  }

  Future<void> pickAndImportPgn() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final importDebugLines = <String>[];
    try {
      const allowedExtensions = <String>['pgn', 'cbh', 'cbv'];
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
        withData: false,
      );
      final pickedFile = result?.files.single;
      final filePath = pickedFile?.path;
      if (pickedFile == null || filePath == null || filePath.trim().isEmpty) {
        state = state.copyWith(isLoading: false);
        return;
      }

      importDebugLines.add('Dosya: $filePath');
      importDebugLines.add('Secilen ad: ${pickedFile.name}');
      importDebugLines.add('Picker uzantisi: ${pickedFile.extension ?? '-'}');
      final extension = _detectFileExtension(
        filePath: filePath,
        fileName: pickedFile.name,
        pickerExtension: pickedFile.extension,
      );
      importDebugLines.add('Algilanan uzanti: $extension');
      String raw;
      String? exportedPgnPath;
      List<StoredGame>? cbhGames;
      CbhImportStats? cbhStats;
      PgnImportBatchResult? pgnBatchResult;
      final looksBinary = await _looksLikeBinaryFile(filePath);
      importDebugLines.add('Binary dosya: ${looksBinary ? 'evet' : 'hayir'}');
      final preferStructuredImport = await _shouldUseStructuredImport(
        filePath: filePath,
        extension: extension,
      );
      importDebugLines.add(
        'Secilen import modu: ${preferStructuredImport ? extension : 'pgn'}',
      );
      if (preferStructuredImport) {
        if (extension == 'cbv') {
          importDebugLines.add('CBV arsivi aciliyor');
        }
        final located = await cbhImportService.locateCbhFile(filePath);
        importDebugLines.add('CBH dosyasi: $located');
        final family = await cbhImportService.inspectDatabaseFamily(located);
        importDebugLines.add(
          'CBH ailesi uzantilari: ${family.existingExtensions.isEmpty ? '-' : family.existingExtensions.join(', ')}',
        );
        importDebugLines.add(
          'CBH eksik uzantilari: ${family.missingExtensions.isEmpty ? '-' : family.missingExtensions.join(', ')}',
        );
        importDebugLines.add('CBH tahmini oyun sayisi: ${family.gameCount}');
        if (family.gameCount > cbhDirectImportLimit) {
          importDebugLines.add(
            'CBH tarayici acildi. ${family.gameCount} oyun tek seferde '
            'kutuphaneye yazilmaz.',
          );
          final page = await cbhImportService.readCatalog(located);
          state = state.copyWith(
            isLoading: false,
            cbhBrowser: CbhBrowserSession(page: page),
            importDebugInfo: importDebugLines.join('\n'),
            clearError: true,
            clearImportMessage: true,
          );
          return;
        }
        final conversion = await cbhImportService.convertToPgn(located);
        raw = conversion.rawPgn;
        exportedPgnPath = conversion.exportedPgnPath;
        cbhStats = conversion.stats;
        cbhGames = storedGamesFromCbhGames(
          conversion.games,
          debugLines: importDebugLines,
        );
        importDebugLines.add(
          'CBH donusumu tamamlandi: ${conversion.games.length} oyun',
        );
        importDebugLines.add('CBH istatistik: ${conversion.stats.summary}');
        importDebugLines.add(
          'CBH PGN boyutu: ${conversion.stats.outputBytes} bayt',
        );
        if (conversion.rawPgnOmitted) {
          importDebugLines.add('CBH rawPgn bellek siniri nedeniyle kirpildi.');
        }
        for (final warning in conversion.warnings.take(5)) {
          importDebugLines.add('CBH uyari: $warning');
        }
        importDebugLines.add('PGN cikti yolu: $exportedPgnPath');
      } else {
        raw = await _readPgnText(filePath);
        importDebugLines.add('PGN metni okundu: ${raw.length} karakter');
        pgnBatchResult = pgnImportService.importGamesWithReport(raw);
        importDebugLines.add(
          'PGN tespit edilen oyun bloklari: ${pgnBatchResult.detectedChunks}',
        );
        importDebugLines.add(
          'PGN atlanan bloklar: ${pgnBatchResult.skippedChunks}',
        );
      }
      final importedGames = cbhGames ??
          pgnBatchResult?.games ??
          await _importPgnWithCbhFallback(
            filePath: filePath,
            rawPgn: raw,
            debugLines: importDebugLines,
          );
      importDebugLines
          .add('Ice aktarilan oyun sayisi: ${importedGames.length}');
      StoredGame? latestImported;
      for (final imported in importedGames) {
        final opening = openingService.detect(
          imported.moves.map((move) => move.uci).toList(),
        );
        final enriched = imported.copyWith(opening: opening);
        final id = await repository.saveGame(enriched);
        latestImported = enriched.copyWith(id: id);
      }
      await onLibraryChanged();

      state = state.copyWith(
        isLoading: false,
        game: latestImported,
        manualLine: const <ParsedMove>[],
        currentManualPly: 0,
        moveTree: latestImported == null
            ? const <int, List<VariationNode>>{}
            : variationTreeFromPgn(latestImported.pgn),
        clearCbhBrowser: true,
        importMessage: switch (extension) {
          'cbh' =>
            '${importedGames.length} oyun CBH veritabanindan ice aktarildi. '
                '${cbhStats == null ? '' : '${cbhStats.summary}. '}'
                'PGN cikti: $exportedPgnPath',
          'cbv' => '${importedGames.length} oyun CBV arsivinden ice aktarildi. '
              '${cbhStats == null ? '' : '${cbhStats.summary}. '}'
              'PGN cikti: $exportedPgnPath',
          _ => '${importedGames.length} oyun PGN dosyasindan ice aktarildi.'
              '${(pgnBatchResult?.skippedChunks ?? 0) > 0 ? ' ${pgnBatchResult!.skippedChunks} blok atlandi.' : ''}',
        },
        importDebugInfo: importDebugLines.join('\n'),
        currentPly: 0,
        analyses: const <PositionAnalysis>[],
        annotations: const <MoveAnnotation>[],
        summary: null,
        clearAnalysisProgress: true,
        clearLiveAnalysis: true,
      );
    } catch (error) {
      importDebugLines.add('Hata: ${error.toString()}');
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(error),
        importDebugInfo: importDebugLines.join('\n'),
        clearImportMessage: true,
      );
    }
  }

  Future<void> loadDemoGame() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final imported =
          pgnImportService.importSingleGame(PgnImportService.samplePgn);
      final opening = openingService
          .detect(imported.moves.map((move) => move.uci).toList());
      final enriched = imported.copyWith(opening: opening);
      final id = await repository.saveGame(enriched);
      await onLibraryChanged();
      state = state.copyWith(
        isLoading: false,
        game: enriched.copyWith(id: id),
        importMessage: '1 ornek oyun yuklendi.',
        currentPly: 0,
        analyses: const <PositionAnalysis>[],
        annotations: const <MoveAnnotation>[],
        summary: null,
        clearAnalysisProgress: true,
        clearLiveAnalysis: true,
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(error),
        clearImportMessage: true,
      );
    }
  }

  Future<void> startManualGame({
    String whitePlayer = 'Beyaz',
    String blackPlayer = 'Siyah',
    String initialFen = kStartFen,
  }) async {
    stopReplay();
    final trimmedFen =
        initialFen.trim().isEmpty ? kStartFen : initialFen.trim();
    final headers = <String, String>{
      'Event': 'ChessCoach Manuel Oyun',
      'Site': 'Yerel',
      'Date': _pgnDate(DateTime.now()),
      'Round': '-',
      'White': whitePlayer,
      'Black': blackPlayer,
      'Result': '*',
    };
    if (trimmedFen != kStartFen) {
      headers['FEN'] = trimmedFen;
      headers['SetUp'] = '1';
    }
    state = state.copyWith(
      isLoading: false,
      isAnalyzing: false,
      game: StoredGame(
        id: null,
        title: '$whitePlayer - $blackPlayer',
        pgn: '',
        moves: const <ParsedMove>[],
        headers: headers,
        result: '*',
      ),
      currentPly: 0,
      analyses: const <PositionAnalysis>[],
      annotations: const <MoveAnnotation>[],
      summary: null,
      manualLine: const <ParsedMove>[],
      moveTree: const <int, List<VariationNode>>{},
      currentManualPly: 0,
      clearError: true,
      clearImportMessage: true,
      clearImportDebugInfo: true,
      clearAnalysisProgress: true,
      clearLiveAnalysis: true,
    );
  }

  Future<int> importLichessGames({
    required String username,
    int maxGames = 20,
    DateTime? fromDate,
    DateTime? toDate,
    bool ratedOnly = false,
    Set<String> timeClasses = const <String>{},
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final normalizedUsername = username.trim();
      if (normalizedUsername.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          importMessage:
              'Kullanici adi bos oldugu icin Lichess ice aktarma atlandi.',
          clearError: true,
        );
        return 0;
      }
      final filtersActive = fromDate != null ||
          toDate != null ||
          ratedOnly ||
          timeClasses.isNotEmpty;
      await repository.saveCloudImportPreferences(
        lichessUsername: normalizedUsername,
        lichessMaxGames: maxGames.clamp(1, 100),
      );
      final useCursorSync = !filtersActive;
      final previousCursorMs = useCursorSync
          ? await repository.remoteImportCursorMs(
              source: 'lichess',
              username: normalizedUsername,
            )
          : null;
      final response = await lichessService.fetchUserGames(
        username: normalizedUsername,
        maxGames: filtersActive ? math.max(maxGames * 5, 60) : maxGames,
        sinceMs: previousCursorMs,
      );
      final pgns = response.pgns;
      final filteredPgns = _applyRemoteImportFilters(
        pgns,
        fromDate: fromDate,
        toDate: toDate,
        ratedOnly: ratedOnly,
        timeClasses: timeClasses,
      ).take(maxGames).toList(growable: false);
      if (filteredPgns.isEmpty) {
        if (useCursorSync) {
          state = state.copyWith(
            isLoading: false,
            importMessage: 'Yeni Lichess oyunu bulunamadi.',
            clearError: true,
          );
          return 0;
        }
        throw const LichessImportException(
          'Secilen filtrelerle eslesen Lichess oyunu bulunamadi.',
        );
      }
      final imported = await _importFetchedPgns(filteredPgns);
      final newestCursorMs = response.newestCreatedAtMs;
      if (useCursorSync && newestCursorMs != null && newestCursorMs > 0) {
        await repository.saveRemoteImportCursorMs(
          source: 'lichess',
          username: normalizedUsername,
          cursorMs: newestCursorMs,
        );
      }
      return imported;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(error),
        clearImportMessage: true,
      );
      rethrow;
    }
  }

  Future<int> importChessComGames({
    required String username,
    int maxGames = 20,
    DateTime? fromDate,
    DateTime? toDate,
    bool ratedOnly = false,
    Set<String> timeClasses = const <String>{},
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final normalizedUsername = username.trim();
      if (normalizedUsername.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          importMessage:
              'Kullanici adi bos oldugu icin Chess.com ice aktarma atlandi.',
          clearError: true,
        );
        return 0;
      }
      final filtersActive = fromDate != null ||
          toDate != null ||
          ratedOnly ||
          timeClasses.isNotEmpty;
      await repository.saveCloudImportPreferences(
        chessComUsername: normalizedUsername,
        chessComMaxGames: maxGames.clamp(1, 100),
      );
      final useCursorSync = !filtersActive;
      final previousCursorMs = useCursorSync
          ? await repository.remoteImportCursorMs(
              source: 'chesscom',
              username: normalizedUsername,
            )
          : null;
      final response = await chessComService.fetchUserGames(
        username: normalizedUsername,
        maxGames: filtersActive ? math.max(maxGames * 5, 60) : maxGames,
        sinceMs: previousCursorMs,
      );
      final pgns = response.pgns;
      final filteredPgns = _applyRemoteImportFilters(
        pgns,
        fromDate: fromDate,
        toDate: toDate,
        ratedOnly: ratedOnly,
        timeClasses: timeClasses,
      ).take(maxGames).toList(growable: false);
      if (filteredPgns.isEmpty) {
        if (useCursorSync) {
          state = state.copyWith(
            isLoading: false,
            importMessage: 'Yeni Chess.com oyunu bulunamadi.',
            clearError: true,
          );
          return 0;
        }
        throw const ChessComImportException(
          'Secilen filtrelerle eslesen Chess.com oyunu bulunamadi.',
        );
      }
      final imported = await _importFetchedPgns(filteredPgns);
      final newestCursorMs = response.newestGameAtMs;
      if (useCursorSync && newestCursorMs != null && newestCursorMs > 0) {
        await repository.saveRemoteImportCursorMs(
          source: 'chesscom',
          username: normalizedUsername,
          cursorMs: newestCursorMs,
        );
      }
      return imported;
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(error),
        clearImportMessage: true,
      );
      rethrow;
    }
  }

  Future<SmartCloudSyncResult> runSmartCloudSync({
    String lichessUsername = '',
    String chessComUsername = '',
    int lichessMaxGames = 20,
    int chessComMaxGames = 20,
  }) async {
    final normalizedLichess = lichessUsername.trim();
    final normalizedChessCom = chessComUsername.trim();
    final normalizedLichessMaxGames = lichessMaxGames.clamp(1, 100);
    final normalizedChessComMaxGames = chessComMaxGames.clamp(1, 100);
    var lichessImported = 0;
    var chessComImported = 0;
    final notes = <String>[];
    if (normalizedLichess.isNotEmpty || normalizedChessCom.isNotEmpty) {
      await repository.saveCloudImportPreferences(
        lichessUsername: normalizedLichess.isEmpty ? null : normalizedLichess,
        chessComUsername:
            normalizedChessCom.isEmpty ? null : normalizedChessCom,
        lichessMaxGames: normalizedLichessMaxGames,
        chessComMaxGames: normalizedChessComMaxGames,
      );
    }

    if (normalizedLichess.isNotEmpty) {
      try {
        lichessImported = await importLichessGames(
          username: normalizedLichess,
          maxGames: normalizedLichessMaxGames,
        );
      } catch (error) {
        notes.add('Lichess: ${_friendlyError(error)}');
      }
    }

    if (normalizedChessCom.isNotEmpty) {
      try {
        chessComImported = await importChessComGames(
          username: normalizedChessCom,
          maxGames: normalizedChessComMaxGames,
        );
      } catch (error) {
        notes.add('Chess.com: ${_friendlyError(error)}');
      }
    }

    final summary =
        'Akilli senkron tamamlandi. Lichess: $lichessImported, Chess.com: $chessComImported';
    return SmartCloudSyncResult(
      lichessImported: lichessImported,
      chessComImported: chessComImported,
      notes: notes,
      summary: summary,
    );
  }

  Future<CloudImportPreferences> loadCloudImportPreferences() {
    return repository.loadCloudImportPreferences();
  }

  Future<SmartCloudSyncResult> runSmartCloudSyncWithSavedPreferences() async {
    final prefs = await loadCloudImportPreferences();
    return runSmartCloudSync(
      lichessUsername: prefs.lichessUsername ?? '',
      chessComUsername: prefs.chessComUsername ?? '',
      lichessMaxGames: prefs.lichessMaxGames,
      chessComMaxGames: prefs.chessComMaxGames,
    );
  }

  Future<void> loadGame(
    StoredGame storedGame, {
    bool preserveBatchSession = false,
    int? batchSelectedIndex,
  }) async {
    stopReplay();
    final game = await _resolveStoredGame(storedGame);
    var analyses = const <PositionAnalysis>[];
    var annotations = const <MoveAnnotation>[];
    var summary = game.summary;

    if (storedGame.id != null) {
      final bundle = await repository.loadGameBundle(storedGame.id!);
      if (bundle != null) {
        analyses = bundle.analyses;
        annotations = bundle.annotations;
        summary = bundle.summary;
      }
    }

    state = state.copyWith(
      game: game,
      currentPly: 0,
      analyses: analyses,
      annotations: annotations,
      summary: summary ?? game.summary,
      manualLine: const <ParsedMove>[],
      currentManualPly: 0,
      moveTree: variationTreeFromPgn(game.pgn),
      clearError: true,
      clearImportMessage: true,
      clearAnalysisProgress: true,
      clearLiveAnalysis: true,
      clearBatchSession: !preserveBatchSession,
      batchSelectedIndex: preserveBatchSession
          ? batchSelectedIndex ?? state.batchSelectedIndex
          : state.batchSelectedIndex,
    );
  }

  Future<void> analyzeCurrentGame({int depth = 18, int multiPv = 3}) async {
    stopReplay();
    var game = state.game;
    final shouldKeepAnalysisEphemeral =
        state.manualLine.isNotEmpty || _isUnsavedManualGame(game);
    if (state.manualLine.isNotEmpty || (game == null || game.moves.isEmpty)) {
      game = _buildSavableGameFromCurrentState();
      if (game != null) {
        state = state.copyWith(
          game: game,
          currentPly: 0,
          analyses: const <PositionAnalysis>[],
          annotations: const <MoveAnnotation>[],
          summary: null,
          clearLiveAnalysis: true,
        );
      }
    }
    if (game == null || game.moves.isEmpty) {
      return;
    }

    final effectiveDepth = isMobilePlatform && depth == 18 ? 8 : depth;
    final effectiveMultiPv = isMobilePlatform && multiPv == 3 ? 1 : multiPv;

    await _analyzeGame(
      game,
      depth: effectiveDepth,
      multiPv: effectiveMultiPv,
      batchCurrentGame: 1,
      batchTotalGames: 1,
      persistResult: !shouldKeepAnalysisEphemeral,
    );
  }

  Future<void> analyzeGames(
    List<StoredGame> games, {
    int depth = 18,
    int multiPv = 3,
    bool onlyUnanalyzed = false,
    bool protectSystem = true,
  }) async {
    await primeBatchSession(
      games,
      onlyUnanalyzed: onlyUnanalyzed,
    );

    final resolvedQueue = state.batchGames;
    if (resolvedQueue.isEmpty) {
      state = state.copyWith(
        error: onlyUnanalyzed
            ? 'Secili oyunlarin tamami zaten analizli ya da hamlesiz.'
            : 'Analiz icin hamlesi olan en az bir oyun secin.',
      );
      return;
    }

    final effectiveDepth = protectSystem
        ? _protectedDepth(
            requestedDepth: depth,
            batchSize: resolvedQueue.length,
          )
        : depth;
    final effectiveMultiPv = protectSystem
        ? _protectedMultiPv(
            requestedMultiPv: multiPv,
            batchSize: resolvedQueue.length,
          )
        : multiPv;

    state = state.copyWith(
      clearError: true,
    );

    for (var index = 0; index < resolvedQueue.length; index++) {
      final isLastGame = index == resolvedQueue.length - 1;
      await _analyzeGame(
        resolvedQueue[index],
        depth: effectiveDepth,
        multiPv: effectiveMultiPv,
        batchCurrentGame: index + 1,
        batchTotalGames: resolvedQueue.length,
        preserveProgress: !isLastGame,
        protectSystem: protectSystem,
      );

      if (state.error != null) {
        return;
      }

      if (protectSystem && !isLastGame) {
        await Future<void>.delayed(const Duration(milliseconds: 450));
      }
    }
  }

  Future<void> primeBatchSession(
    List<StoredGame> games, {
    required bool onlyUnanalyzed,
  }) async {
    final filteredGames = onlyUnanalyzed
        ? games.where((game) => game.summary == null).toList()
        : games;
    final resolvedQueue = <StoredGame>[];
    for (final game in filteredGames) {
      final resolved = await _resolveStoredGame(game);
      if (resolved.moves.isNotEmpty) {
        resolvedQueue.add(resolved);
      }
    }
    state = state.copyWith(
      batchGames: resolvedQueue,
      batchSelectedIndex: resolvedQueue.isEmpty ? -1 : 0,
      batchFailedGameKeys: const <String>[],
      batchRequestedGamesCount: games.length,
      game: resolvedQueue.isEmpty ? state.game : resolvedQueue.first,
      currentPly: 0,
      analyses: const <PositionAnalysis>[],
      annotations: const <MoveAnnotation>[],
      summary: null,
      clearError: true,
    );
  }

  Future<void> _analyzeGame(
    StoredGame inputGame, {
    required int depth,
    required int multiPv,
    required int batchCurrentGame,
    required int batchTotalGames,
    bool persistResult = true,
    bool preserveProgress = false,
    bool protectSystem = false,
  }) async {
    var game = await _resolveStoredGame(inputGame);

    final runId = ++_analysisSequence;
    if (state.isAnalyzing) {
      await engine.cancelAnalysis();
      await engine.stop();
    }

    state = state.copyWith(
      isAnalyzing: true,
      analysisRunId: runId,
      game: game,
      currentPly: 0,
      analyses: const <PositionAnalysis>[],
      annotations: const <MoveAnnotation>[],
      summary: null,
      batchGames: _updateBatchGameInList(state.batchGames, game),
      batchSelectedIndex: batchCurrentGame - 1,
      batchAnalysisCurrentGame: batchCurrentGame,
      batchAnalysisTotalGames: batchTotalGames,
      clearError: true,
      analysisStepLabel: _analysisLabel(
        batchCurrentGame: batchCurrentGame,
        batchTotalGames: batchTotalGames,
        detail: 'Motor hazirlaniyor',
      ),
      analysisCurrentStep: 0,
      analysisTotalSteps: game.moves.length,
    );
    try {
      final cloudPrefs = await repository.loadCloudImportPreferences();
      final explorerUser = cloudPrefs.lichessUsername?.trim();
      final analyses = <PositionAnalysis>[];
      var enginePrepared = false;
      // N moves need N+1 position evals so the last move gets a real after-score.
      final positionCount = game.moves.isEmpty ? 0 : game.moves.length + 1;
      for (var index = 0; index < positionCount; index++) {
        if (!_isActiveRun(runId)) {
          return;
        }
        final isFinalPosition = index == game.moves.length;
        final fen = isFinalPosition
            ? game.moves.last.fenAfter
            : game.moves[index].fenBefore;
        final plyHint =
            isFinalPosition ? game.moves.last.ply : game.moves[index].ply;
        state = state.copyWith(
          analysisStepLabel: _analysisLabel(
            batchCurrentGame: batchCurrentGame,
            batchTotalGames: batchTotalGames,
            detail: isFinalPosition
                ? 'Son pozisyon degerlendiriliyor'
                : '${((plyHint + 1) ~/ 2)}. hamle analiz ediliyor',
          ),
          analysisCurrentStep: index,
          analysisTotalSteps: positionCount,
        );
        PositionAnalysis? analysis;
        // Opening explorer is theory-only (not used alone for CPL). Prefer real eval.
        if (!isFinalPosition && plyHint <= 15) {
          analysis = await _tryOpeningBook(
            fen,
            multiPv: multiPv,
            playerUsername: (explorerUser == null || explorerUser.isEmpty)
                ? null
                : explorerUser,
          );
        }
        // Prefer engine/cloud/tablebase over book for annotation accuracy.
        final realEval = await _tryRemoteEval(
          fen,
          depth: depth,
          multiPv: multiPv,
        );
        if (realEval != null) {
          analysis = realEval;
        }
        if (!_isActiveRun(runId)) {
          return;
        }
        if (analysis == null ||
            CentipawnLoss.isBookOrTheorySource(analysis.source)) {
          // Book/theory alone is not enough for CPL — prefer local engine.
          if (!enginePrepared) {
            await engine.start();
            if (!_isActiveRun(runId)) {
              return;
            }
            await engine.newGame();
            if (!_isActiveRun(runId)) {
              return;
            }
            enginePrepared = true;
          }
          await engine.setPosition(fen: fen);
          if (!_isActiveRun(runId)) {
            return;
          }
          final engineAnalysis =
              await engine.analyze(depth: depth, multiPv: multiPv);
          analysis = engineAnalysis;
        }
        analyses.add(analysis);
        if (!_isActiveRun(runId)) {
          return;
        }
        state = state.copyWith(
          analysisCurrentStep: index + 1,
          analysisTotalSteps: positionCount,
        );
        if (protectSystem && (index + 1) % 4 == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 35));
        }
      }

      state = state.copyWith(
        analysisStepLabel: _analysisLabel(
          batchCurrentGame: batchCurrentGame,
          batchTotalGames: batchTotalGames,
          detail: 'Antrenor ozeti hazirlaniyor',
        ),
      );
      final annotations = _buildAnnotations(game.moves, analyses);
      final summary = coachService.buildSummary(
        game: game,
        annotations: annotations,
        opening: game.opening,
      );

      if (persistResult && game.id == null) {
        final id = await repository.saveGame(game);
        game = game.copyWith(id: id);
      }

      if (persistResult) {
        await repository.saveAnalysisBundle(
          gameId: game.id!,
          moves: game.moves,
          analyses: analyses,
          annotations: annotations,
          summary: summary,
        );
        await repository.saveLearnedPositionMemories(
          learningMemoryService.buildMemories(
            moves: game.moves,
            analyses: analyses,
            annotations: annotations,
            source: 'game-analysis',
          ),
        );
        await onLibraryChanged();
      }

      if (!_isActiveRun(runId)) {
        return;
      }
      state = state.copyWith(
        isAnalyzing: false,
        analyses: analyses,
        annotations: annotations,
        summary: summary,
        game: game.copyWith(summary: summary),
        batchGames: _updateBatchGameInList(
          state.batchGames,
          game.copyWith(summary: summary),
        ),
        batchFailedGameKeys: _removeFailedBatchGameKey(
          state.batchFailedGameKeys,
          game,
        ),
        clearAnalysisProgress: !preserveProgress,
        analysisStepLabel: preserveProgress
            ? _analysisLabel(
                batchCurrentGame: batchCurrentGame,
                batchTotalGames: batchTotalGames,
                detail: 'Tamamlandi, siradaki oyun hazirlaniyor',
              )
            : null,
      );
    } catch (error) {
      if (error is AnalysisCancelledException) {
        if (_isActiveRun(runId)) {
          state = state.copyWith(
            isAnalyzing: false,
            clearAnalysisProgress: true,
          );
        }
        return;
      }
      if (!_isActiveRun(runId)) {
        return;
      }
      state = state.copyWith(
        isAnalyzing: false,
        error: _friendlyError(error),
        batchFailedGameKeys: _appendFailedBatchGameKey(
          state.batchFailedGameKeys,
          game,
        ),
        clearAnalysisProgress: true,
      );
    }
  }

  Future<StoredGame> _resolveStoredGame(StoredGame storedGame) async {
    StoredGame game = storedGame;
    GameAnalysisSummary? summary = storedGame.summary;

    if (storedGame.id != null) {
      final bundle = await repository.loadGameBundle(storedGame.id!);
      if (bundle != null) {
        game = bundle.game;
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

    return game.copyWith(summary: summary ?? game.summary);
  }

  Future<void> selectBatchGame(int index) async {
    if (index < 0 || index >= state.batchGames.length) {
      return;
    }
    if (state.isAnalyzing && index != state.batchSelectedIndex) {
      return;
    }
    await loadGame(
      state.batchGames[index],
      preserveBatchSession: true,
      batchSelectedIndex: index,
    );
  }

  String _analysisLabel({
    required int batchCurrentGame,
    required int batchTotalGames,
    required String detail,
  }) {
    if (batchTotalGames <= 1) {
      return detail;
    }
    return 'Oyun $batchCurrentGame/$batchTotalGames • $detail';
  }

  int _protectedDepth({
    required int requestedDepth,
    required int batchSize,
  }) {
    if (batchSize >= 12) {
      return math.min(requestedDepth, 10);
    }
    if (batchSize >= 6) {
      return math.min(requestedDepth, 12);
    }
    if (batchSize >= 3) {
      return math.min(requestedDepth, 14);
    }
    return math.min(requestedDepth, 16);
  }

  int _protectedMultiPv({
    required int requestedMultiPv,
    required int batchSize,
  }) {
    if (batchSize >= 12) {
      return 1;
    }
    if (batchSize >= 6) {
      return math.min(requestedMultiPv, 2);
    }
    return math.min(requestedMultiPv, 3);
  }

  Future<PositionAnalysis?> _tryRemoteEval(
    String fen, {
    required int depth,
    required int multiPv,
  }) async {
    try {
      final tablebase = await tablebaseService.fetchExact(
        fen,
        multiPv: multiPv,
      );
      if (tablebase != null) {
        return tablebase;
      }
      if (depth < 8) {
        return null;
      }
      return await cloudEvalService.fetch(
        fen,
        multiPv: multiPv,
        minDepth: depth,
      );
    } catch (_) {
      return null;
    }
  }

  Future<PositionAnalysis?> _tryOpeningBook(
    String fen, {
    required int multiPv,
    String? playerUsername,
  }) async {
    try {
      return await openingExplorerService.fetchBookAnalysis(
        fen: fen,
        multiPv: multiPv,
        playerUsername: playerUsername,
      );
    } catch (_) {
      return null;
    }
  }

  Future<PositionAnalysis?> analyzeFenLocally(
    String fen, {
    int depth = 12,
    int multiPv = 1,
  }) async {
    if (state.isAnalyzing) {
      return null;
    }
    try {
      await engine.start();
      await engine.setPosition(fen: fen);
      return await engine.analyze(depth: depth, multiPv: multiPv);
    } catch (_) {
      return null;
    }
  }

  List<StoredGame> _updateBatchGameInList(
      List<StoredGame> games, StoredGame game) {
    if (games.isEmpty) {
      return games;
    }
    return games.map((item) => _isSameGame(item, game) ? game : item).toList();
  }

  bool _isSameGame(StoredGame left, StoredGame right) {
    if (left.id != null && right.id != null) {
      return left.id == right.id;
    }
    return left.title == right.title &&
        left.pgn == right.pgn &&
        left.createdAt == right.createdAt;
  }

  List<String> _appendFailedBatchGameKey(List<String> keys, StoredGame game) {
    final key = _gameTrackingKey(game);
    if (keys.contains(key)) {
      return keys;
    }
    return [...keys, key];
  }

  List<String> _removeFailedBatchGameKey(List<String> keys, StoredGame game) {
    final key = _gameTrackingKey(game);
    return keys.where((item) => item != key).toList();
  }

  String _gameTrackingKey(StoredGame game) {
    return '${game.id ?? '-'}|${game.title}|${game.createdAt?.toIso8601String() ?? '-'}';
  }

  Future<void> analyzeStartPosition() async {
    final runId = ++_analysisSequence;
    if (state.isAnalyzing) {
      await engine.cancelAnalysis();
      await engine.stop();
    }

    state = state.copyWith(
      isAnalyzing: true,
      analysisRunId: runId,
      clearError: true,
      analysisStepLabel: 'Baslangic pozisyonu analiz ediliyor',
      analysisCurrentStep: 0,
      analysisTotalSteps: 1,
    );
    try {
      final depth = isMobilePlatform ? 6 : 18;
      final multiPv = isMobilePlatform ? 1 : 3;
      PositionAnalysis? analysis = await _tryRemoteEval(
        Chess.initial.fen,
        depth: depth,
        multiPv: multiPv,
      );
      if (analysis == null) {
        await engine.start();
        if (!_isActiveRun(runId)) {
          return;
        }
        await engine.setPosition(fen: Chess.initial.fen);
        if (!_isActiveRun(runId)) {
          return;
        }
        analysis = await engine.analyze(depth: depth, multiPv: multiPv);
      }
      if (!_isActiveRun(runId)) {
        return;
      }
      state = state.copyWith(
        isAnalyzing: false,
        analyses: <PositionAnalysis>[analysis],
        annotations: const <MoveAnnotation>[],
        currentPly: 0,
        analysisCurrentStep: 1,
        analysisTotalSteps: 1,
        clearAnalysisProgress: true,
        clearLiveAnalysis: true,
      );
    } catch (error) {
      if (error is AnalysisCancelledException) {
        if (_isActiveRun(runId)) {
          state = state.copyWith(
            isAnalyzing: false,
            clearAnalysisProgress: true,
          );
        }
        return;
      }
      if (!_isActiveRun(runId)) {
        return;
      }
      state = state.copyWith(
        isAnalyzing: false,
        error: _friendlyError(error),
        clearAnalysisProgress: true,
      );
    }
  }

  void jumpToPly(int ply) {
    stopReplay();
    final maxPly = state.game?.moves.length ?? 0;
    final target = math.min(math.max(ply, 0), maxPly);
    state = state.copyWith(
      currentPly: target,
      manualLine: const <ParsedMove>[],
      currentManualPly: 0,
      isReplayPlaying: false,
      clearLiveAnalysis: true,
    );
  }

  void jumpToReplayPly(int ply) {
    stopReplay();
    _applyReplayPly(ply);
  }

  void _applyReplayPly(int ply) {
    final target = math.min(math.max(ply, 0), state.replayMaxPly);
    final lineEnd = state.currentPly + state.manualLine.length;
    if (state.manualLine.isNotEmpty &&
        target >= state.currentPly &&
        target <= lineEnd) {
      state = state.copyWith(
        currentManualPly: target - state.currentPly,
        clearLiveAnalysis: true,
      );
      return;
    }
    state = state.copyWith(
      currentPly: target,
      manualLine: const <ParsedMove>[],
      currentManualPly: 0,
      clearLiveAnalysis: true,
    );
  }

  void toggleReplay() {
    if (state.isReplayPlaying) {
      stopReplay();
    } else {
      startReplay();
    }
  }

  void startReplay() {
    final currentGame = state.game;
    if (currentGame == null || state.replayMaxPly <= 0) {
      return;
    }
    _cancelReplayTimer();
    if (state.replayPly >= state.replayMaxPly || state.isAtVariationEnd) {
      _applyReplayPly(0);
    }
    state = state.copyWith(
      isReplayPlaying: true,
      clearLiveAnalysis: true,
    );
    _scheduleReplayTimer();
  }

  void stopReplay() {
    _cancelReplayTimer();
    if (state.isReplayPlaying) {
      state = state.copyWith(isReplayPlaying: false);
    }
  }

  void setReplaySpeed(double speed) {
    final normalized =
        speed.isFinite && speed > 0 ? speed.clamp(0.25, 4.0).toDouble() : 1.0;
    state = state.copyWith(replaySpeed: normalized);
    if (state.isReplayPlaying) {
      _scheduleReplayTimer();
    }
  }

  void cycleReplaySpeed() {
    setReplaySpeed(nextReplaySpeed(state.replaySpeed));
  }

  void _cancelReplayTimer() {
    _replayTimer?.cancel();
    _replayTimer = null;
  }

  void _scheduleReplayTimer() {
    _cancelReplayTimer();
    _replayTimer = Timer.periodic(
      replayIntervalForSpeed(state.replaySpeed),
      (timer) {
        if (!state.isReplayPlaying) {
          _cancelReplayTimer();
          return;
        }
        _advanceReplay();
        if (!state.canReplayForward || state.replayPly >= state.replayMaxPly) {
          stopReplay();
        }
      },
    );
  }

  void _advanceReplay() {
    if (state.manualLine.isNotEmpty) {
      if (state.currentManualPly < state.manualLine.length) {
        state = state.copyWith(
          currentManualPly: state.currentManualPly + 1,
          clearLiveAnalysis: true,
        );
      }
      return;
    }
    final currentGame = state.game;
    if (currentGame != null && state.currentPly < currentGame.moves.length) {
      state = state.copyWith(
        currentPly: state.currentPly + 1,
        currentManualPly: 0,
        clearLiveAnalysis: true,
      );
    }
  }

  void playManualMove(Move move) {
    stopReplay();
    var rootPly = state.currentPly;
    var fen = state.currentFen;
    var truncatedLine = state.manualLine.sublist(0, state.currentManualPly);
    Position position = Chess.fromSetup(Setup.parseFen(fen));

    if (!position.isLegal(move)) {
      final fallback = _manualFallbackContextForFinishedPosition(move);
      if (fallback == null) {
        return;
      }
      rootPly = fallback.rootPly;
      fen = fallback.fen;
      truncatedLine = fallback.path;
      position = fallback.position;
    }

    final (nextPosition, san) = position.makeSan(move);

    final newMove = ParsedMove(
      ply: rootPly + truncatedLine.length + 1,
      san: san,
      uci: move.uci,
      fenBefore: fen,
      fenAfter: nextPosition.fen,
      whiteMove: position.turn == Side.white,
    );

    // Ağaca ekleme veya ağaçta bulma mantığı
    final currentTree = state.moveTree[rootPly] ?? [];
    final updatedTree = _insertIntoTree(currentTree, truncatedLine, 0, newMove);

    final newManualLine = [...truncatedLine, newMove];
    final liveRunId = ++_liveAnalysisSequence;
    state = state.copyWith(
      currentPly: rootPly,
      manualLine: newManualLine,
      currentManualPly: newManualLine.length,
      moveTree: {
        ...state.moveTree,
        rootPly: updatedTree,
      },
      liveAnalysisRunId: liveRunId,
      isLiveAnalyzing: true,
      livePositionAnalysis: null,
      liveAnalysisSource: null,
    );
    unawaited(_evaluateManualPosition(nextPosition.fen, runId: liveRunId));
  }

  _ManualMoveContext? _manualFallbackContextForFinishedPosition(Move move) {
    final currentPosition = Chess.fromSetup(Setup.parseFen(state.currentFen));
    final noLegalMoves = currentPosition.legalMoves.isEmpty;
    if (!noLegalMoves) {
      return null;
    }

    if (state.currentManualPly > 0 && state.manualLine.isNotEmpty) {
      final previousMove = state.manualLine[state.currentManualPly - 1];
      final previousFen = previousMove.fenBefore;
      final previousPosition = Chess.fromSetup(Setup.parseFen(previousFen));
      if (!previousPosition.isLegal(move)) {
        return null;
      }
      return _ManualMoveContext(
        rootPly: state.currentPly,
        fen: previousFen,
        path: state.manualLine.sublist(0, state.currentManualPly - 1),
        position: previousPosition,
      );
    }

    final game = state.game;
    if (game == null || state.currentPly <= 0 || game.moves.isEmpty) {
      return null;
    }

    final previousMove = game.moves[state.currentPly - 1];
    final previousFen = previousMove.fenBefore;
    final previousPosition = Chess.fromSetup(Setup.parseFen(previousFen));
    if (!previousPosition.isLegal(move)) {
      return null;
    }
    return _ManualMoveContext(
      rootPly: state.currentPly - 1,
      fen: previousFen,
      path: const <ParsedMove>[],
      position: previousPosition,
    );
  }

  Future<void> _evaluateManualPosition(
    String fen, {
    required int runId,
  }) async {
    try {
      final manualPly = state.currentPly + state.currentManualPly;
      final preferOpeningBook = manualPly <= 16;
      final result = await hybridAiAnalysisService.analyzePosition(
        fen: fen,
        depth: isMobilePlatform ? 10 : 14,
        multiPv: 1,
        preferOpeningBook: preferOpeningBook,
        localAnalyze: analyzeFenLocally,
      );
      if (!_isActiveLiveRun(runId)) {
        return;
      }
      state = state.copyWith(
        livePositionAnalysis: result?.analysis,
        liveAnalysisSource: result?.source,
        isLiveAnalyzing: false,
      );
    } catch (_) {
      if (!_isActiveLiveRun(runId)) {
        return;
      }
      state = state.copyWith(
        isLiveAnalyzing: false,
      );
    }
  }

  Future<void> saveCurrentManualGame({
    String? whitePlayer,
    String? blackPlayer,
    String? eventName,
    String? site,
    String? round,
    String? date,
    String? openingTag,
    String? gameNote,
    String result = '*',
  }) async {
    stopReplay();
    final built = _buildSavableGameFromCurrentState(
      whitePlayer: whitePlayer,
      blackPlayer: blackPlayer,
      eventName: eventName,
      site: site,
      round: round,
      date: date,
      openingTag: openingTag,
      gameNote: gameNote,
      result: result,
    );
    if (built == null) {
      throw StateError('Kaydetmek icin en az bir hamle gerekli.');
    }
    final opening = openingService.detect(
      built.moves.map((move) => move.uci).toList(),
    );
    final enriched = built.copyWith(opening: opening);
    final id = await repository.saveGame(enriched);
    if (state.summary != null &&
        state.analyses.length == enriched.moves.length &&
        state.analyses.isNotEmpty) {
      await repository.saveAnalysisBundle(
        gameId: id,
        moves: enriched.moves,
        analyses: state.analyses,
        annotations: state.annotations,
        summary: state.summary!,
      );
    }
    await onLibraryChanged();
    state = state.copyWith(
      game: enriched.copyWith(id: id, summary: state.summary),
      currentPly: 0,
      manualLine: const <ParsedMove>[],
      currentManualPly: 0,
      importMessage: 'Manuel oyun kutuphaneye eklendi.',
      clearError: true,
      clearAnalysisProgress: true,
      clearLiveAnalysis: true,
    );
  }

  List<VariationNode> _insertIntoTree(List<VariationNode> nodes,
      List<ParsedMove> path, int pathIndex, ParsedMove newMove) {
    if (pathIndex == path.length) {
      // Yolun sonuna geldik, yeni hamleyi ekle (ya da varsa aynısını bırak)
      final existingIndex = nodes.indexWhere((n) => n.move.uci == newMove.uci);
      if (existingIndex >= 0) {
        return nodes; // Zaten var
      }
      return [...nodes, VariationNode(move: newMove)];
    }

    final currentMoveInPath = path[pathIndex];
    final existingIndex =
        nodes.indexWhere((n) => n.move.uci == currentMoveInPath.uci);

    if (existingIndex >= 0) {
      // Düğüm var, içine gir
      final node = nodes[existingIndex];
      // Recursive olarak çocuğu güncelle
      final updatedVariations =
          _insertIntoTree(node.variations, path, pathIndex + 1, newMove);
      final updatedNode = node.copyWith(variations: updatedVariations);

      final newNodes = List<VariationNode>.from(nodes);
      newNodes[existingIndex] = updatedNode;
      return newNodes;
    } else {
      // Ağaç verisinde yolumuzdaki düğüm yoksa (olmaması anormal bir durumdur amma velakin)
      // yeniden inşa ederek ilerleyelim
      final newNode = VariationNode(
        move: currentMoveInPath,
        variations: _insertIntoTree([], path, pathIndex + 1, newMove),
      );
      return [...nodes, newNode];
    }
  }

  void deleteVariation(int rootPly) {
    stopReplay();
    // Tüm ağacı veya özel bir dalı silmek için öncelikle rootPly'deki ağacı kaldıralım.
    // Chess.com da olduğu gibi sağ tıklandığında varyasyonu bütünüyle temizlemeye yarayacak.
    final updatedTree = Map<int, List<VariationNode>>.from(state.moveTree);
    updatedTree.remove(rootPly);

    state = state.copyWith(
      moveTree: updatedTree,
      manualLine:
          state.currentPly == rootPly ? const <ParsedMove>[] : state.manualLine,
      currentManualPly:
          state.currentPly == rootPly ? 0 : state.currentManualPly,
    );
  }

  void jumpToManualPath(List<ParsedMove> path, int manualPly) {
    stopReplay();
    if (manualPly >= 0 && manualPly <= path.length) {
      state = state.copyWith(
        manualLine: path,
        currentManualPly: manualPly,
        clearLiveAnalysis: true,
      );
    }
  }

  void jumpToVariation(int rootPly, List<ParsedMove> path, int manualPly) {
    stopReplay();
    state = state.copyWith(
      currentPly: rootPly,
      manualLine: path,
      currentManualPly: manualPly,
      clearLiveAnalysis: true,
    );
  }

  void jumpToManualPly(int manualPly) {
    jumpToManualPath(state.manualLine, manualPly);
  }

  void stepBackward() {
    stopReplay();
    if (state.currentManualPly > 0) {
      state = state.copyWith(
        currentManualPly: state.currentManualPly - 1,
        clearLiveAnalysis: true,
      );
    } else if (state.currentPly > 0) {
      _applyReplayPly(state.currentPly - 1);
    }
  }

  void stepForward() {
    stopReplay();
    _advanceReplay();
  }

  List<MoveAnnotation> _buildAnnotations(
    List<ParsedMove> moves,
    List<PositionAnalysis> analyses,
  ) {
    final results = <MoveAnnotation>[];
    for (var i = 0; i < moves.length; i++) {
      if (i >= analyses.length) {
        break;
      }
      final move = moves[i];
      final beforeAnalysis = analyses[i];
      final afterAnalysis = i + 1 < analyses.length ? analyses[i + 1] : null;

      final before = beforeAnalysis.primaryLine?.score
              .toWhitePerspective(move.whiteMove) ??
          0;
      final after = afterAnalysis?.primaryLine?.score
              .toWhitePerspective(!move.whiteMove) ??
          before;

      final bestMove = beforeAnalysis.bestMove ??
          beforeAnalysis.primaryLine?.principalVariation.firstOrNull;
      final playedIsBest =
          bestMove != null && bestMove.isNotEmpty && bestMove == move.uci;

      // Skip CPL when mixing book/theory scores with real evals.
      final mixedBookSources =
          CentipawnLoss.isBookOrTheorySource(beforeAnalysis.source) ||
              CentipawnLoss.isBookOrTheorySource(afterAnalysis?.source);

      int loss;
      AnnotationSeverity severity;
      if (playedIsBest || mixedBookSources) {
        loss = 0;
        severity = AnnotationSeverity.good;
      } else {
        loss = CentipawnLoss.compute(
          evalBeforeWhite: before,
          evalAfterWhite: after,
          whiteMoved: move.whiteMove,
        );
        severity = CentipawnLoss.severityFor(loss);
      }

      results.add(
        MoveAnnotation(
          ply: move.ply,
          san: move.san,
          uci: move.uci,
          phase: ChessPhase.detect(fen: move.fenBefore, ply: move.ply),
          severity: severity,
          evalBefore: before,
          evalAfter: after,
          centipawnLoss: loss,
          note: _noteFor(
            severity: severity,
            whiteMove: move.whiteMove,
            playedUci: move.uci,
            bestUci: bestMove,
            san: move.san,
          ),
        ),
      );
    }
    return results;
  }

  String _noteFor({
    required AnnotationSeverity severity,
    required bool whiteMove,
    required String playedUci,
    required String? bestUci,
    required String san,
  }) {
    final side = whiteMove ? 'Beyaz' : 'Siyah';
    final bestHint =
        (bestUci != null && bestUci.isNotEmpty && bestUci != playedUci)
            ? ' Motor tercihi: $bestUci.'
            : '';
    final tactical = san.contains('#')
        ? ' Mat tehdidi/hamlesi soz konusu.'
        : san.contains('+')
            ? ' Sah verildi.'
            : san.contains('x')
                ? ' Alma (capture) iceriyor.'
                : '';
    return switch (severity) {
      AnnotationSeverity.good =>
        '$side kabul edilebilir kaliteyi korudu.$tactical',
      AnnotationSeverity.inaccuracy =>
        '$side daha etkin bir devam yolu kacirdi.$bestHint$tactical',
      AnnotationSeverity.mistake =>
        '$side burada somut eval kaybi verdi.$bestHint$tactical',
      AnnotationSeverity.blunder =>
        '$side kritik bir taktik veya savunma fikrini atladi.$bestHint$tactical',
    };
  }

  String _friendlyError(Object error) {
    if (error is AnalysisCancelledException) {
      return 'Analiz iptal edildi.';
    }
    if (error is PgnImportException) {
      return error.message;
    }
    if (error is CbhImportException) {
      return error.message;
    }
    if (error is ChessComImportException) {
      return error.message;
    }
    if (error is LichessImportException) {
      return error.message;
    }
    if (error is TimeoutException) {
      return isMobilePlatform
          ? 'Mobil motor zaman asimina ugradi. Yerlesik motoru secip tekrar deneyin veya daha hafif bir test kullanin.'
          : 'Motor yanit vermedi. Stockfish baglantisini kontrol edin.';
    }
    return error.toString();
  }

  bool _isUnsavedManualGame(StoredGame? game) {
    if (game == null || game.id != null || game.moves.isEmpty) {
      return false;
    }
    return (game.headers['Event'] ?? '').contains('Manuel');
  }

  List<ParsedMove> _currentSavableMoves() {
    if (state.manualLine.isEmpty) {
      return List<ParsedMove>.from(state.game?.moves ?? const <ParsedMove>[]);
    }

    final baseGame = state.game;
    final baseMoves = <ParsedMove>[];
    if (baseGame != null && baseGame.moves.isNotEmpty && state.currentPly > 0) {
      baseMoves.addAll(baseGame.moves.take(state.currentPly));
    }
    baseMoves.addAll(state.manualLine);
    return baseMoves;
  }

  StoredGame? _buildSavableGameFromCurrentState({
    String? whitePlayer,
    String? blackPlayer,
    String? eventName,
    String? site,
    String? round,
    String? date,
    String? openingTag,
    String? gameNote,
    String result = '*',
  }) {
    final savableMoves = _currentSavableMoves();
    if (savableMoves.isEmpty) {
      return null;
    }
    final baseHeaders = state.game?.headers ?? const <String, String>{};
    final resolvedWhite =
        (whitePlayer ?? baseHeaders['White'] ?? 'Beyaz').trim().isEmpty
            ? 'Beyaz'
            : (whitePlayer ?? baseHeaders['White'] ?? 'Beyaz').trim();
    final resolvedBlack =
        (blackPlayer ?? baseHeaders['Black'] ?? 'Siyah').trim().isEmpty
            ? 'Siyah'
            : (blackPlayer ?? baseHeaders['Black'] ?? 'Siyah').trim();
    final resolvedEvent =
        (eventName ?? baseHeaders['Event'] ?? 'ChessCoach Manuel Oyun')
                .trim()
                .isEmpty
            ? 'ChessCoach Manuel Oyun'
            : (eventName ?? baseHeaders['Event'] ?? 'ChessCoach Manuel Oyun')
                .trim();
    final resolvedSite = (site ?? baseHeaders['Site'] ?? 'Yerel').trim().isEmpty
        ? 'Yerel'
        : (site ?? baseHeaders['Site'] ?? 'Yerel').trim();
    final resolvedRound = (round ?? baseHeaders['Round'] ?? '-').trim().isEmpty
        ? '-'
        : (round ?? baseHeaders['Round'] ?? '-').trim();
    final resolvedDate =
        (date ?? baseHeaders['Date'] ?? _pgnDate(DateTime.now())).trim().isEmpty
            ? _pgnDate(DateTime.now())
            : (date ?? baseHeaders['Date'] ?? _pgnDate(DateTime.now())).trim();
    final resolvedOpeningTag =
        (openingTag ?? baseHeaders['OpeningTag'] ?? '').trim();
    final resolvedGameNote =
        (gameNote ?? baseHeaders['ChessCoachNote'] ?? '').trim();
    final headers = <String, String>{
      'Event': resolvedEvent,
      'Site': resolvedSite,
      'Date': resolvedDate,
      'Round': resolvedRound,
      'White': resolvedWhite,
      'Black': resolvedBlack,
      'Result': result,
    };
    if (resolvedOpeningTag.isNotEmpty) {
      headers['OpeningTag'] = resolvedOpeningTag;
    }
    if (resolvedGameNote.isNotEmpty) {
      headers['ChessCoachNote'] = resolvedGameNote;
    }
    final baseFen = baseHeaders['FEN']?.trim();
    if (baseFen != null && baseFen.isNotEmpty) {
      headers['FEN'] = baseFen;
      headers['SetUp'] = '1';
    }
    final title = '$resolvedWhite - $resolvedBlack';
    final pgn = _buildManualPgn(
      headers,
      savableMoves,
      result,
      gameNote: resolvedGameNote,
    );
    return StoredGame(
      id: state.manualLine.isEmpty ? state.game?.id : null,
      title: title,
      pgn: pgn,
      moves: savableMoves,
      headers: headers,
      result: result,
      createdAt: state.game?.createdAt ?? DateTime.now(),
    );
  }

  String _buildManualPgn(
    Map<String, String> headers,
    List<ParsedMove> moves,
    String result, {
    String gameNote = '',
  }) {
    final buffer = StringBuffer();
    for (final entry in headers.entries) {
      buffer.writeln('[${entry.key} "${entry.value}"]');
    }
    buffer.writeln();
    if (gameNote.trim().isNotEmpty) {
      final sanitizedNote =
          gameNote.replaceAll('{', '(').replaceAll('}', ')').trim();
      buffer.writeln('{$sanitizedNote}');
    }
    final notation = formatNotationLine(moves);
    if (notation.isNotEmpty) {
      buffer.write(notation);
      buffer.write(' ');
    }
    buffer.write(result);
    return buffer.toString().trim();
  }

  String _pgnDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}.$month.$day';
  }

  Iterable<String> _applyRemoteImportFilters(
    List<String> pgns, {
    DateTime? fromDate,
    DateTime? toDate,
    required bool ratedOnly,
    required Set<String> timeClasses,
  }) sync* {
    final normalizedClasses = timeClasses
        .map((value) => value.trim().toLowerCase())
        .where((value) => value.isNotEmpty)
        .toSet();
    for (final pgn in pgns) {
      final headers = _extractPgnHeaders(pgn);
      if (!_matchesRemoteDate(headers, fromDate: fromDate, toDate: toDate)) {
        continue;
      }
      if (ratedOnly && !_isRatedRemoteGame(headers)) {
        continue;
      }
      if (normalizedClasses.isNotEmpty) {
        final speed = _inferRemoteTimeClass(headers);
        if (!normalizedClasses.contains(speed)) {
          continue;
        }
      }
      yield pgn;
    }
  }

  Map<String, String> _extractPgnHeaders(String pgn) {
    final headers = <String, String>{};
    final matches = RegExp(
      r'^\[(\w+)\s+"(.*)"\]$',
      multiLine: true,
    ).allMatches(pgn);
    for (final match in matches) {
      headers[match.group(1)!] = match.group(2) ?? '';
    }
    return headers;
  }

  bool _matchesRemoteDate(
    Map<String, String> headers, {
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    if (fromDate == null && toDate == null) {
      return true;
    }
    final rawDate = headers['Date']?.trim() ?? '';
    if (rawDate.isEmpty || rawDate.contains('?')) {
      return false;
    }
    final parsed = DateTime.tryParse(rawDate.replaceAll('.', '-'));
    if (parsed == null) {
      return false;
    }
    final gameDay = DateTime(parsed.year, parsed.month, parsed.day);
    if (fromDate != null) {
      final fromDay = DateTime(fromDate.year, fromDate.month, fromDate.day);
      if (gameDay.isBefore(fromDay)) {
        return false;
      }
    }
    if (toDate != null) {
      final toDay = DateTime(toDate.year, toDate.month, toDate.day);
      if (gameDay.isAfter(toDay)) {
        return false;
      }
    }
    return true;
  }

  bool _isRatedRemoteGame(Map<String, String> headers) {
    final rated = headers['Rated']?.trim().toLowerCase();
    if (rated == 'true' || rated == 'yes' || rated == '1') {
      return true;
    }
    final event = (headers['Event'] ?? '').toLowerCase();
    return event.contains('rated');
  }

  String _inferRemoteTimeClass(Map<String, String> headers) {
    final explicit =
        (headers['TimeClass'] ?? headers['Speed'] ?? '').trim().toLowerCase();
    if (explicit.contains('classical')) {
      return 'classical';
    }
    if (explicit.contains('rapid')) {
      return 'rapid';
    }
    if (explicit.contains('blitz') || explicit.contains('bullet')) {
      return 'blitz';
    }

    final event = (headers['Event'] ?? '').toLowerCase();
    if (event.contains('classical')) {
      return 'classical';
    }
    if (event.contains('rapid')) {
      return 'rapid';
    }
    if (event.contains('blitz') || event.contains('bullet')) {
      return 'blitz';
    }

    final timeControl = headers['TimeControl']?.trim() ?? '';
    final baseSeconds = _parseBaseSeconds(timeControl);
    if (baseSeconds >= 1500) {
      return 'classical';
    }
    if (baseSeconds >= 480) {
      return 'rapid';
    }
    return 'blitz';
  }

  int _parseBaseSeconds(String raw) {
    if (raw.isEmpty || raw == '-') {
      return 0;
    }
    final firstPart = raw.split(':').first.split('+').first.trim();
    if (firstPart.contains('/')) {
      final segment = firstPart.split('/').last.trim();
      return int.tryParse(segment) ?? 0;
    }
    return int.tryParse(firstPart) ?? 0;
  }

  Future<int> _importFetchedPgns(List<String> pgns) async {
    StoredGame? latestImported;
    var importedCount = 0;

    for (final pgn in pgns) {
      try {
        final imported = pgnImportService.importSingleGame(pgn);
        final opening = openingService.detect(
          imported.moves.map((move) => move.uci).toList(),
        );
        final enriched = imported.copyWith(opening: opening);
        final id = await repository.saveGame(enriched);
        latestImported = enriched.copyWith(id: id);
        importedCount++;
      } on PgnImportException {
        continue;
      }
    }

    await onLibraryChanged();

    state = state.copyWith(
      isLoading: false,
      game: latestImported ?? state.game,
      importMessage: '$importedCount oyun ice aktarildi.',
      currentPly: latestImported == null ? state.currentPly : 0,
      analyses:
          latestImported == null ? state.analyses : const <PositionAnalysis>[],
      annotations:
          latestImported == null ? state.annotations : const <MoveAnnotation>[],
      summary: latestImported == null ? state.summary : null,
      clearAnalysisProgress: true,
      clearLiveAnalysis: latestImported != null,
    );

    if (importedCount == 0) {
      throw const PgnImportException(
        'Oyunlar alindi ama kayda uygun PGN bulunamadi.',
      );
    }

    return importedCount;
  }

  Future<int> cleanupDuplicateGames() async {
    final removedCount = await repository.removeDuplicateGames();
    await onLibraryChanged();
    state = state.copyWith(
      importMessage: removedCount == 0
          ? 'Ayni oyun bulunamadi.'
          : '$removedCount tekrar oyun temizlendi.',
      clearError: true,
      clearImportDebugInfo: true,
    );
    return removedCount;
  }

  Future<int> repairGameTextEncoding() async {
    final repairedCount = await repository.repairGameTextEncoding();
    await onLibraryChanged();
    state = state.copyWith(
      importMessage: repairedCount == 0
          ? 'Karakter sorunu bulunan oyun bulunamadi.'
          : '$repairedCount oyun metni duzeltildi.',
      clearError: true,
      clearImportDebugInfo: true,
    );
    return repairedCount;
  }

  bool _isActiveRun(int runId) => state.analysisRunId == runId;

  bool _isActiveLiveRun(int runId) => state.liveAnalysisRunId == runId;

  void dismissImportMessage() {
    state = state.copyWith(
      clearImportMessage: true,
      clearImportDebugInfo: true,
    );
  }

  void dismissCbhBrowser() {
    state = state.copyWith(clearCbhBrowser: true);
  }

  Future<void> searchCbhBrowser({
    String? query,
    String? result,
    String? eco,
    int? page,
  }) async {
    final session = state.cbhBrowser;
    if (session == null) {
      return;
    }
    final current = session.page;
    state = state.copyWith(
      cbhBrowser: session.copyWith(isBusy: true, clearStatus: true),
    );
    try {
      final next = await cbhImportService.readCatalog(
        current.path,
        query: query ?? current.query,
        result: result ?? current.result,
        eco: eco ?? current.eco,
        page: page ?? 0,
      );
      final latest = state.cbhBrowser;
      if (latest == null) {
        return;
      }
      state = state.copyWith(
        cbhBrowser: latest.copyWith(
          page: next,
          selectedIndexes: const <int>[],
          isBusy: false,
          clearStatus: true,
        ),
        clearError: true,
      );
    } catch (error) {
      final latest = state.cbhBrowser;
      state = state.copyWith(
        cbhBrowser: latest?.copyWith(
          isBusy: false,
          status: _friendlyError(error),
        ),
        error: _friendlyError(error),
      );
    }
  }

  void toggleCbhBrowserSelection(int index) {
    final session = state.cbhBrowser;
    if (session == null) {
      return;
    }
    final selected = List<int>.from(session.selectedIndexes);
    if (!selected.remove(index)) {
      selected.add(index);
    }
    selected.sort();
    state = state.copyWith(
      cbhBrowser: session.copyWith(selectedIndexes: selected),
    );
  }

  Future<void> openCbhBrowserGame(int index) async {
    stopReplay();
    final session = state.cbhBrowser;
    if (session == null) {
      return;
    }
    state = state.copyWith(
      cbhBrowser: session.copyWith(isBusy: true, clearStatus: true),
      isLoading: true,
      clearError: true,
    );
    try {
      final batch = await cbhImportService.readGames(
        session.page.path,
        <int>[index],
        includeAnnotations: true,
      );
      final stored = storedGamesFromCbhGames(batch.games);
      final opening = openingService.detect(
        stored.first.moves.map((move) => move.uci).toList(),
      );
      final enriched = stored.first.copyWith(opening: opening);
      final id = await repository.saveGame(enriched);
      final saved = enriched.copyWith(id: id);
      await onLibraryChanged();
      state = state.copyWith(
        isLoading: false,
        game: saved,
        currentPly: 0,
        analyses: const <PositionAnalysis>[],
        annotations: const <MoveAnnotation>[],
        summary: null,
        manualLine: const <ParsedMove>[],
        currentManualPly: 0,
        moveTree: variationTreeFromPgn(saved.pgn),
        clearCbhBrowser: true,
        clearLiveAnalysis: true,
        clearAnalysisProgress: true,
        importMessage: '${saved.localizedTitle} acildi ve kutuphaneye eklendi.',
        clearError: true,
      );
    } catch (error) {
      final latest = state.cbhBrowser;
      state = state.copyWith(
        isLoading: false,
        cbhBrowser: latest?.copyWith(
          isBusy: false,
          status: _friendlyError(error),
        ),
        error: _friendlyError(error),
      );
    }
  }

  Future<int> importCbhBrowserGames(List<int> indexes) async {
    final session = state.cbhBrowser;
    if (session == null) {
      return 0;
    }
    if (indexes.isEmpty) {
      state = state.copyWith(
        isLoading: false,
        cbhBrowser: session.copyWith(
          isBusy: false,
          status: 'Bu filtreyle aktarilacak oyun yok.',
        ),
      );
      return 0;
    }
    final capped = indexes.take(cbhImportBatchLimit).toList(growable: false);
    state = state.copyWith(
      cbhBrowser: session.copyWith(isBusy: true, clearStatus: true),
      isLoading: true,
      clearError: true,
    );
    try {
      final batch = await cbhImportService.readGames(
        session.page.path,
        capped,
      );
      final stored = storedGamesFromCbhGames(batch.games);
      StoredGame? latest;
      for (final game in stored) {
        final opening = openingService.detect(
          game.moves.map((move) => move.uci).toList(),
        );
        final enriched = game.copyWith(opening: opening);
        final id = await repository.saveGame(enriched);
        latest = enriched.copyWith(id: id);
      }
      await onLibraryChanged();
      final skippedNote = batch.skippedGames == 0
          ? ''
          : ' ${batch.skippedGames} kayit atlandi.';
      state = state.copyWith(
        isLoading: false,
        game: latest,
        currentPly: 0,
        analyses: const <PositionAnalysis>[],
        annotations: const <MoveAnnotation>[],
        summary: null,
        manualLine: const <ParsedMove>[],
        currentManualPly: 0,
        moveTree: latest == null
            ? const <int, List<VariationNode>>{}
            : variationTreeFromPgn(latest.pgn),
        clearCbhBrowser: true,
        clearLiveAnalysis: true,
        clearAnalysisProgress: true,
        importMessage:
            '${stored.length} oyun ChessBase tarayicisindan kutuphaneye alindi.$skippedNote',
        clearError: true,
      );
      return stored.length;
    } catch (error) {
      final latest = state.cbhBrowser;
      state = state.copyWith(
        isLoading: false,
        cbhBrowser: latest?.copyWith(
          isBusy: false,
          status: _friendlyError(error),
        ),
        error: _friendlyError(error),
      );
      return 0;
    }
  }

  Future<void> importSelectedCbhGames() async {
    final session = state.cbhBrowser;
    if (session == null || session.selectedIndexes.isEmpty) {
      return;
    }
    await importCbhBrowserGames(session.selectedIndexes);
  }

  Future<void> importMatchingCbhGames() async {
    final session = state.cbhBrowser;
    if (session == null) {
      return;
    }
    final page = session.page;
    state = state.copyWith(
      cbhBrowser:
          session.copyWith(isBusy: true, status: 'Eslesen oyunlar araniyor'),
    );
    try {
      final indexes = await cbhImportService.findCatalogIndexes(
        page.path,
        query: page.query,
        result: page.result,
        eco: page.eco,
        limit: cbhImportBatchLimit,
      );
      await importCbhBrowserGames(indexes);
    } catch (error) {
      final latest = state.cbhBrowser;
      state = state.copyWith(
        isLoading: false,
        cbhBrowser: latest?.copyWith(
          isBusy: false,
          status: _friendlyError(error),
        ),
        error: _friendlyError(error),
      );
    }
  }

  String _detectFileExtension({
    required String filePath,
    required String fileName,
    String? pickerExtension,
  }) {
    final directExtension = pickerExtension?.trim().toLowerCase();
    if (directExtension != null && directExtension.isNotEmpty) {
      return directExtension;
    }

    final candidates = <String>[fileName, filePath];
    for (final candidate in candidates) {
      final normalized = candidate.trim().toLowerCase();
      final dotIndex = normalized.lastIndexOf('.');
      if (dotIndex == -1 || dotIndex == normalized.length - 1) {
        continue;
      }
      return normalized.substring(dotIndex + 1);
    }
    return '';
  }

  Future<List<StoredGame>> _importPgnWithCbhFallback({
    required String filePath,
    required String rawPgn,
    required List<String> debugLines,
  }) async {
    try {
      debugLines.add('PGN parser deneniyor');
      return pgnImportService.importGames(rawPgn);
    } on PgnImportException catch (error) {
      debugLines.add('PGN parser hatasi: ${error.message}');
      final looksBinary = await _looksLikeBinaryFile(filePath);
      debugLines.add(
        'PGN hatasi sonrasi binary kontrolu: ${looksBinary ? 'evet' : 'hayir'}',
      );
      if (!looksBinary) {
        rethrow;
      }

      debugLines.add('CBH fallback deneniyor');
      final conversion = await cbhImportService.convertToPgn(filePath);
      debugLines.add(
        'Fallback CBH donusumu tamamlandi: ${conversion.games.length} oyun',
      );
      debugLines.add(
        'Fallback CBH istatistik: ${conversion.stats.summary}',
      );
      for (final warning in conversion.warnings.take(5)) {
        debugLines.add('Fallback CBH uyari: $warning');
      }
      return storedGamesFromCbhGames(conversion.games, debugLines: debugLines);
    }
  }

  Future<bool> _shouldUseStructuredImport({
    required String filePath,
    required String extension,
  }) async {
    if (extension == 'cbh' || extension == 'cbv') {
      return true;
    }
    if (extension == 'pgn') {
      return false;
    }
    return _looksLikeBinaryFile(filePath);
  }

  Future<bool> _looksLikeBinaryFile(String filePath) async {
    final file = io.File(filePath);
    if (!await file.exists()) {
      return false;
    }

    final bytes = await file.openRead(0, 512).fold<List<int>>(
      <int>[],
      (buffer, chunk) => buffer..addAll(chunk),
    );
    if (bytes.isEmpty) {
      return false;
    }

    for (final byte in bytes) {
      if (byte == 0) {
        return true;
      }
    }

    return false;
  }

  Future<String> _readPgnText(String filePath) async {
    final bytes = await io.File(filePath).readAsBytes();
    return decodeChessTextBytes(bytes);
  }
}

class _ManualMoveContext {
  const _ManualMoveContext({
    required this.rootPly,
    required this.fen,
    required this.path,
    required this.position,
  });

  final int rootPly;
  final String fen;
  final List<ParsedMove> path;
  final Position position;
}

class SmartCloudSyncResult {
  const SmartCloudSyncResult({
    required this.lichessImported,
    required this.chessComImported,
    required this.notes,
    required this.summary,
  });

  final int lichessImported;
  final int chessComImported;
  final List<String> notes;
  final String summary;
}
