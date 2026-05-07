import 'dart:io' as io;
import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:chesscoach/application/controllers/analysis_controller.dart';
import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/training_theme_service.dart';
import 'package:chesscoach/ui/board_piece_assets.dart';
import 'package:chesscoach/ui/notation_utils.dart';
import 'package:chesscoach/ui/pages/my_home_page.dart';

enum _MobileAnalysisTab { notation, notes, report, coach, archive }

enum _MobileArchiveFilter { all, sameOpening, samePlayers }

class MobileAnalysisPage extends ConsumerStatefulWidget {
  const MobileAnalysisPage({super.key});

  @override
  ConsumerState<MobileAnalysisPage> createState() => _MobileAnalysisPageState();
}

class _MobileAnalysisPageState extends ConsumerState<MobileAnalysisPage> {
  static const TrainingThemeService _trainingThemeService =
      TrainingThemeService();

  _MobileAnalysisTab _tab = _MobileAnalysisTab.notation;
  final TextEditingController _archiveSearchController =
      TextEditingController();
  _MobileArchiveFilter _archiveFilter = _MobileArchiveFilter.all;
  bool _boardFlipped = false;

  @override
  void dispose() {
    _archiveSearchController.dispose();
    super.dispose();
  }

  Future<_ManualGameMetadata?> _showManualGameMetadataDialog(
    BuildContext context,
    StoredGame? game,
  ) async {
    final headers = game?.headers ?? const <String, String>{};
    final whiteController = TextEditingController(
      text: headers['White'] ?? 'Beyaz',
    );
    final blackController = TextEditingController(
      text: headers['Black'] ?? 'Siyah',
    );
    final eventController = TextEditingController(
      text: headers['Event'] ?? 'ChessCoach Manuel Oyun',
    );
    final siteController = TextEditingController(
      text: headers['Site'] ?? 'Yerel',
    );
    final roundController = TextEditingController(
      text: headers['Round'] ?? '-',
    );
    final dateController = TextEditingController(
      text: headers['Date'] ?? _todayPgnDate(),
    );
    final openingTagController = TextEditingController(
      text: headers['OpeningTag'] ?? '',
    );
    final gameNoteController = TextEditingController(
      text: headers['ChessCoachNote'] ?? '',
    );
    var selectedResult = headers['Result'] ?? game?.result ?? '*';

    final result = await showDialog<_ManualGameMetadata>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Manuel oyunu kaydet'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _buildDialogField(
                      controller: whiteController,
                      label: 'Beyaz',
                    ),
                    _buildDialogField(
                      controller: blackController,
                      label: 'Siyah',
                    ),
                    _buildDialogField(
                      controller: eventController,
                      label: 'Turnuva',
                    ),
                    _buildDialogField(
                      controller: siteController,
                      label: 'Site',
                    ),
                    _buildDialogField(
                      controller: roundController,
                      label: 'Round',
                    ),
                    _buildDialogField(
                      controller: dateController,
                      label: 'Tarih',
                      hintText: 'YYYY.MM.DD',
                    ),
                    _buildDialogField(
                      controller: openingTagController,
                      label: 'Acilis etiketi',
                      hintText: 'Orn. Caro-Kann',
                    ),
                    _buildDialogField(
                      controller: gameNoteController,
                      label: 'Oyun notu',
                      hintText: 'Kisa not',
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: selectedResult,
                      decoration: const InputDecoration(
                        labelText: 'Sonuc',
                      ),
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem(value: '*', child: Text('*')),
                        DropdownMenuItem(value: '1-0', child: Text('1-0')),
                        DropdownMenuItem(value: '0-1', child: Text('0-1')),
                        DropdownMenuItem(
                          value: '1/2-1/2',
                          child: Text('1/2-1/2'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }
                        setState(() => selectedResult = value);
                      },
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Iptal'),
                ),
                FilledButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop(
                      _ManualGameMetadata(
                        whitePlayer: whiteController.text,
                        blackPlayer: blackController.text,
                        eventName: eventController.text,
                        site: siteController.text,
                        round: roundController.text,
                        date: dateController.text,
                        openingTag: openingTagController.text,
                        gameNote: gameNoteController.text,
                        result: selectedResult,
                      ),
                    );
                  },
                  child: const Text('Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );

    whiteController.dispose();
    blackController.dispose();
    eventController.dispose();
    siteController.dispose();
    roundController.dispose();
    dateController.dispose();
    openingTagController.dispose();
    gameNoteController.dispose();
    return result;
  }

  Widget _buildDialogField({
    required TextEditingController controller,
    required String label,
    String? hintText,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: hintText,
        ),
      ),
    );
  }

  String _todayPgnDate() {
    final now = DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}.$month.$day';
  }

  Future<void> _saveManualGame(
    BuildContext context,
    AnalysisController controller,
    StoredGame? game,
  ) async {
    final metadata = await _showManualGameMetadataDialog(context, game);
    if (metadata == null) {
      return;
    }
    await controller.saveCurrentManualGame(
      whitePlayer: metadata.whitePlayer,
      blackPlayer: metadata.blackPlayer,
      eventName: metadata.eventName,
      site: metadata.site,
      round: metadata.round,
      date: metadata.date,
      openingTag: metadata.openingTag,
      gameNote: metadata.gameNote,
      result: metadata.result,
    );
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Manuel oyun kutuphaneye kaydedildi.'),
      ),
    );
  }

  Future<void> _returnToHome() async {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
      return;
    }
    await navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => const MyHomePage(),
      ),
    );
  }

  String _resolveTrainingKnowledgePath(
    TrainingKnowledgeEntry entry, {
    String? rootPath,
  }) {
    final normalizedRelative =
        entry.relativePath.replaceAll('/', io.Platform.pathSeparator);
    final resolvedRoot = (rootPath == null || rootPath.trim().isEmpty)
        ? '${io.Directory.current.path}${io.Platform.pathSeparator}training_data'
        : rootPath;
    return '$resolvedRoot${io.Platform.pathSeparator}$normalizedRelative';
  }

  Future<void> _openTrainingKnowledge(
    TrainingKnowledgeEntry entry, {
    String? rootPath,
  }) async {
    final path = _resolveTrainingKnowledgePath(entry, rootPath: rootPath);
    final file = io.File(path);
    if (await file.exists()) {
      final opened = await launchUrl(Uri.file(path));
      if (opened) {
        return;
      }
    }
    if (!mounted) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: path));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Kaynak acilamadi. Yol panoya kopyalandi: $path'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(analysisProvider);
    final controller = ref.read(analysisProvider.notifier);
    final recentGames =
        ref.watch(recentGamesProvider).valueOrNull ?? const <StoredGame>[];
    final profileCoach = ref.watch(profileCoachSnapshotProvider).valueOrNull;
    final game = state.game;
    final selectedAnalysis = state.livePositionAnalysis ??
        (state.currentPly > 0 && state.currentPly <= state.analyses.length
            ? state.analyses[state.currentPly - 1]
            : state.analyses.isNotEmpty
                ? state.analyses.first
                : null);
    final annotations = [...state.annotations];
    final topMistakes = [...annotations]
      ..sort((a, b) => b.centipawnLoss.compareTo(a.centipawnLoss));
    final summary = state.summary;
    final openingLabel =
        game?.opening?.localizedDisplayName ?? 'Acilis tespit edilmedi';
    final ecoLabel = game?.opening?.eco ?? 'Yerel analiz';
    final selectedAnnotation =
        _annotationForPly(annotations, state.currentPly) ??
            (annotations.isEmpty ? null : annotations.first);
    final selectedMoveLabel = state.selectedMove == null
        ? 'Baslangic pozisyonu'
        : 'Hamle ${_formatHamleValue(state.currentPly)}  ${state.selectedMove!.san}';
    final selectedMoveCopyValue =
        state.selectedMove == null ? state.currentFen : state.selectedMove!.san;
    final isVariantEditing = state.manualLine.isNotEmpty;
    final canSaveManualGame = isVariantEditing ||
        (game != null && game.id == null && game.moves.isNotEmpty);
    final scheme = Theme.of(context).colorScheme;
    final liveEvalText = _analysisScoreLabel(selectedAnalysis);
    final liveEvalValue = _analysisScoreValue(selectedAnalysis);
    final liveEvalSource = _analysisSourceLabel(state.liveAnalysisSource);
    final learnedMemoryAsync = ref.watch(
      learnedPositionMemoryProvider(state.currentFen),
    );
    final trainingDataSnapshot =
        ref.watch(trainingDataIndexSnapshotProvider).valueOrNull;
    final trainingPhase =
        selectedAnnotation?.phase ?? _estimatedPhaseForPly(state.currentPly);
    final preferredThemes = _trainingThemeService.extractPreferredThemes(
      selectedAnnotation: selectedAnnotation,
      summary: summary,
      topNotes: summary?.trainingFocus ?? const <String>[],
    );
    final trainingKnowledgeAsync = ref.watch(
      trainingKnowledgeRecommendationsProvider(
        TrainingKnowledgeQuery(
          phase: trainingPhase,
          preferredThemes: preferredThemes,
        ),
      ),
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        titleSpacing: 12,
        leading: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: IconButton(
            tooltip: 'Geri',
            onPressed: () => Navigator.of(context).maybePop(),
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurface,
              side: BorderSide(color: scheme.outlineVariant),
              padding: const EdgeInsets.all(8),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
          ),
        ),
        title: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Icon(
                Icons.sports_esports_rounded,
                color: scheme.primary,
                size: 17,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'ChessCoach',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                    ),
                  ),
                  Text(
                    game == null
                        ? 'Mobil Workspace • Detayli Analiz'
                        : '$openingLabel • $ecoLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: scheme.onSurfaceVariant,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: <Widget>[
          if (canSaveManualGame) ...<Widget>[
            IconButton(
              tooltip: 'Oyunu kaydet',
              onPressed: () async {
                await _saveManualGame(context, controller, game);
              },
              style: IconButton.styleFrom(
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.primary,
                side: BorderSide(color: scheme.outlineVariant),
                padding: const EdgeInsets.all(8),
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.save_outlined, size: 18),
            ),
            const SizedBox(width: 4),
          ],
          IconButton(
            tooltip: 'Tahtayi dondur',
            onPressed: () => setState(() => _boardFlipped = !_boardFlipped),
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurface,
              side: BorderSide(color: scheme.outlineVariant),
              padding: const EdgeInsets.all(8),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: Icon(
              _boardFlipped
                  ? Icons.screen_rotation_alt_rounded
                  : Icons.sync_alt_rounded,
              size: 18,
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Ana sayfa',
            onPressed: () async {
              await _returnToHome();
            },
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurface,
              side: BorderSide(color: scheme.outlineVariant),
              padding: const EdgeInsets.all(8),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.home_rounded, size: 18),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'FEN kopyala',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: state.currentFen));
            },
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurface,
              side: BorderSide(color: scheme.outlineVariant),
              padding: const EdgeInsets.all(8),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.grid_view_rounded, size: 18),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Hamleyi kopyala',
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: selectedMoveCopyValue),
              );
            },
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurface,
              side: BorderSide(color: scheme.outlineVariant),
              padding: const EdgeInsets.all(8),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.text_snippet_outlined, size: 18),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'PGN kopyala',
            onPressed: game == null
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: game.pgn));
                  },
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurface,
              disabledBackgroundColor: scheme.surfaceContainerHighest,
              disabledForegroundColor: scheme.onSurfaceVariant,
              side: BorderSide(color: scheme.outlineVariant),
              padding: const EdgeInsets.all(8),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.content_copy_rounded, size: 18),
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.home_rounded,
                      label: 'Ana sayfa',
                      onPressed: () async {
                        await _returnToHome();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ActionButton(
                      icon: canSaveManualGame
                          ? (isVariantEditing
                              ? Icons.alt_route_rounded
                              : Icons.save_outlined)
                          : Icons.inventory_2_outlined,
                      label: canSaveManualGame
                          ? (isVariantEditing ? 'Varyanti kaydet' : 'Kaydet')
                          : 'Arsiv',
                      onPressed: canSaveManualGame
                          ? () async {
                              await _saveManualGame(context, controller, game);
                            }
                          : () async {
                              setState(() => _tab = _MobileAnalysisTab.archive);
                            },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ActionButton(
                      icon: state.isAnalyzing
                          ? Icons.stop_circle_outlined
                          : Icons.play_circle_outline_rounded,
                      label: state.isAnalyzing ? 'Durdur' : 'Analiz',
                      primary: true,
                      onPressed: state.isAnalyzing
                          ? controller.stopActiveAnalysis
                          : game == null
                              ? null
                              : controller.analyzeCurrentGame,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: state.error != null
            ? _ErrorBody(message: state.error!)
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _ShellHeaderCard(
                      game: game,
                      ecoLabel: ecoLabel,
                      selectedMoveLabel: selectedMoveLabel,
                      state: state,
                      onImportPgn: controller.pickAndImportPgn,
                      onAnalyze: state.isAnalyzing
                          ? controller.stopActiveAnalysis
                          : game == null
                              ? null
                              : controller.analyzeCurrentGame,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          _AnalysisTabChip(
                            label: 'Notasyon',
                            selected: _tab == _MobileAnalysisTab.notation,
                            onTap: () => setState(
                              () => _tab = _MobileAnalysisTab.notation,
                            ),
                          ),
                          _AnalysisTabChip(
                            label: 'Rapor',
                            selected: _tab == _MobileAnalysisTab.report,
                            onTap: () => setState(
                              () => _tab = _MobileAnalysisTab.report,
                            ),
                          ),
                          _AnalysisTabChip(
                            label: 'Koc',
                            selected: _tab == _MobileAnalysisTab.coach,
                            onTap: () => setState(
                              () => _tab = _MobileAnalysisTab.coach,
                            ),
                          ),
                          _AnalysisTabChip(
                            label: 'Arsiv',
                            selected: _tab == _MobileAnalysisTab.archive,
                            onTap: () => setState(
                              () => _tab = _MobileAnalysisTab.archive,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    _PanelCard(
                      title: game == null
                          ? 'Gecerli pozisyon'
                          : 'Beyaz: ${game.whitePlayer}  •  Siyah: ${game.blackPlayer}',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          if (isVariantEditing) ...<Widget>[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer.withValues(
                                  alpha: 0.4,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: scheme.outlineVariant),
                              ),
                              child: Text(
                                'Varyant modu acik. Secili konumdan farkli hamlelerle yeni bir cizgi oynuyorsunuz.',
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final boardSize = math.min(
                                math.max(180.0, constraints.maxWidth - 28),
                                420.0,
                              );
                              return Center(
                                child: SizedBox(
                                  width: boardSize + 24,
                                  height: boardSize,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      SizedBox(
                                        width: 18,
                                        child: _VerticalEvalBar(
                                          evaluation: liveEvalValue,
                                          isAnalyzing: state.isLiveAnalyzing,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      SizedBox(
                                        width: boardSize,
                                        height: boardSize,
                                        child: MobileAnalysisBoard(
                                          size: boardSize,
                                          fen: state.currentFen,
                                          flipped: _boardFlipped,
                                          onMove: controller.playManualMove,
                                          onToggleOrientation: () => setState(
                                            () => _boardFlipped =
                                                !_boardFlipped,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          _BoardNavigationRow(
                            currentPly: state.currentPly,
                            maxPly: game?.moves.length ?? 0,
                            selectedMove: state.selectedMove,
                            onStart: () => controller.jumpToPly(0),
                            onPrevious: controller.stepBackward,
                            onNext: controller.stepForward,
                            onEnd: () =>
                                controller.jumpToPly(game?.moves.length ?? 0),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            [
                              'Motor: ${state.analyses.isEmpty ? 'Beklemede' : 'Hazir'}',
                              'Canli analiz: ${state.isLiveAnalyzing ? 'Suruyor' : (liveEvalSource ?? 'Hazir degil')}',
                              'Hamle: $selectedMoveLabel',
                            ].join('  •  '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                              height: 1.22,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: <Widget>[
                              Text(
                                state.isLiveAnalyzing
                                    ? 'Pozisyon analiz ediliyor...'
                                    : 'Skor: $liveEvalText',
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                              const Spacer(),
                              if (liveEvalSource != null)
                                Text(
                                  liveEvalSource,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              'Not: ${state.annotations.length} motor kaydi',
                              'Detay: ${game == null ? 'Oyun bekleniyor' : 'Tahta ve notasyon hazir'}',
                            ].join('  •  '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 10,
                              height: 1.18,
                            ),
                          ),
                          learnedMemoryAsync.when(
                            data: (memory) {
                              if (memory == null) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: _InsightCard(
                                  title: 'Ogrenilmis pozisyon',
                                  body: [
                                    'Faz: ${_phaseLabel(memory.phase)}',
                                    'Onerilen hamle: ${memory.bestMove}',
                                    'Guven skoru: ${_memoryScoreLabel(memory.scoreCp)}',
                                    'Tekrar sayisi: ${memory.hitCount}',
                                    if (memory.note != null &&
                                        memory.note!.trim().isNotEmpty)
                                      'Plan: ${memory.note!}',
                                  ].join('\n'),
                                ),
                              );
                            },
                            loading: () => const SizedBox.shrink(),
                            error: (_, __) => const SizedBox.shrink(),
                          ),
                          trainingKnowledgeAsync.when(
                            data: (entries) {
                              if (entries.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: scheme.outlineVariant),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'Ilgili egitim kaynaklari',
                                        style: TextStyle(
                                          color: scheme.onSurface,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ...entries.map(
                                        (entry) => Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 8),
                                          child: _TrainingKnowledgeTile(
                                            entry: entry,
                                            reason: _trainingKnowledgeReason(
                                              entry,
                                              trainingPhase: trainingPhase,
                                              preferredThemes: preferredThemes,
                                            ),
                                            onTap: () => _openTrainingKnowledge(
                                              entry,
                                              rootPath: trainingDataSnapshot
                                                  ?.rootPath,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                            loading: () => const SizedBox.shrink(),
                            error: (_, __) => const SizedBox.shrink(),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              _StatusChip(
                                label: 'ECO',
                                value: game?.opening?.eco ?? 'Yerel',
                              ),
                              _StatusChip(
                                label: 'Sonuc',
                                value: game?.result ?? '-',
                              ),
                              _StatusChip(
                                label: 'Not',
                                value: '${state.annotations.length}',
                              ),
                              _StatusChip(
                                label: 'Varyant',
                                value: '${selectedAnalysis?.lines.length ?? 0}',
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: scheme.outlineVariant),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Calisma notu',
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  summary?.summary ??
                                      'Bir oyun secildiginde analiz ozeti ve antrenor notlari bu panelde calisma diliyle gorunur.',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 11,
                                    height: 1.28,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (state.isAnalyzing) ...<Widget>[
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: state.analysisProgress,
                                minHeight: 8,
                                backgroundColor: scheme.surfaceContainerHighest,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  scheme.primary,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              _ActionButton(
                                icon: state.isAnalyzing
                                    ? Icons.stop_circle_outlined
                                    : Icons.psychology_alt_outlined,
                                label: state.isAnalyzing
                                    ? 'Analizi durdur'
                                    : 'Tekrar analiz',
                                primary: true,
                                onPressed: state.isAnalyzing
                                    ? controller.stopActiveAnalysis
                                    : game == null
                                        ? null
                                        : controller.analyzeCurrentGame,
                              ),
                              _ActionButton(
                                icon: Icons.folder_open_rounded,
                                label: 'PGN Ac',
                                onPressed: controller.pickAndImportPgn,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _PanelCard(
                      title: null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          switch (_tab) {
                            _MobileAnalysisTab.notation => _NotationTab(
                                game: game,
                                currentPly: state.currentPly,
                                annotations: annotations,
                                selectedAnnotation: selectedAnnotation,
                                selectedAnalysis: selectedAnalysis,
                                moveTree: state.moveTree,
                                manualLine: state.manualLine,
                                onJumpToPly: controller.jumpToPly,
                                onJumpToVariation:
                                    controller.jumpToVariation,
                              ),
                            _MobileAnalysisTab.notes => _NotesTab(
                                annotations: annotations,
                                topMistakes: topMistakes,
                                selectedAnalysis: selectedAnalysis,
                                onJumpToPly: controller.jumpToPly,
                              ),
                            _MobileAnalysisTab.report => _ReportTab(
                                summary: summary,
                                openingLabel: openingLabel,
                                ecoLabel: ecoLabel,
                                topMistakes: topMistakes,
                              ),
                            _MobileAnalysisTab.coach => _CoachTab(
                                summary: summary,
                                profileCoach: profileCoach,
                              ),
                            _MobileAnalysisTab.archive => _ArchiveTab(
                                currentGame: game,
                                recentGames: recentGames,
                                query: _archiveSearchController.text.trim(),
                                archiveFilter: _archiveFilter,
                                searchController: _archiveSearchController,
                                onQueryChanged: (_) => setState(() {}),
                                onArchiveFilterChanged: (filter) => setState(
                                  () => _archiveFilter = filter,
                                ),
                                onOpenGame: (storedGame) async {
                                  await controller.loadGame(storedGame);
                                },
                              ),
                          },
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _ManualGameMetadata {
  const _ManualGameMetadata({
    required this.whitePlayer,
    required this.blackPlayer,
    required this.eventName,
    required this.site,
    required this.round,
    required this.date,
    required this.openingTag,
    required this.gameNote,
    required this.result,
  });

  final String whitePlayer;
  final String blackPlayer;
  final String eventName;
  final String site;
  final String round;
  final String date;
  final String openingTag;
  final String gameNote;
  final String result;
}

class _ShellHeaderCard extends StatelessWidget {
  const _ShellHeaderCard({
    required this.game,
    required this.ecoLabel,
    required this.selectedMoveLabel,
    required this.state,
    required this.onImportPgn,
    required this.onAnalyze,
  });

  final StoredGame? game;
  final String ecoLabel;
  final String selectedMoveLabel;
  final AnalysisState state;
  final Future<void> Function() onImportPgn;
  final Future<void> Function()? onAnalyze;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    const _StatusChip(label: 'Motor', value: 'Hazir'),
                    _StatusChip(
                      label: 'Analiz',
                      value: state.isAnalyzing ? 'Calisiyor' : 'Beklemede',
                      accent: state.isAnalyzing,
                    ),
                    _StatusChip(label: 'Acilis', value: ecoLabel),
                    if (game?.result != null && game!.result!.isNotEmpty)
                      _StatusChip(label: 'Sonuc', value: game!.result!),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _ActionButton(
                icon: Icons.folder_open_rounded,
                label: 'PGN',
                onPressed: onImportPgn,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      game?.localizedTitle ?? 'Oyun secilmedi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selectedMoveLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _ActionButton(
                icon: state.isAnalyzing
                    ? Icons.stop_circle_outlined
                    : Icons.play_circle_outline_rounded,
                label: state.isAnalyzing ? 'Durdur' : 'Analiz',
                primary: true,
                onPressed: onAnalyze,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NotationTab extends StatelessWidget {
  const _NotationTab({
    required this.game,
    required this.currentPly,
    required this.annotations,
    required this.selectedAnnotation,
    required this.selectedAnalysis,
    required this.moveTree,
    required this.manualLine,
    required this.onJumpToPly,
    required this.onJumpToVariation,
  });

  final StoredGame? game;
  final int currentPly;
  final List<MoveAnnotation> annotations;
  final MoveAnnotation? selectedAnnotation;
  final PositionAnalysis? selectedAnalysis;
  final Map<int, List<VariationNode>> moveTree;
  final List<ParsedMove> manualLine;
  final void Function(int ply) onJumpToPly;
  final void Function(int rootPly, List<ParsedMove> path, int manualPly)
      onJumpToVariation;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (game == null || game!.moves.isEmpty) {
      return const _EmptyWorkspace(
        title: 'Notasyon bekleniyor',
        body:
            'Bir oyun yuklediginizde hamleler ve secili hamle vurgusu burada gorunur.',
      );
    }

    final rows = <List<ParsedMove>>[];
    for (var index = 0; index < game!.moves.length; index += 2) {
      rows.add(game!.moves.skip(index).take(2).toList());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            _StatusChip(
              label: 'Secili',
              value: _formatHamleValue(currentPly),
            ),
            _StatusChip(label: 'Toplam', value: '${game!.moves.length}'),
            _StatusChip(label: 'Not', value: '${annotations.length}'),
            _StatusChip(
              label: 'Varyant',
              value: '${selectedAnalysis?.lines.length ?? 0}',
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            _StatusChip(label: 'ECO', value: game!.opening?.eco ?? 'Yerel'),
            _StatusChip(label: 'Sonuc', value: game!.result ?? '-'),
            _StatusChip(label: 'Tarih', value: _formatDate(game!.createdAt)),
          ],
        ),
        const SizedBox(height: 8),
        _InsightCard(
          title: 'Hamle omurgasi',
          body:
              'Secili hamle: ${_formatHamleValue(currentPly)} • Toplam hamle: ${game!.moves.length}\nMotor notu: ${selectedAnnotation == null ? 'Bekleniyor' : _severityLabel(selectedAnnotation!.severity)}\nVaryant akisi: ${selectedAnalysis?.lines.length ?? 0}',
        ),
        const SizedBox(height: 8),
        _SelectedMoveMiniBar(
          annotation: selectedAnnotation,
          fallbackLabel: currentPly <= 0
              ? 'Baslangic pozisyonu secili.'
              : 'Bu hamle icin motor notu henuz olusmadi.',
        ),
        const SizedBox(height: 8),
        _VariationStrip(
          analysis: selectedAnalysis,
          fallbackFen: game!.moves.isEmpty
              ? ''
              : (currentPly > 0 && currentPly <= game!.moves.length
                  ? game!.moves[currentPly - 1].fenAfter
                  : game!.moves.first.fenBefore),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 28,
                child: Text(
                  '#',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'Beyaz',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Siyah',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            children: rows.asMap().entries.map((entry) {
              final moveNumber = entry.key + 1;
              final pair = entry.value;
              final white = pair.first;
              final black = pair.length > 1 ? pair[1] : null;
              final whiteVariations = moveTree[white.ply] ?? const [];
              final blackVariations =
                  black == null ? const <VariationNode>[] : moveTree[black.ply] ?? const [];
              return Padding(
                padding: EdgeInsets.only(
                  bottom: entry.key == rows.length - 1 ? 0 : 6,
                ),
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        SizedBox(
                          width: 28,
                          child: Text(
                            '$moveNumber.',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _MoveCell(
                            move: white,
                            selected: currentPly == white.ply,
                            onTap: () => onJumpToPly(white.ply),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: black == null
                              ? const SizedBox.shrink()
                              : _MoveCell(
                                  move: black,
                                  selected: currentPly == black.ply,
                                  onTap: () => onJumpToPly(black.ply),
                                ),
                        ),
                      ],
                    ),
                    if (whiteVariations.isNotEmpty)
                      _MobileVariationTree(
                        title: 'Beyaz varyantlari',
                        variations: whiteVariations,
                        currentPath:
                            currentPly == white.ply ? manualLine : const [],
                        onNodeTap: (path, manualPly) =>
                            onJumpToVariation(white.ply, path, manualPly),
                      ),
                    if (black != null && blackVariations.isNotEmpty)
                      _MobileVariationTree(
                        title: 'Siyah varyantlari',
                        variations: blackVariations,
                        currentPath:
                            currentPly == black.ply ? manualLine : const [],
                        onNodeTap: (path, manualPly) =>
                            onJumpToVariation(black.ply, path, manualPly),
                      ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _NotesTab extends StatelessWidget {
  const _NotesTab({
    required this.annotations,
    required this.topMistakes,
    required this.selectedAnalysis,
    required this.onJumpToPly,
  });

  final List<MoveAnnotation> annotations;
  final List<MoveAnnotation> topMistakes;
  final PositionAnalysis? selectedAnalysis;
  final void Function(int ply) onJumpToPly;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lines = selectedAnalysis?.lines ?? const <EngineLine>[];
    if (annotations.isEmpty && lines.isEmpty) {
      return const _EmptyWorkspace(
        title: 'Analiz notlari bekleniyor',
        body:
            'Motor calistiktan sonra varyantlar, hata etiketleri ve kritik hamleler bu panelde toplanir.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            _StatusChip(label: 'Varyant', value: '${lines.length}'),
            _StatusChip(label: 'Kritik', value: '${topMistakes.length}'),
            _StatusChip(
              label: 'Derinlik',
              value: selectedAnalysis == null
                  ? '--'
                  : 'd${selectedAnalysis!.depth}',
            ),
          ],
        ),
        if (topMistakes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          _InsightCard(
            title: 'En buyuk kayip',
            body:
                '${topMistakes.first.san} • ${_severityLabel(topMistakes.first.severity)} • ${topMistakes.first.centipawnLoss} cp\n\n${topMistakes.first.note}',
          ),
        ],
        if (lines.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            'Motor varyantlari',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...lines.take(2).map(
                (line) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _InsightCard(
                    title:
                        '#${line.multiPv}  ${line.score.label}  •  d${line.depth}',
                    body: _variationPreview(
                      selectedAnalysis?.fen ?? '',
                      line.principalVariation,
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 8),
        ],
        if (topMistakes.isNotEmpty) ...<Widget>[
          Text(
            'Kritik hamleler',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...topMistakes.take(5).map(
                (annotation) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    onTap: () => onJumpToPly(annotation.ply),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _formatHamleValue(annotation.ply),
                              style: TextStyle(
                                color: scheme.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '${annotation.san} • ${_severityLabel(annotation.severity)}',
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    height: 1.15,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  annotation.note,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 11,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${annotation.centipawnLoss} cp',
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ],
    );
  }
}

class _MobileVariationTree extends StatelessWidget {
  const _MobileVariationTree({
    required this.title,
    required this.variations,
    required this.currentPath,
    required this.onNodeTap,
  });

  final String title;
  final List<VariationNode> variations;
  final List<ParsedMove> currentPath;
  final void Function(List<ParsedMove> path, int manualPly) onNodeTap;

  bool _matchesPrefix(List<ParsedMove> path) {
    if (path.length > currentPath.length) {
      return false;
    }
    for (var index = 0; index < path.length; index++) {
      if (path[index].uci != currentPath[index].uci) {
        return false;
      }
    }
    return true;
  }

  List<Widget> _buildInline(
    BuildContext context,
    List<VariationNode> nodes,
    List<ParsedMove> prefix,
  ) {
    if (nodes.isEmpty) {
      return const <Widget>[];
    }

    final scheme = Theme.of(context).colorScheme;
    final widgets = <Widget>[];

    for (var index = 0; index < nodes.length; index++) {
      final node = nodes[index];
      final path = [...prefix, node.move];
      final isSelected =
          _matchesPrefix(path) && currentPath.length == path.length;
      final isInPath = _matchesPrefix(path);
      final moveLabel =
          '${node.move.whiteMove ? "${node.move.ply ~/ 2 + 1}." : ""} ${node.move.san}'
              .trim();

      if (index > 0) {
        widgets.add(
          Text(
            '(',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }

      widgets.add(
        GestureDetector(
          onTap: () => onNodeTap(path, path.length),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isSelected
                  ? scheme.primaryContainer
                  : (isInPath
                      ? scheme.surfaceContainerHighest
                      : scheme.surfaceContainerLow),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSelected ? scheme.primary : scheme.outlineVariant,
              ),
            ),
            child: Text(
              moveLabel,
              style: TextStyle(
                color: isSelected ? scheme.onPrimaryContainer : scheme.onSurface,
                fontSize: 11,
                fontWeight: isInPath ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );

      if (node.variations.isNotEmpty) {
        widgets.addAll(_buildInline(context, node.variations, path));
      }

      if (index > 0) {
        widgets.add(
          Text(
            ')',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }
    }

    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    if (variations.isEmpty) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.alt_route_rounded,
                size: 14,
                color: scheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 2,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: _buildInline(context, variations, const <ParsedMove>[]),
          ),
        ],
      ),
    );
  }
}

class _ReportTab extends StatelessWidget {
  const _ReportTab({
    required this.summary,
    required this.openingLabel,
    required this.ecoLabel,
    required this.topMistakes,
  });

  final GameAnalysisSummary? summary;
  final String openingLabel;
  final String ecoLabel;
  final List<MoveAnnotation> topMistakes;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (summary == null) {
      return _EmptyWorkspace(
        title: 'Rapor bekleniyor',
        body:
            '$openingLabel icin henuz antrenor ozeti hazir degil. Analiz tamamlandiginda confidence, odak maddeleri ve icgoruler burada toplanacak.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _StatusChip(label: 'Acilis', value: ecoLabel),
            _StatusChip(label: 'Icgoru', value: '${summary!.insights.length}'),
            _StatusChip(
                label: 'Odak', value: '${summary!.trainingFocus.length}'),
            _StatusChip(
                label: 'Kural', value: '${summary!.nextGameRules.length}'),
          ],
        ),
        const SizedBox(height: 14),
        _InsightCard(
          title: 'Rapor omurgasi',
          body:
              'Acilis: $ecoLabel\nIcgoru: ${summary!.insights.length}\nOdak: ${summary!.trainingFocus.length}\nKural: ${summary!.nextGameRules.length}',
        ),
        const SizedBox(height: 10),
        _InsightCard(
          title: 'Gelisim penceresi',
          body: summary!.summary,
        ),
        const SizedBox(height: 10),
        _InsightCard(
          title: 'Guven notu',
          body: summary!.confidenceNote,
        ),
        if (summary!.trainingFocus.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          _InsightCard(
            title: 'Aktif rota',
            body: summary!.trainingFocus.take(2).join(' • '),
          ),
        ],
        if (topMistakes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          _InsightCard(
            title: 'En buyuk kayip',
            body:
                '${topMistakes.first.san} • ${topMistakes.first.centipawnLoss} cp\n\nBu hata sonraki oyun kurallarinin merkezine alinmali.',
          ),
        ],
        if (summary!.trainingFocus.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            'Calisma odagi',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...summary!.trainingFocus.take(3).map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _InsightCard(title: 'Odak', body: item),
                ),
              ),
        ],
        if (summary!.nextGameRules.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            'Sonraki oyun kurallari',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...summary!.nextGameRules.take(4).map(
                (rule) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _InsightCard(
                    title: 'Kural',
                    body: rule,
                  ),
                ),
              ),
        ],
        if (summary!.insights.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            'Antrenor notlari',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...summary!.insights.take(3).map(
                (insight) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _InsightCard(
                    title: insight.title,
                    body: insight.body,
                  ),
                ),
              ),
        ],
      ],
    );
  }
}

class _CoachTab extends StatelessWidget {
  const _CoachTab({
    required this.summary,
    required this.profileCoach,
  });

  final GameAnalysisSummary? summary;
  final ProfileCoachSnapshot? profileCoach;

  @override
  Widget build(BuildContext context) {
    if (summary == null && profileCoach == null) {
      return const _EmptyWorkspace(
        title: 'Koc paneli bekleniyor',
        body:
            'Analiz ve profil birikimi geldikce bu alanda oyun ici tavsiyeler ve oyuncu kalibi gorunecek.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (summary != null) ...<Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _StatusChip(
                  label: 'Icgoru', value: '${summary!.insights.length}'),
              _StatusChip(
                  label: 'Kural', value: '${summary!.nextGameRules.length}'),
              _StatusChip(
                  label: 'Odak', value: '${summary!.trainingFocus.length}'),
            ],
          ),
          const SizedBox(height: 14),
          _InsightCard(
            title: 'Calisma cercevesi',
            body:
                'Kural ${summary!.nextGameRules.length} • Odak ${summary!.trainingFocus.length} • Icgoru ${summary!.insights.length}',
          ),
          const SizedBox(height: 8),
          _InsightCard(
            title: 'Koc ozeti',
            body:
                '${summary!.confidenceNote}\n\nAktif odak: ${summary!.trainingFocus.take(2).join(' • ')}',
          ),
          if (summary!.nextGameRules.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            ...summary!.nextGameRules.take(3).map(
                  (rule) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _InsightCard(
                      title: 'Sonraki oyun kurali',
                      body: rule,
                    ),
                  ),
                ),
          ],
        ],
        if (profileCoach != null) ...<Widget>[
          if (summary != null) const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _StatusChip(
                label: 'Analiz',
                value: '${profileCoach!.analyzedGames}',
              ),
              _StatusChip(
                label: 'Hamle',
                value: '${profileCoach!.totalAnnotatedMoves}',
              ),
              _StatusChip(
                label: 'Guc',
                value: '${profileCoach!.strengths.length}',
              ),
              _StatusChip(
                label: 'Fokus',
                value: '${profileCoach!.specialFocus.length}',
              ),
            ],
          ),
          const SizedBox(height: 10),
          _InsightCard(
            title: 'Profil antrenoru',
            body: profileCoach!.headline,
          ),
          const SizedBox(height: 8),
          _InsightCard(
            title: 'Oyuncu profili',
            body:
                '${profileCoach!.playerProfile}\n\n${profileCoach!.overallAssessment}',
          ),
          if (profileCoach!.strengths.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            _InsightCard(
              title: 'Guclu taraflar',
              body: profileCoach!.strengths.take(3).join(' • '),
            ),
          ],
          if (profileCoach!.recurringMistakes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            _InsightCard(
              title: 'Tekrarlayan hata',
              body: profileCoach!.recurringMistakes.first,
            ),
          ],
          if (profileCoach!.openingAdvice.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            _InsightCard(
              title: 'Acilis ayari',
              body: profileCoach!.openingAdvice.take(2).join(' • '),
            ),
          ],
          if (profileCoach!.gameAdvice.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            _InsightCard(
              title: 'Oyun ici yon',
              body: profileCoach!.gameAdvice.take(2).join(' • '),
            ),
          ],
          if (profileCoach!.trainingBlueprint.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            _InsightCard(
              title: 'Antrenman plani',
              body: profileCoach!.trainingBlueprint.take(2).join(' • '),
            ),
          ],
          const SizedBox(height: 8),
          _InsightCard(
            title: 'Guven cizgisi',
            body: profileCoach!.confidenceNote,
          ),
        ],
      ],
    );
  }
}

class _ArchiveTab extends StatelessWidget {
  const _ArchiveTab({
    required this.currentGame,
    required this.recentGames,
    required this.query,
    required this.archiveFilter,
    required this.searchController,
    required this.onQueryChanged,
    required this.onArchiveFilterChanged,
    required this.onOpenGame,
  });

  final StoredGame? currentGame;
  final List<StoredGame> recentGames;
  final String query;
  final _MobileArchiveFilter archiveFilter;
  final TextEditingController searchController;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<_MobileArchiveFilter> onArchiveFilterChanged;
  final Future<void> Function(StoredGame game) onOpenGame;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final analyzedGames =
        recentGames.where((game) => game.summary != null).toList();
    final sourceGames = analyzedGames.isNotEmpty ? analyzedGames : recentGames;
    final normalizedQuery = query.trim().toLowerCase();
    final visibleGames = sourceGames.where((storedGame) {
      final matchesFilter = switch (archiveFilter) {
        _MobileArchiveFilter.all => true,
        _MobileArchiveFilter.sameOpening => currentGame?.opening?.eco != null &&
            storedGame.opening?.eco == currentGame!.opening!.eco,
        _MobileArchiveFilter.samePlayers =>
          currentGame != null && _samePlayers(currentGame!, storedGame),
      };
      if (!matchesFilter) {
        return false;
      }
      if (normalizedQuery.isEmpty) {
        return true;
      }
      final haystack = <String>[
        storedGame.localizedTitle,
        storedGame.whitePlayer,
        storedGame.blackPlayer,
        storedGame.opening?.localizedDisplayName ?? '',
        storedGame.opening?.eco ?? '',
        _formatDate(storedGame.createdAt),
      ].join(' ').toLowerCase();
      return haystack.contains(normalizedQuery);
    }).toList();

    if (visibleGames.isEmpty) {
      return _EmptyWorkspace(
        title: 'Arsiv bos',
        body: normalizedQuery.isNotEmpty ||
                archiveFilter != _MobileArchiveFilter.all
            ? 'Bu filtre icin eslesen oyun bulunmadi. Aramayi genisletin veya filtreyi sifirlayin.'
            : 'Kayitli oyunlar geldikce buradan secip masaustu uygulamadaki gibi hizli gecis yapabileceksiniz.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _StatusChip(label: 'Kaynak', value: '${sourceGames.length}'),
            _StatusChip(
              label: 'Filtre',
              value: archiveFilter == _MobileArchiveFilter.all
                  ? 'Tumu'
                  : archiveFilter == _MobileArchiveFilter.sameOpening
                      ? 'Ayni acilis'
                      : 'Ayni oyuncular',
            ),
            _StatusChip(
              label: 'Secili',
              value: currentGame?.opening?.eco ?? '-',
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Son oyunlar',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${visibleGames.length}/${sourceGames.length} oyun gorunuyor. Bir satira dokunarak analizi bu oyuna tasiyin.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: searchController,
          onChanged: onQueryChanged,
          style: TextStyle(color: scheme.onSurface),
          decoration: InputDecoration(
            hintText: 'Oyuncu, acilis veya tarihe gore ara',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: scheme.surfaceContainerHighest,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: scheme.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: scheme.primary),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              _ArchiveFilterButton(
                label: 'Tumu',
                selected: archiveFilter == _MobileArchiveFilter.all,
                onTap: () => onArchiveFilterChanged(_MobileArchiveFilter.all),
              ),
              _ArchiveFilterButton(
                label: 'Ayni acilis',
                selected: archiveFilter == _MobileArchiveFilter.sameOpening,
                onTap: () => onArchiveFilterChanged(
                  _MobileArchiveFilter.sameOpening,
                ),
              ),
              _ArchiveFilterButton(
                label: 'Ayni oyuncular',
                selected: archiveFilter == _MobileArchiveFilter.samePlayers,
                onTap: () => onArchiveFilterChanged(
                  _MobileArchiveFilter.samePlayers,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...visibleGames.take(8).map(
              (storedGame) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _sameGame(currentGame, storedGame)
                          ? scheme.primary
                          : scheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.check_rounded,
                        color: scheme.primary,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              storedGame.localizedTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              storedGame.opening?.localizedDisplayName ??
                                  'Acilis tespit edilmedi',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: scheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [
                                storedGame.opening?.eco ?? '-',
                                storedGame.result ?? '-',
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _formatDate(storedGame.createdAt),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        children: <Widget>[
                          if (_sameGame(currentGame, storedGame))
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: scheme.primary,
                                ),
                              ),
                              child: Text(
                                'Acik',
                                style: TextStyle(
                                  color: scheme.onPrimaryContainer,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          OutlinedButton(
                            onPressed: () async {
                              await onOpenGame(storedGame);
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: scheme.onSurface,
                              side: BorderSide(color: scheme.outlineVariant),
                              backgroundColor: scheme.surfaceContainerHigh,
                              minimumSize: const Size(1, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Ac',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _PanelCard extends StatelessWidget {
  const _PanelCard({
    required this.title,
    required this.child,
  });

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (title != null) ...<Widget>[
            Text(
              title!,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
          ],
          child,
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final Future<void> Function()? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background =
        primary ? scheme.primary : scheme.surfaceContainerHighest;
    final foreground = primary ? scheme.onPrimary : scheme.onSurface;
    final border = primary ? scheme.primary : scheme.outlineVariant;
    return FilledButton.tonal(
      onPressed: onPressed == null
          ? null
          : () async {
              await onPressed!.call();
            },
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        side: BorderSide(color: border),
        minimumSize: const Size(1, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.0,
              fontWeight: primary ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalysisTabChip extends StatelessWidget {
  const _AnalysisTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : scheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? scheme.primary : scheme.onSurface,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.value,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color:
            accent ? scheme.primaryContainer : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: accent ? scheme.primary : scheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            style: TextStyle(
              color: accent ? scheme.primary : scheme.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _MoveCell extends StatelessWidget {
  const _MoveCell({
    required this.move,
    required this.selected,
    required this.onTap,
  });

  final ParsedMove move;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color:
              selected ? scheme.primaryContainer : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Row(
          children: <Widget>[
            Text(
              move.whiteMove ? '${_formatHamleValue(move.ply)}.' : '...',
              style: TextStyle(
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
                fontSize: 10,
                height: 1.0,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                move.san,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? scheme.primary : scheme.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  height: 1.0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 11,
              height: 1.28,
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedMoveMiniBar extends StatelessWidget {
  const _SelectedMoveMiniBar({
    required this.annotation,
    required this.fallbackLabel,
  });

  final MoveAnnotation? annotation;
  final String fallbackLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final borderColor = annotation == null
        ? scheme.outlineVariant
        : _severityColor(annotation!.severity).withValues(alpha: 0.55);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: annotation == null
          ? Text(
              fallbackLabel,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 11,
                height: 1.28,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    _StatusChip(
                      label: 'Hamle',
                      value: annotation!.san,
                      accent: true,
                    ),
                    _StatusChip(
                      label: 'Durum',
                      value: _severityLabel(annotation!.severity),
                    ),
                    _StatusChip(
                      label: 'Faz',
                      value: _phaseLabel(annotation!.phase),
                    ),
                    _StatusChip(
                      label: 'Kayip',
                      value: '${annotation!.centipawnLoss} cp',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  annotation!.note,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                    height: 1.28,
                  ),
                ),
              ],
            ),
    );
  }
}

class _TrainingKnowledgeTile extends StatelessWidget {
  const _TrainingKnowledgeTile({
    required this.entry,
    required this.reason,
    required this.onTap,
  });

  final TrainingKnowledgeEntry entry;
  final String reason;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.menu_book_rounded,
                color: scheme.primary,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.bucketLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (entry.themes.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'Tema: ${entry.themes.take(3).join(' • ')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    reason,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.tertiary,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.relativePath,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 10,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.open_in_new_rounded,
              color: scheme.onSurfaceVariant,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}

class _VariationStrip extends StatelessWidget {
  const _VariationStrip({
    required this.analysis,
    required this.fallbackFen,
  });

  final PositionAnalysis? analysis;
  final String fallbackFen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lines = analysis?.lines ?? const <EngineLine>[];
    if (lines.isEmpty) {
      return const _InsightCard(
        title: 'Motor varyantlari',
        body: 'Secili konum icin henuz principal variation olusmadi.',
      );
    }

    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: lines.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final line = lines[index];
          final featured = index == 0;
          final preview = _variationPreview(
            analysis?.fen ?? fallbackFen,
            line.principalVariation,
          );
          return Container(
            width: 236,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: featured
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: featured ? scheme.primary : scheme.outlineVariant,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '#${line.multiPv}  ${line.score.label}',
                  style: TextStyle(
                    color: featured ? scheme.primary : scheme.onSurface,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'd${line.depth} • ${line.principalVariation.length} hamle',
                  style: TextStyle(
                    color: featured ? scheme.primary : scheme.onSurfaceVariant,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  preview,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: featured
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
                    fontSize: 11,
                    height: 1.22,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _VerticalEvalBar extends StatelessWidget {
  const _VerticalEvalBar({
    required this.evaluation,
    required this.isAnalyzing,
  });

  final double evaluation;
  final bool isAnalyzing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final clamped = evaluation.clamp(-5.0, 5.0);
    final whiteHeightFraction = ((clamped + 5.0) / 10.0).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF111827),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: <Widget>[
            Positioned.fill(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: AnimatedFractionallySizedBox(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  heightFactor: whiteHeightFraction,
                  widthFactor: 1,
                  child: Container(color: const Color(0xFFF8FAFC)),
                ),
              ),
            ),
            Align(
              alignment: Alignment.center,
              child: Container(
                height: 2,
                color: const Color(0xFF6B7280),
              ),
            ),
            if (isAnalyzing)
              Positioned.fill(
                child: Container(
                  color: scheme.primary.withValues(alpha: 0.12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ArchiveFilterButton extends StatelessWidget {
  const _ArchiveFilterButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: selected ? scheme.onPrimary : scheme.onSurface,
          backgroundColor:
              selected ? scheme.primary : scheme.surfaceContainerHigh,
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
          minimumSize: const Size(1, 34),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}

class _EmptyWorkspace extends StatelessWidget {
  const _EmptyWorkspace({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 11,
              height: 1.28,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: scheme.errorContainer.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: scheme.error),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.error_outline_rounded,
                size: 40,
                color: scheme.error,
              ),
              const SizedBox(height: 12),
              Text(
                'Analiz hatasi',
                style: TextStyle(
                  color: scheme.onErrorContainer,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoardNavigationRow extends StatelessWidget {
  const _BoardNavigationRow({
    required this.currentPly,
    required this.maxPly,
    required this.selectedMove,
    required this.onStart,
    required this.onPrevious,
    required this.onNext,
    required this.onEnd,
  });

  final int currentPly;
  final int maxPly;
  final ParsedMove? selectedMove;
  final VoidCallback onStart;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            _NavButton(
              onPressed: currentPly > 0 ? onStart : null,
              icon: Icons.first_page_rounded,
            ),
            _NavButton(
              onPressed: currentPly > 0 ? onPrevious : null,
              icon: Icons.chevron_left_rounded,
            ),
            _NavButton(
              onPressed: currentPly < maxPly ? onNext : null,
              icon: Icons.chevron_right_rounded,
            ),
            _NavButton(
              onPressed: currentPly < maxPly ? onEnd : null,
              icon: Icons.last_page_rounded,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          selectedMove == null
              ? 'Baslangic pozisyonu'
              : 'Hamle ${_formatHamleValue(currentPly)} • ${selectedMove!.san}',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
            fontSize: 11,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.onPressed,
    required this.icon,
  });

  final VoidCallback? onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: scheme.surfaceContainerHighest,
        disabledBackgroundColor: scheme.surfaceContainerHigh,
        foregroundColor: scheme.onSurface,
        disabledForegroundColor: scheme.onSurfaceVariant,
        side: BorderSide(color: scheme.outlineVariant),
        padding: const EdgeInsets.all(8),
        visualDensity: VisualDensity.compact,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      icon: Icon(icon, size: 18),
    );
  }
}

class MobileAnalysisBoard extends StatelessWidget {
  const MobileAnalysisBoard({
    super.key,
    required this.size,
    required this.fen,
    this.flipped = false,
    this.onMove,
    this.onToggleOrientation,
  });

  final double size;
  final String fen;
  final bool flipped;
  final void Function(Move)? onMove;
  final VoidCallback? onToggleOrientation;

  @override
  Widget build(BuildContext context) {
    final boardPadding = math.max(12.0, size * 0.045);
    final boardSize = size - (boardPadding * 2);
    final squareSize = boardSize / 8;
    final pieceSize = squareSize * 0.94;
    final pieces = _parseBoardPieces(fen);
    void submitMove(_BoardPiece piece, int file, int rank) {
      if (onMove == null) {
        return;
      }
      final fromSquare =
          '${String.fromCharCode(97 + piece.file)}${8 - piece.rank}';
      final toSquare = '${String.fromCharCode(97 + file)}${8 - rank}';
      onMove!(NormalMove.fromUci('$fromSquare$toSquare'));
    }

    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF8E6442),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 18,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: <Widget>[
            for (var rank = 0; rank < 8; rank++)
              for (var file = 0; file < 8; file++)
                Builder(
                  builder: (context) {
                    final displayFile = flipped ? 7 - file : file;
                    final displayRank = flipped ? 7 - rank : rank;
                    return Positioned(
                      left: boardPadding + (displayFile * squareSize),
                      top: boardPadding + (displayRank * squareSize),
                      width: squareSize,
                      height: squareSize,
                      child: DragTarget<_BoardPiece>(
                        onWillAcceptWithDetails: (details) => onMove != null,
                        onAcceptWithDetails: (details) {
                          submitMove(details.data, file, rank);
                        },
                        builder: (context, candidateData, rejectedData) {
                          return ColoredBox(
                            color: (rank + file).isEven
                                ? const Color(0xFFE6D1AE)
                                : const Color(0xFFB98B63),
                          );
                        },
                      ),
                    );
                  },
                ),
            for (final piece in pieces)
              Positioned(
                left: boardPadding +
                    ((flipped ? 7 - piece.file : piece.file) * squareSize),
                top: boardPadding +
                    ((flipped ? 7 - piece.rank : piece.rank) * squareSize),
                width: squareSize,
                height: squareSize,
                child: DragTarget<_BoardPiece>(
                  onWillAcceptWithDetails: (details) => onMove != null,
                  onAcceptWithDetails: (details) {
                    submitMove(details.data, piece.file, piece.rank);
                  },
                  builder: (context, candidateData, rejectedData) =>
                      Draggable<_BoardPiece>(
                    data: piece,
                    feedback: Transform.translate(
                      offset: Offset(
                        0,
                        piece.kind.isPawn ? squareSize * 0.06 : 0,
                      ),
                      child: Image(
                        image: piece.asset,
                        width: pieceSize,
                        height: pieceSize,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                    childWhenDragging: const SizedBox.shrink(),
                    child: Center(
                      child: Transform.translate(
                        offset: Offset(
                          0,
                          piece.kind.isPawn ? squareSize * 0.06 : 0,
                        ),
                        child: Image(
                          image: piece.asset,
                          width: pieceSize,
                          height: pieceSize,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            for (var file = 0; file < 8; file++)
              Positioned(
                left: boardPadding + (file * squareSize) + 6,
                bottom: 4,
                child: Text(
                  String.fromCharCode(97 + (flipped ? 7 - file : file)),
                  style: const TextStyle(
                    color: Color(0xFFF7EEE0),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            for (var rank = 0; rank < 8; rank++)
              Positioned(
                right: 6,
                top: boardPadding + (rank * squareSize) + 4,
                child: Text(
                  '${flipped ? rank + 1 : 8 - rank}',
                  style: const TextStyle(
                    color: Color(0xFFF7EEE0),
                    fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            if (onToggleOrientation != null)
              Positioned(
                top: 8,
                right: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xCC1F1F1F),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: IconButton(
                    tooltip: flipped ? 'Normal gorunum' : 'Tahtayi dondur',
                    onPressed: onToggleOrientation,
                    style: IconButton.styleFrom(
                      foregroundColor: const Color(0xFFF7EEE0),
                      padding: const EdgeInsets.all(8),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: Icon(
                      flipped
                          ? Icons.screen_rotation_alt_rounded
                          : Icons.sync_alt_rounded,
                      size: 18,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

List<_BoardPiece> _parseBoardPieces(String fen) {
  final placement = fen.split('/');
  final pieces = <_BoardPiece>[];

  for (var rank = 0; rank < placement.length && rank < 8; rank++) {
    var file = 0;
    for (final symbol in placement[rank].split('')) {
      final skip = int.tryParse(symbol);
      if (skip != null) {
        file += skip;
        continue;
      }

      final kind = switch (symbol) {
        'p' => PieceKind.blackPawn,
        'n' => PieceKind.blackKnight,
        'b' => PieceKind.blackBishop,
        'r' => PieceKind.blackRook,
        'q' => PieceKind.blackQueen,
        'k' => PieceKind.blackKing,
        'P' => PieceKind.whitePawn,
        'N' => PieceKind.whiteKnight,
        'B' => PieceKind.whiteBishop,
        'R' => PieceKind.whiteRook,
        'Q' => PieceKind.whiteQueen,
        'K' => PieceKind.whiteKing,
        _ => null,
      };

      if (kind != null && file < 8) {
        pieces.add(
          _BoardPiece(
            file: file,
            rank: rank,
            kind: kind,
            asset: centeredCburnettPieceAssets[kind]!,
          ),
        );
      }
      file += 1;
    }
  }

  return pieces;
}

class _BoardPiece {
  const _BoardPiece({
    required this.file,
    required this.rank,
    required this.kind,
    required this.asset,
  });

  final int file;
  final int rank;
  final PieceKind kind;
  final AssetImage asset;
}

extension on PieceKind {
  bool get isPawn => this == PieceKind.blackPawn || this == PieceKind.whitePawn;
}

String _severityLabel(AnnotationSeverity severity) {
  return switch (severity) {
    AnnotationSeverity.blunder => 'Agir hata',
    AnnotationSeverity.mistake => 'Hata',
    AnnotationSeverity.inaccuracy => 'Tutarsizlik',
    AnnotationSeverity.good => 'Iyi hamle',
  };
}

Color _severityColor(AnnotationSeverity severity) {
  return switch (severity) {
    AnnotationSeverity.good => const Color(0xFF58B96E),
    AnnotationSeverity.inaccuracy => const Color(0xFFE0A94C),
    AnnotationSeverity.mistake => const Color(0xFFE47A4C),
    AnnotationSeverity.blunder => const Color(0xFFE06464),
  };
}

String _phaseLabel(GamePhase phase) {
  return switch (phase) {
    GamePhase.opening => 'Acilis',
    GamePhase.middlegame => 'Orta oyun',
    GamePhase.endgame => 'Oyun sonu',
  };
}

MoveAnnotation? _annotationForPly(List<MoveAnnotation> annotations, int ply) {
  for (final annotation in annotations) {
    if (annotation.ply == ply) {
      return annotation;
    }
  }
  return null;
}

String _formatHamleValue(int ply) {
  return formatMoveNumberValue(ply);
}

String _analysisScoreLabel(PositionAnalysis? analysis) {
  final primary = analysis?.primaryLine;
  if (primary == null) {
    return '--';
  }
  return primary.score.label;
}

double _analysisScoreValue(PositionAnalysis? analysis) {
  final score = analysis?.primaryLine?.score;
  if (score == null) {
    return 0;
  }
  if (score.mate != null) {
    return score.mate!.isNegative ? -5 : 5;
  }
  return ((score.centipawns ?? 0) / 100).clamp(-5.0, 5.0);
}

String? _analysisSourceLabel(String? source) {
  return switch (source) {
    'opening-memory' => 'Acilis hafizasi',
    'middlegame-memory' => 'Orta oyun hafizasi',
    'endgame-memory' => 'Oyun sonu hafizasi',
    'tablebase' => 'Tablebase',
    'cloud' => 'Cloud',
    'local-engine' => 'Yerel motor',
    _ => null,
  };
}

String _memoryScoreLabel(int scoreCp) {
  final value = (scoreCp / 100).clamp(-99.0, 99.0);
  return value >= 0 ? '+${value.toStringAsFixed(1)}' : value.toStringAsFixed(1);
}

GamePhase _estimatedPhaseForPly(int ply) {
  if (ply <= 16) {
    return GamePhase.opening;
  }
  if (ply >= 60) {
    return GamePhase.endgame;
  }
  return GamePhase.middlegame;
}

String _trainingKnowledgeReason(
  TrainingKnowledgeEntry entry, {
  required GamePhase trainingPhase,
  required List<String> preferredThemes,
}) {
  final matchingThemes = entry.themes
      .where((theme) => preferredThemes.contains(theme))
      .take(2)
      .toList(growable: false);
  if (matchingThemes.isNotEmpty) {
    return 'Bu kaynak ${matchingThemes.join(' ve ')} temasiyla eslesiyor.';
  }
  if (entry.phase == trainingPhase) {
    return 'Bu kaynak ${_phaseLabel(trainingPhase).toLowerCase()} fazina uygun.';
  }
  return 'Bu kaynak mevcut calisma baglamina yakin bir egitim materyali.';
}

String _variationPreview(String fen, List<String> principalVariation) {
  if (principalVariation.isEmpty) {
    return 'Varyant yok';
  }

  try {
    Position position = Chess.fromSetup(Setup.parseFen(fen));
    final moves = <ParsedMove>[];
    var ply = position.turn == Side.white
        ? ((position.fullmoves - 1) * 2) + 1
        : (position.fullmoves * 2);
    for (final uci in principalVariation.take(4)) {
      final move = NormalMove.fromUci(uci);
      if (!position.isLegal(move)) {
        continue;
      }
      final (nextPosition, san) = position.makeSan(move);
      moves.add(
        ParsedMove(
          ply: ply,
          san: san,
          uci: uci,
          fenBefore: position.fen,
          fenAfter: nextPosition.fen,
          whiteMove: position.turn == Side.white,
        ),
      );
      position = nextPosition;
      ply += 1;
    }
    if (moves.isEmpty) {
      return principalVariation.take(4).join(' ');
    }
    return formatNotationLine(moves, maxPairs: 2);
  } catch (_) {
    return principalVariation.take(4).join(' ');
  }
}

String _formatDate(DateTime? value) {
  if (value == null) {
    return 'Tarih yok';
  }
  return '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}.${value.year}';
}

bool _sameGame(StoredGame? currentGame, StoredGame candidate) {
  if (currentGame == null) {
    return false;
  }
  return currentGame.id == candidate.id &&
      currentGame.title == candidate.title &&
      currentGame.createdAt == candidate.createdAt;
}

bool _samePlayers(StoredGame first, StoredGame second) {
  return first.whitePlayer == second.whitePlayer &&
      first.blackPlayer == second.blackPlayer;
}
