import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/controllers/analysis_controller.dart';
import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/ui/board_piece_assets.dart';
import 'package:chesscoach/ui/notation_utils.dart';

enum _SeverityFilter { all, blunder, mistake, inaccuracy }

enum _AnalysisArchiveFilter {
  all('Tum analizler'),
  sameOpening('Ayni acilis'),
  sameOpponent('Ayni rakip');

  const _AnalysisArchiveFilter(this.label);

  final String label;
}

class AnalysisPage extends ConsumerStatefulWidget {
  const AnalysisPage({super.key});

  @override
  ConsumerState<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends ConsumerState<AnalysisPage> {
  final TextEditingController _archiveSearchController =
      TextEditingController();
  _SeverityFilter _filter = _SeverityFilter.all;
  _AnalysisArchiveFilter _archiveFilter = _AnalysisArchiveFilter.all;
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
        return ContentDialog(
          title: const Text('Manuel oyunu kaydet'),
          content: StatefulBuilder(
            builder: (context, setState) {
              return SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _buildDialogTextBox(
                      header: 'Beyaz',
                      controller: whiteController,
                    ),
                    _buildDialogTextBox(
                      header: 'Siyah',
                      controller: blackController,
                    ),
                    _buildDialogTextBox(
                      header: 'Turnuva',
                      controller: eventController,
                    ),
                    _buildDialogTextBox(
                      header: 'Site',
                      controller: siteController,
                    ),
                    _buildDialogTextBox(
                      header: 'Round',
                      controller: roundController,
                    ),
                    _buildDialogTextBox(
                      header: 'Tarih',
                      controller: dateController,
                      placeholder: 'YYYY.MM.DD',
                    ),
                    _buildDialogTextBox(
                      header: 'Acilis etiketi',
                      controller: openingTagController,
                      placeholder: 'Orn. Sicilya Najdorf',
                    ),
                    _buildDialogTextBox(
                      header: 'Oyun notu',
                      controller: gameNoteController,
                      placeholder: 'Kisa not',
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        const SizedBox(
                          width: 96,
                          child: Text('Sonuc'),
                        ),
                        Expanded(
                          child: ComboBox<String>(
                            isExpanded: true,
                            value: selectedResult,
                            items: const <ComboBoxItem<String>>[
                              ComboBoxItem(value: '*', child: Text('*')),
                              ComboBoxItem(value: '1-0', child: Text('1-0')),
                              ComboBoxItem(value: '0-1', child: Text('0-1')),
                              ComboBoxItem(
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
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          actions: <Widget>[
            Button(
              child: const Text('Iptal'),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            FilledButton(
              child: const Text('Kaydet'),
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
            ),
          ],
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

  Widget _buildDialogTextBox({
    required String header,
    required TextEditingController controller,
    String? placeholder,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 96,
            child: Text(header),
          ),
          Expanded(
            child: TextBox(
              controller: controller,
              placeholder: placeholder,
            ),
          ),
        ],
      ),
    );
  }

  String _todayPgnDate() {
    final now = DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}.$month.$day';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(analysisProvider);
    final profileCoach = ref.watch(profileCoachSnapshotProvider);
    final recentGames = ref.watch(recentGamesProvider);
    final controller = ref.read(analysisProvider.notifier);
    final game = state.game;
    final analyzedGames = recentGames.valueOrNull
            ?.where((item) => item.summary != null)
            .toList() ??
        const <StoredGame>[];
    final filteredAnalyzedGames = _filterAnalyzedGames(
      analyzedGames,
      currentGame: game,
    );
    final selectedAnalysis =
        state.currentPly > 0 && state.currentPly <= state.analyses.length
            ? state.analyses[state.currentPly - 1]
            : state.analyses.isNotEmpty
                ? state.analyses.first
                : null;
    final boardFen = state.currentFen.split(' ').first;
    final topMistakes = [...state.annotations]
      ..sort((a, b) => b.centipawnLoss.compareTo(a.centipawnLoss));
    final severityCounts = <AnnotationSeverity, int>{
      for (final severity in AnnotationSeverity.values)
        severity:
            state.annotations.where((item) => item.severity == severity).length,
    };
    final phaseCounts = <GamePhase, int>{
      for (final phase in GamePhase.values)
        phase: state.annotations.where((item) => item.phase == phase).length,
    };
    final moveRows = _buildMoveRows(
      moves: game?.moves ?? const <ParsedMove>[],
      annotations: state.annotations,
      filter: _filter,
      moveTree: state.moveTree,
    );
    final selectedAnnotation = state.currentPly > 0
        ? _annotationForPly(state.annotations, state.currentPly)
        : null;
    final isVariantEditing = state.manualLine.isNotEmpty;
    final canSaveManualGame = game != null &&
        (isVariantEditing || (game.id == null && game.moves.isNotEmpty));

    return ScaffoldPage(
      header: PageHeader(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(game?.localizedTitle ?? 'Pozisyon Analizi'),
            Text(
              game?.opening?.localizedDisplayName ?? 'Detay analiz masasi',
              style: FluentTheme.of(context).typography.caption,
            ),
          ],
        ),
        commandBar: CommandBar(
          mainAxisAlignment: MainAxisAlignment.end,
          primaryItems: [
            CommandBarButton(
              icon: const Icon(FluentIcons.back),
              label: const Text('Geri'),
              onPressed: () => Navigator.of(context).pop(),
            ),
            CommandBarButton(
              icon: const Icon(FluentIcons.copy),
              label: const Text('PGN kopyala'),
              onPressed: game == null
                  ? null
                  : () async {
                      await Clipboard.setData(ClipboardData(text: game.pgn));
                    },
            ),
            CommandBarButton(
              icon: const Icon(FluentIcons.grid_view_medium),
              label: const Text('FEN kopyala'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: state.currentFen));
              },
            ),
            CommandBarButton(
              icon: Icon(
                isVariantEditing ? FluentIcons.branch_merge : FluentIcons.save,
              ),
              label: Text(isVariantEditing ? 'Varyanti kaydet' : 'Oyunu kaydet'),
              onPressed: !canSaveManualGame
                  ? null
                  : () async {
                      final metadata = await _showManualGameMetadataDialog(
                        context,
                        game,
                      );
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
                    },
            ),
            CommandBarButton(
              icon: Icon(
                _boardFlipped
                    ? FluentIcons.locale_language
                    : FluentIcons.switch_widget,
              ),
              label: const Text('Tahtayi dondur'),
              onPressed: () => setState(() => _boardFlipped = !_boardFlipped),
            ),
            CommandBarButton(
              icon: Icon(
                state.isAnalyzing ? FluentIcons.stop : FluentIcons.processing,
              ),
              label: Text(
                state.isAnalyzing ? 'Analizi durdur' : 'Oyunu analiz et',
              ),
              onPressed: state.isAnalyzing
                  ? controller.stopActiveAnalysis
                  : game == null
                      ? null
                      : controller.analyzeCurrentGame,
            ),
          ],
        ),
      ),
      content: Focus(
        autofocus: true,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent) {
            if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
              controller.stepForward();
              return KeyEventResult.handled;
            } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
              controller.stepBackward();
              return KeyEventResult.handled;
            } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
              controller.jumpToPly(0);
              return KeyEventResult.handled;
            } else if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
              controller.jumpToPly(game?.moves.length ?? 0);
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
        child: Column(
          children: [
            if (state.hasBatchSession) ...[
              InfoBar(
                title: Text(
                  'Toplu oturum: secilen ${state.batchRequestedGamesCount}, kuyruk ${state.batchGames.length}, atlanan ${state.skippedBatchGamesCount}, hazir ${state.completedBatchGamesCount}, bekleyen ${state.pendingBatchGamesCount}, hata ${state.failedBatchGamesCount}',
                ),
                severity: InfoBarSeverity.warning,
              ),
              const SizedBox(height: 12),
              _BatchSessionCard(
                state: state,
                onSelectGame: controller.selectBatchGame,
              ),
            ],
            if (isVariantEditing) ...[
              InfoBar(
                title: const Text(
                  'Varyant modu acik. Secili konumdan yeni hamlelerle alternatif cizgi oynuyorsunuz.',
                ),
                severity: InfoBarSeverity.info,
              ),
              const SizedBox(height: 12),
            ],
            Expanded(
              child: state.error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Analiz hatasi',
                                    style: FluentTheme.of(context)
                                        .typography
                                        .title
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(state.error!),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    onPressed: game == null
                                        ? null
                                        : controller.analyzeCurrentGame,
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(FluentIcons.refresh, size: 14),
                                        SizedBox(width: 6),
                                        Text('Tekrar dene'),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final isCompact = constraints.maxWidth <= 940;
                        final horizontalPadding =
                            constraints.maxWidth < 520 ? 12.0 : 20.0;
                        final compactContentWidth = math.max(280.0,
                            constraints.maxWidth - (horizontalPadding * 2));
                        final boardSize = isCompact
                            ? math.min(compactContentWidth,
                                constraints.maxWidth < 560 ? 360.0 : 440.0)
                            : (constraints.maxWidth > 1200 ? 520.0 : 420.0);

                        if (!isCompact) {
                          return _AnalysisDesktopLayout(
                            constraints: constraints,
                            game: game,
                            state: state,
                            controller: controller,
                            boardFlipped: _boardFlipped,
                            onToggleBoardOrientation: () => setState(
                              () => _boardFlipped = !_boardFlipped,
                            ),
                            boardFen: boardFen,
                            selectedAnalysis: selectedAnalysis,
                            topMistakes: topMistakes,
                            severityCounts: severityCounts,
                            phaseCounts: phaseCounts,
                            moveRows: moveRows,
                            selectedAnnotation: selectedAnnotation,
                            filter: _filter,
                            onFilterChanged: (value) =>
                                setState(() => _filter = value),
                            profileCoach: profileCoach.valueOrNull,
                            analyzedGames: filteredAnalyzedGames,
                            totalAnalyzedGames: analyzedGames.length,
                            archiveSearchController: _archiveSearchController,
                            archiveFilter: _archiveFilter,
                            onArchiveFilterChanged: (value) =>
                                setState(() => _archiveFilter = value),
                            onArchiveSearchChanged: () => setState(() {}),
                          );
                        }

                        return SingleChildScrollView(
                          padding: EdgeInsets.all(horizontalPadding),
                          child: Wrap(
                            spacing: 20,
                            runSpacing: 20,
                            children: <Widget>[
                              if (analyzedGames.isNotEmpty)
                                SizedBox(
                                  width: compactContentWidth,
                                  child: _AnalysisArchivePanel(
                                    games: filteredAnalyzedGames,
                                    currentGame: game,
                                    onOpenGame: (selectedGame) =>
                                        controller.loadGame(selectedGame),
                                    totalGamesCount: analyzedGames.length,
                                    searchController: _archiveSearchController,
                                    archiveFilter: _archiveFilter,
                                    onArchiveFilterChanged: (value) =>
                                        setState(() => _archiveFilter = value),
                                    onSearchChanged: () => setState(() {}),
                                  ),
                                ),
                              SizedBox(
                                width: boardSize,
                                child: Column(
                                  children: <Widget>[
                                    _SectionCard(
                                      title: 'Acilis',
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: <Widget>[
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: <Widget>[
                                                    Text(
                                                      game?.opening
                                                              ?.localizedDisplayName ??
                                                          'Acilis tespit edilmedi',
                                                      style: FluentTheme.of(
                                                              context)
                                                          .typography
                                                          .subtitle
                                                          ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700),
                                                    ),
                                                    Text(game?.opening?.eco ??
                                                        'Yerel eslesme'),
                                                  ],
                                                ),
                                              ),
                                              _EvalBadge(
                                                label: selectedAnalysis
                                                        ?.primaryLine
                                                        ?.score
                                                        .label ??
                                                    '--',
                                              ),
                                            ],
                                          ),
                                          if (state.summary !=
                                              null) ...<Widget>[
                                            const SizedBox(height: 12),
                                            Text(state.summary!.summary),
                                          ] else ...<Widget>[
                                            const SizedBox(height: 12),
                                            const Text(
                                              'Bu oyun icin henuz tam analiz kaydi yok. "Oyunu analiz et" ile motor ve antrenor ciktilarini uretebilirsiniz.',
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    _SectionCard(
                                      title: 'Tahta',
                                      child: Column(
                                        children: <Widget>[
                                          Center(
                                            child: _AnalysisBoard(
                                              size: boardSize - 32,
                                              fen: state.currentFen,
                                              flipped: _boardFlipped,
                                              onMove: controller.playManualMove,
                                              onToggleOrientation: () =>
                                                  setState(() =>
                                                      _boardFlipped =
                                                          !_boardFlipped),
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          _BoardNavigator(
                                            currentPly: state.currentPly,
                                            maxPly: game?.moves.length ?? 0,
                                            selectedMove: state.selectedMove,
                                            onStart: () =>
                                                controller.jumpToPly(0),
                                            onPrevious: controller.stepBackward,
                                            onNext: controller.stepForward,
                                            onEnd: () => controller.jumpToPly(
                                                game?.moves.length ?? 0),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    _SectionCard(
                                      title: 'Motor varyantlari',
                                      child: Column(
                                        children: (selectedAnalysis?.lines ??
                                                const <EngineLine>[])
                                            .map(
                                          (line) {
                                            final variationRows =
                                                _buildVariationRows(
                                              fen: selectedAnalysis?.fen ??
                                                  state.currentFen,
                                              principalVariation:
                                                  line.principalVariation,
                                            );
                                            return ListTile(
                                              contentPadding: EdgeInsets.zero,
                                              title: Text(
                                                '#${line.multiPv} ${line.score.label}',
                                                style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.w700),
                                              ),
                                              subtitle: variationRows.isEmpty
                                                  ? Text(line.principalVariation
                                                      .join(' '))
                                                  : Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                              top: 6),
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: variationRows
                                                            .map(
                                                              (row) => Padding(
                                                                padding:
                                                                    const EdgeInsets
                                                                        .only(
                                                                        bottom:
                                                                            4),
                                                                child: RichText(
                                                                  text:
                                                                      TextSpan(
                                                                    style: FluentTheme.of(
                                                                            context)
                                                                        .typography
                                                                        .body,
                                                                    children: <InlineSpan>[
                                                                      TextSpan(
                                                                        text:
                                                                            '${row.moveNumber}. ',
                                                                        style:
                                                                            const TextStyle(
                                                                          fontWeight:
                                                                              FontWeight.w700,
                                                                        ),
                                                                      ),
                                                                      TextSpan(
                                                                        text: row.whiteSan ??
                                                                            '...',
                                                                      ),
                                                                      if (row.blackSan !=
                                                                          null)
                                                                        TextSpan(
                                                                          text:
                                                                              ' ${row.blackSan!}',
                                                                        ),
                                                                    ],
                                                                  ),
                                                                ),
                                                              ),
                                                            )
                                                            .toList(),
                                                      ),
                                                    ),
                                            );
                                          },
                                        ).toList(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: compactContentWidth,
                                child: Column(
                                  children: <Widget>[
                                    _SectionCard(
                                      title: 'Hamle listesi',
                                      child: Column(
                                        children: <Widget>[
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            children: <Widget>[
                                              _FilterChip(
                                                label: 'Tumu',
                                                selected: _filter ==
                                                    _SeverityFilter.all,
                                                onTap: () => setState(() =>
                                                    _filter =
                                                        _SeverityFilter.all),
                                              ),
                                              _FilterChip(
                                                label: 'Agir hata',
                                                selected: _filter ==
                                                    _SeverityFilter.blunder,
                                                onTap: () => setState(() =>
                                                    _filter = _SeverityFilter
                                                        .blunder),
                                              ),
                                              _FilterChip(
                                                label: 'Hata',
                                                selected: _filter ==
                                                    _SeverityFilter.mistake,
                                                onTap: () => setState(() =>
                                                    _filter = _SeverityFilter
                                                        .mistake),
                                              ),
                                              _FilterChip(
                                                label: 'Isabetsizlik',
                                                selected: _filter ==
                                                    _SeverityFilter.inaccuracy,
                                                onTap: () => setState(() =>
                                                    _filter = _SeverityFilter
                                                        .inaccuracy),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          SizedBox(
                                            height: 220,
                                            child: game == null ||
                                                    game.moves.isEmpty
                                                ? const Center(
                                                    child: Text(
                                                        'Hamle listesi bulunmuyor.'))
                                                : ListView.builder(
                                                    itemCount: moveRows.length,
                                                    itemBuilder:
                                                        (context, index) {
                                                      final row =
                                                          moveRows[index];
                                                      return Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          ListTile(
                                                            leading: Text(
                                                                '${row.moveNumber}.'),
                                                            title: Row(
                                                              children: <Widget>[
                                                                Expanded(
                                                                  child:
                                                                      _MoveCell(
                                                                    move: row
                                                                        .white,
                                                                    annotation:
                                                                        row.whiteAnnotation,
                                                                    selected: row
                                                                            .white
                                                                            ?.ply ==
                                                                        state
                                                                            .currentPly,
                                                                    onTap: row.white ==
                                                                            null
                                                                        ? null
                                                                        : () => controller.jumpToPly(row
                                                                            .white!
                                                                            .ply),
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                    width: 8),
                                                                Expanded(
                                                                  child:
                                                                      _MoveCell(
                                                                    move: row
                                                                        .black,
                                                                    annotation:
                                                                        row.blackAnnotation,
                                                                    selected: row
                                                                            .black
                                                                            ?.ply ==
                                                                        state
                                                                            .currentPly,
                                                                    onTap: row.black ==
                                                                            null
                                                                        ? null
                                                                        : () => controller.jumpToPly(row
                                                                            .black!
                                                                            .ply),
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          if (row.whiteVariations !=
                                                                  null &&
                                                              row.whiteVariations!
                                                                  .isNotEmpty)
                                                            GestureDetector(
                                                              onSecondaryTap:
                                                                  () {
                                                                if (row.white !=
                                                                    null) {
                                                                  controller
                                                                      .deleteVariation(row
                                                                          .white!
                                                                          .ply);
                                                                }
                                                              },
                                                              child:
                                                                  VariationTreeWidget(
                                                                variations: row
                                                                    .whiteVariations!,
                                                                currentPath: state
                                                                            .currentPly ==
                                                                        row.white
                                                                            ?.ply
                                                                    ? state
                                                                        .manualLine
                                                                    : const [],
                                                                basePath: const [],
                                                                onNodeTap: (path,
                                                                        manualPly) =>
                                                                    controller.jumpToVariation(
                                                                        row.white!
                                                                            .ply,
                                                                        path,
                                                                        manualPly),
                                                              ),
                                                            ),
                                                          if (row.blackVariations !=
                                                                  null &&
                                                              row.blackVariations!
                                                                  .isNotEmpty)
                                                            GestureDetector(
                                                              onSecondaryTap:
                                                                  () {
                                                                if (row.black !=
                                                                    null) {
                                                                  controller
                                                                      .deleteVariation(row
                                                                          .black!
                                                                          .ply);
                                                                }
                                                              },
                                                              child:
                                                                  VariationTreeWidget(
                                                                variations: row
                                                                    .blackVariations!,
                                                                currentPath: state
                                                                            .currentPly ==
                                                                        row.black
                                                                            ?.ply
                                                                    ? state
                                                                        .manualLine
                                                                    : const [],
                                                                basePath: const [],
                                                                onNodeTap: (path,
                                                                        manualPly) =>
                                                                    controller.jumpToVariation(
                                                                        row.black!
                                                                            .ply,
                                                                        path,
                                                                        manualPly),
                                                              ),
                                                            ),
                                                        ],
                                                      );
                                                    },
                                                  ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    _SectionCard(
                                      title: 'Secili hamle',
                                      child: selectedAnnotation == null
                                          ? const Text(
                                              'Bir hamle sectiginizde burada o hamlenin kayip, faz ve antrenor notu gorunur.',
                                            )
                                          : Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: <Widget>[
                                                Wrap(
                                                  spacing: 8,
                                                  runSpacing: 8,
                                                  children: <Widget>[
                                                    _SummaryPill(
                                                      label: 'Hamle',
                                                      value: selectedAnnotation
                                                          .san,
                                                      color: _severityColor(
                                                          selectedAnnotation
                                                              .severity),
                                                    ),
                                                    _SummaryPill(
                                                      label: 'Faz',
                                                      value: _phaseLabel(
                                                        selectedAnnotation
                                                            .phase,
                                                      ),
                                                      color: const Color(
                                                          0xFF2E7D32),
                                                    ),
                                                    _SummaryPill(
                                                      label: 'Kayip',
                                                      value:
                                                          '${selectedAnnotation.centipawnLoss}',
                                                      color: _severityColor(
                                                          selectedAnnotation
                                                              .severity),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 12),
                                                Text(
                                                  _severityLabel(
                                                    selectedAnnotation.severity,
                                                  ),
                                                  style: FluentTheme.of(context)
                                                      .typography
                                                      .subtitle
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: _severityColor(
                                                            selectedAnnotation
                                                                .severity),
                                                      ),
                                                ),
                                                const SizedBox(height: 6),
                                                Text(selectedAnnotation.note),
                                                const SizedBox(height: 8),
                                                Text(
                                                  'Degerlendirme: ${selectedAnnotation.evalBefore / 100} -> ${selectedAnnotation.evalAfter / 100}',
                                                  style: FluentTheme.of(context)
                                                      .typography
                                                      .caption,
                                                ),
                                              ],
                                            ),
                                    ),
                                    const SizedBox(height: 16),
                                    _SectionCard(
                                      title: 'Degerlendirme grafigi',
                                      child: SizedBox(
                                        height: 220,
                                        child: LineChart(
                                          LineChartData(
                                            titlesData:
                                                const FlTitlesData(show: false),
                                            gridData:
                                                const FlGridData(show: true),
                                            borderData:
                                                FlBorderData(show: false),
                                            lineBarsData: <LineChartBarData>[
                                              LineChartBarData(
                                                color: const Color(0xFF2E7D32),
                                                isCurved: true,
                                                dotData: FlDotData(
                                                  show: true,
                                                  checkToShowDot:
                                                      (spot, barData) {
                                                    return state.currentPly >
                                                            0 &&
                                                        spot.x.toInt() ==
                                                            state.currentPly -
                                                                1;
                                                  },
                                                ),
                                                spots: <FlSpot>[
                                                  for (var i = 0;
                                                      i <
                                                          state.annotations
                                                              .length;
                                                      i++)
                                                    FlSpot(
                                                      i.toDouble(),
                                                      state.annotations[i]
                                                              .evalAfter /
                                                          100,
                                                    ),
                                                ],
                                              ),
                                            ],
                                            lineTouchData: LineTouchData(
                                              handleBuiltInTouches: true,
                                              touchCallback: (event, response) {
                                                final spots =
                                                    response?.lineBarSpots;
                                                final spot = spots != null &&
                                                        spots.isNotEmpty
                                                    ? spots.first
                                                    : null;
                                                if (spot != null) {
                                                  controller.jumpToPly(
                                                      spot.x.toInt() + 1);
                                                }
                                              },
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    _SectionCard(
                                      title: 'Motor paneli',
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            selectedAnalysis == null
                                                ? 'Motor ciktisi bekleniyor.'
                                                : 'Derinlik ${selectedAnalysis.depth} • En iyi ${_formatEngineBestMove(selectedAnalysis)}',
                                          ),
                                          const SizedBox(height: 8),
                                          if (state.isAnalyzing) ...<Widget>[
                                            if (state
                                                .isBatchAnalyzing) ...<Widget>[
                                              ProgressBar(
                                                value: state
                                                    .overallAnalysisProgress,
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                'Toplam ilerleme %${state.overallAnalysisProgressPercent ?? 0}',
                                                style: FluentTheme.of(context)
                                                    .typography
                                                    .bodyStrong,
                                              ),
                                              const SizedBox(height: 8),
                                            ],
                                            ProgressBar(
                                                value: state.analysisProgress),
                                            const SizedBox(height: 8),
                                            Text(
                                              '%${state.analysisProgressPercent ?? 0} tamamlandi',
                                              style: FluentTheme.of(context)
                                                  .typography
                                                  .bodyStrong,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              state.analysisStepLabel ??
                                                  'Analiz suruyor',
                                              style: FluentTheme.of(context)
                                                  .typography
                                                  .body,
                                            ),
                                            if (state.analysisTotalSteps > 0)
                                              Text(
                                                '${state.analysisCurrentStep}/${state.analysisTotalSteps} adim',
                                                style: FluentTheme.of(context)
                                                    .typography
                                                    .caption,
                                              ),
                                          ],
                                          const SizedBox(height: 12),
                                          ...state.annotations.take(4).map(
                                                (annotation) => Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          bottom: 8),
                                                  child: Text(
                                                    '${_formatMoveStepReference(annotation.ply)} ${annotation.san}: ${annotation.note}',
                                                  ),
                                                ),
                                              ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    _SectionCard(
                                      title: 'Analiz Ozeti',
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Hata Siddeti',
                                            style: FluentTheme.of(context)
                                                .typography
                                                .bodyStrong
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            children: AnnotationSeverity.values
                                                .map((severity) {
                                              return _SummaryPill(
                                                label: _severityLabel(severity),
                                                value:
                                                    '${severityCounts[severity] ?? 0}',
                                                color: _severityColor(severity),
                                              );
                                            }).toList(),
                                          ),
                                          const SizedBox(height: 16),
                                          Text(
                                            'Oyun Fazlari',
                                            style: FluentTheme.of(context)
                                                .typography
                                                .bodyStrong
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            children:
                                                GamePhase.values.map((phase) {
                                              return _SummaryPill(
                                                label: _phaseLabel(phase),
                                                value:
                                                    '${phaseCounts[phase] ?? 0}',
                                                color: const Color(0xFF2E7D32),
                                              );
                                            }).toList(),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    _SectionCard(
                                      title: 'Kritik Anlar',
                                      child: topMistakes.isEmpty
                                          ? const Text(
                                              'Analiz sonrasinda kritik hata kartlari burada gorunecek.')
                                          : Column(
                                              children: topMistakes
                                                  .take(3)
                                                  .map((annotation) {
                                                final tone = _severityColor(
                                                    annotation.severity);
                                                return GestureDetector(
                                                  onTap: () =>
                                                      controller.jumpToPly(
                                                          annotation.ply),
                                                  child: Container(
                                                    margin:
                                                        const EdgeInsets.only(
                                                            bottom: 10),
                                                    padding:
                                                        const EdgeInsets.all(
                                                            12),
                                                    decoration: BoxDecoration(
                                                      color: tone.withValues(
                                                          alpha: 0.10),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              16),
                                                      border: Border.all(
                                                          color:
                                                              tone.withValues(
                                                                  alpha: 0.25)),
                                                    ),
                                                    child: Row(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: <Widget>[
                                                        Icon(FluentIcons.flag,
                                                            color: tone),
                                                        const SizedBox(
                                                            width: 12),
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: <Widget>[
                                                              Text(
                                                                '${_formatMoveStepReference(annotation.ply)} ${annotation.san} • ${_severityLabel(annotation.severity)}',
                                                                style:
                                                                    TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: tone,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  height: 4),
                                                              Text(
                                                                  'Kayip: ${annotation.centipawnLoss}'),
                                                              const SizedBox(
                                                                  height: 4),
                                                              Text(annotation
                                                                  .note),
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                );
                                              }).toList(),
                                            ),
                                    ),
                                    const SizedBox(height: 16),
                                    _SectionCard(
                                      title: 'Antrenor Ozeti',
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(state.summary?.summary ??
                                              'Henuz antrenor ozeti yok.'),
                                          const SizedBox(height: 12),
                                          if (state.summary != null)
                                            ...state.summary!.insights.map(
                                              (insight) => Padding(
                                                padding: const EdgeInsets.only(
                                                    bottom: 10),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: <Widget>[
                                                    Text(
                                                      insight.title,
                                                      style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w700),
                                                    ),
                                                    Text(insight.body),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          if (state.summary !=
                                              null) ...<Widget>[
                                            const SizedBox(height: 8),
                                            Text(
                                              'Guven notu',
                                              style: FluentTheme.of(context)
                                                  .typography
                                                  .bodyStrong
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(state.summary!.confidenceNote),
                                          ],
                                          if (state.summary !=
                                              null) ...<Widget>[
                                            const SizedBox(height: 8),
                                            Text(
                                              'Sonraki oyun kurallari',
                                              style: FluentTheme.of(context)
                                                  .typography
                                                  .bodyStrong
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            const SizedBox(height: 8),
                                            ...state.summary!.nextGameRules.map(
                                              (rule) => Padding(
                                                padding: const EdgeInsets.only(
                                                    bottom: 6),
                                                child: Text('• $rule'),
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              'Antrenman odagi',
                                              style: FluentTheme.of(context)
                                                  .typography
                                                  .bodyStrong
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            const SizedBox(height: 8),
                                            ...state.summary!.trainingFocus.map(
                                              (focus) => Padding(
                                                padding: const EdgeInsets.only(
                                                    bottom: 6),
                                                child: Text('• $focus'),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<StoredGame> _filterAnalyzedGames(
    List<StoredGame> games, {
    required StoredGame? currentGame,
  }) {
    final query = _archiveSearchController.text.trim().toLowerCase();
    return games.where((game) {
      final matchesFilter = switch (_archiveFilter) {
        _AnalysisArchiveFilter.all => true,
        _AnalysisArchiveFilter.sameOpening =>
          currentGame?.opening?.eco != null &&
              game.opening?.eco == currentGame!.opening!.eco,
        _AnalysisArchiveFilter.sameOpponent => currentGame != null &&
            (game.whitePlayer == currentGame.whitePlayer ||
                game.blackPlayer == currentGame.blackPlayer ||
                game.whitePlayer == currentGame.blackPlayer ||
                game.blackPlayer == currentGame.whitePlayer),
      };
      if (!matchesFilter) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      final dateLabel = game.createdAt == null
          ? ''
          : '${game.createdAt!.day.toString().padLeft(2, '0')}.${game.createdAt!.month.toString().padLeft(2, '0')}.${game.createdAt!.year}';
      final haystack = [
        game.localizedTitle,
        game.whitePlayer,
        game.blackPlayer,
        game.opening?.localizedDisplayName ?? '',
        game.opening?.eco ?? '',
        dateLabel,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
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

List<_MoveRow> _buildMoveRows({
  required List<ParsedMove> moves,
  required List<MoveAnnotation> annotations,
  required _SeverityFilter filter,
  required Map<int, List<VariationNode>> moveTree,
}) {
  final annotationByPly = <int, MoveAnnotation>{
    for (final annotation in annotations) annotation.ply: annotation,
  };

  final rows = <_MoveRow>[];
  for (var i = 0; i < moves.length; i += 2) {
    final white = moves[i];
    final black = i + 1 < moves.length ? moves[i + 1] : null;
    final row = _MoveRow(
      moveNumber: ((white.ply + 1) ~/ 2),
      white: white,
      black: black,
      whiteAnnotation: annotationByPly[white.ply],
      blackAnnotation: black == null ? null : annotationByPly[black.ply],
      whiteVariations: moveTree[white.ply],
      blackVariations: black == null ? null : moveTree[black.ply],
    );
    rows.add(row);
  }

  if (filter == _SeverityFilter.all) {
    return rows;
  }

  return rows.where((row) {
    final annotationsForRow = <MoveAnnotation?>[
      row.whiteAnnotation,
      row.blackAnnotation
    ];
    return annotationsForRow.any((annotation) {
      if (annotation == null) {
        return false;
      }
      return switch (filter) {
        _SeverityFilter.blunder =>
          annotation.severity == AnnotationSeverity.blunder,
        _SeverityFilter.mistake =>
          annotation.severity == AnnotationSeverity.mistake,
        _SeverityFilter.inaccuracy =>
          annotation.severity == AnnotationSeverity.inaccuracy,
        _SeverityFilter.all => true,
      };
    });
  }).toList();
}

MoveAnnotation? _annotationForPly(List<MoveAnnotation> annotations, int ply) {
  for (final annotation in annotations) {
    if (annotation.ply == ply) {
      return annotation;
    }
  }
  return null;
}

class _BatchSessionCard extends StatelessWidget {
  const _BatchSessionCard({
    required this.state,
    required this.onSelectGame,
  });

  final AnalysisState state;
  final Future<void> Function(int index) onSelectGame;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1D2625),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            state.isAnalyzing
                ? state.analysisStepLabel ?? 'Toplu analiz suruyor'
                : '${state.batchRequestedGamesCount} secimlik analiz oturumu',
            style: FluentTheme.of(context).typography.bodyStrong,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _BatchCountPill(
                label: 'Secilen',
                value: '${state.batchRequestedGamesCount}',
                color: const Color(0xFF3FC9BC),
              ),
              _BatchCountPill(
                label: 'Kuyruk',
                value: '${state.batchGames.length}',
                color: const Color(0xFF6FA8FF),
              ),
              _BatchCountPill(
                label: 'Atlanan',
                value: '${state.skippedBatchGamesCount}',
                color: const Color(0xFFD9A441),
              ),
              _BatchCountPill(
                label: 'Hazir',
                value: '${state.completedBatchGamesCount}',
                color: const Color(0xFF58B96E),
              ),
              _BatchCountPill(
                label: 'Bekleyen',
                value: '${state.pendingBatchGamesCount}',
                color: const Color(0xFFE39A53),
              ),
              _BatchCountPill(
                label: 'Hata',
                value: '${state.failedBatchGamesCount}',
                color: const Color(0xFFE06464),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 88,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: state.batchGames.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final game = state.batchGames[index];
                final selected = state.batchSelectedIndex == index;
                final isCurrent = state.batchAnalysisCurrentGame - 1 == index;
                final ready = game.summary != null;
                final failed = state.batchFailedGameKeys.contains(
                  '${game.id ?? '-'}|${game.title}|${game.createdAt?.toIso8601String() ?? '-'}',
                );
                return SizedBox(
                  width: 210,
                  child: Button(
                    onPressed: state.isAnalyzing && !selected
                        ? null
                        : () => onSelectGame(index),
                    style: ButtonStyle(
                      padding: WidgetStateProperty.all(
                        const EdgeInsets.all(12),
                      ),
                      backgroundColor: WidgetStatePropertyAll(
                        selected
                            ? const Color(0xFF213836)
                            : const Color(0xFF2A2A2A),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${index + 1}. ${game.localizedTitle}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          isCurrent
                              ? 'Guncel oyun'
                              : failed
                                  ? 'Hata aldi'
                                  : ready
                                      ? 'Rapor hazir'
                                      : 'Bekliyor',
                          style: FluentTheme.of(context)
                              .typography
                              .caption
                              ?.copyWith(
                                color: isCurrent
                                    ? const Color(0xFF3FC9BC)
                                    : failed
                                        ? const Color(0xFFE06464)
                                        : ready
                                            ? const Color(0xFF58B96E)
                                            : null,
                              ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BatchCountPill extends StatelessWidget {
  const _BatchCountPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        '$label: $value',
        style: FluentTheme.of(
          context,
        )
            .typography
            .caption
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _AnalysisDesktopLayout extends StatelessWidget {
  const _AnalysisDesktopLayout({
    required this.constraints,
    required this.game,
    required this.state,
    required this.controller,
    required this.boardFlipped,
    required this.onToggleBoardOrientation,
    required this.boardFen,
    required this.selectedAnalysis,
    required this.topMistakes,
    required this.severityCounts,
    required this.phaseCounts,
    required this.moveRows,
    required this.selectedAnnotation,
    required this.filter,
    required this.onFilterChanged,
    required this.profileCoach,
    required this.analyzedGames,
    required this.totalAnalyzedGames,
    required this.archiveSearchController,
    required this.archiveFilter,
    required this.onArchiveFilterChanged,
    required this.onArchiveSearchChanged,
  });

  final BoxConstraints constraints;
  final StoredGame? game;
  final AnalysisState state;
  final AnalysisController controller;
  final bool boardFlipped;
  final VoidCallback onToggleBoardOrientation;
  final String boardFen;
  final PositionAnalysis? selectedAnalysis;
  final List<MoveAnnotation> topMistakes;
  final Map<AnnotationSeverity, int> severityCounts;
  final Map<GamePhase, int> phaseCounts;
  final List<_MoveRow> moveRows;
  final MoveAnnotation? selectedAnnotation;
  final _SeverityFilter filter;
  final ValueChanged<_SeverityFilter> onFilterChanged;
  final ProfileCoachSnapshot? profileCoach;
  final List<StoredGame> analyzedGames;
  final int totalAnalyzedGames;
  final TextEditingController archiveSearchController;
  final _AnalysisArchiveFilter archiveFilter;
  final ValueChanged<_AnalysisArchiveFilter> onArchiveFilterChanged;
  final VoidCallback onArchiveSearchChanged;

  @override
  Widget build(BuildContext context) {
    final lines = selectedAnalysis?.lines ?? const <EngineLine>[];
    final insights = state.summary?.insights ?? const <CoachingInsight>[];
    final boardFlex = constraints.maxWidth >= 1520 ? 5 : 4;
    final sideFlex = constraints.maxWidth >= 1520 ? 6 : 5;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: boardFlex,
            child: _buildBoardPanel(context),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: sideFlex,
            child: _buildRightTabbedPanel(
              context,
              lines: lines,
              insights: insights,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRightTabbedPanel(
    BuildContext context, {
    required List<EngineLine> lines,
    required List<CoachingInsight> insights,
  }) {
    return _AnalysisRightWorkspace(
      searchController: archiveSearchController,
      archiveFilter: archiveFilter,
      onArchiveFilterChanged: onArchiveFilterChanged,
      onSearchChanged: onArchiveSearchChanged,
      archiveView: _buildArchiveTabBody(context),
      movesView: Column(
        children: <Widget>[
          _buildSelectedMoveMiniBar(context),
          const SizedBox(height: 10),
          SizedBox(
            height: 64,
            child: _buildVariationChipsBar(context, lines),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _buildInlineMovesPanel(context),
          ),
        ],
      ),
      summaryView: Scrollbar(
        thumbVisibility: true,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const ClampingScrollPhysics(),
          children: <Widget>[
            SizedBox(
              height: 560,
              child: _buildSummaryPanel(context),
            ),
          ],
        ),
      ),
      chartView: _buildChartPanel(),
      coachingView: _buildCoachingPanel(context, insights),
      notationPaperView: _buildMovesPanel(context),
    );
  }

  Widget _buildArchiveTabBody(BuildContext context) {
    if (analyzedGames.isEmpty) {
      return const Center(
        child: Text('Henuz analizli oyun bulunmuyor.'),
      );
    }

    final currentKey = game == null
        ? null
        : '${game!.id ?? '-'}|${game!.title}|${game!.createdAt?.toIso8601String() ?? '-'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '${analyzedGames.length}/$totalAnalyzedGames oyun',
          style: FluentTheme.of(context).typography.caption,
        ),
        const SizedBox(height: 8),
        const _AnalysisArchiveHeader(),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.separated(
            physics: const ClampingScrollPhysics(),
            itemCount: analyzedGames.length,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final archiveGame = analyzedGames[index];
              final isCurrent =
                  '${archiveGame.id ?? '-'}|${archiveGame.title}|${archiveGame.createdAt?.toIso8601String() ?? '-'}' ==
                      currentKey;
              return _AnalysisArchiveRow(
                game: archiveGame,
                isCurrent: isCurrent,
                onOpen: () => controller.loadGame(archiveGame),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryPanel(BuildContext context) {
    return _DetailSurfaceCard(
      fillChild: true,
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const ClampingScrollPhysics(),
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _SummaryPill(
                label: 'Acilis',
                value: game?.opening?.eco ?? 'Yerel',
                color: const Color(0xFF2E7D32),
              ),
              _SummaryPill(
                label: 'Degerlendirme',
                value: selectedAnalysis?.primaryLine?.score.label ?? '--',
                color: const Color(0xFF2E7D32),
              ),
              _SummaryPill(
                label: 'Hamle',
                value: _formatMoveStepValue(state.currentPly),
                color: const Color(0xFF9C6644),
              ),
              _SummaryPill(
                label: 'Durum',
                value: state.isAnalyzing ? 'Analiz aktif' : 'Hazir',
                color: state.isAnalyzing
                    ? const Color(0xFFEF5350)
                    : const Color(0xFF2E7D32),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, summaryConstraints) {
              final openingDetails = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    game?.opening?.localizedDisplayName ??
                        'Acilis tespit edilmedi',
                    style:
                        FluentTheme.of(context).typography.subtitle?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                  ),
                  const SizedBox(height: 4),
                  Text(game?.opening?.eco ?? 'Yerel eslesme'),
                ],
              );
              final evalBadge = _EvalBadge(
                label: selectedAnalysis?.primaryLine?.score.label ?? '--',
              );

              if (summaryConstraints.maxWidth < 420) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    openingDetails,
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: evalBadge,
                    ),
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: openingDetails),
                  const SizedBox(width: 12),
                  evalBadge,
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            _humanizeMoveText(
              state.summary?.summary ??
                  'Bu oyun icin henuz tam analiz kaydi yok. "Oyunu analiz et" ile motor ve antrenor ciktilarini uretebilirsiniz.',
            ),
          ),
          if (profileCoach != null) ...<Widget>[
            Builder(
              builder: (context) {
                final snapshot = profileCoach;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SizedBox(height: 16),
                    Text(
                      'Profil antrenoru raporu',
                      style: FluentTheme.of(context).typography.bodyStrong,
                    ),
                    const SizedBox(height: 6),
                    Text(_humanizeMoveText(snapshot!.headline)),
                    const SizedBox(height: 10),
                    _ProfileCoachWrap(
                      items: <_ProfileCoachBlock>[
                        _ProfileCoachBlock(
                          title: 'Genel durum',
                          lines: <String>[
                            _humanizeMoveText(snapshot.playerProfile),
                            _humanizeMoveText(snapshot.overallAssessment),
                          ],
                        ),
                        _ProfileCoachBlock(
                          title: 'Tekrarlayan hatalar',
                          lines: snapshot.recurringMistakes
                              .map(_humanizeMoveText)
                              .toList(),
                        ),
                        _ProfileCoachBlock(
                          title: 'Acilis tavsiyeleri',
                          lines: snapshot.openingAdvice
                              .map(_humanizeMoveText)
                              .toList(),
                        ),
                        _ProfileCoachBlock(
                          title: 'Oyun ici tavsiyeler',
                          lines: snapshot.gameAdvice
                              .map(_humanizeMoveText)
                              .toList(),
                        ),
                        _ProfileCoachBlock(
                          title: 'Antrenor plani',
                          lines: snapshot.trainingBlueprint
                              .map(_humanizeMoveText)
                              .toList(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _humanizeMoveText(snapshot.confidenceNote),
                      style: FluentTheme.of(context).typography.caption,
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBoardPanel(BuildContext context) {
    final boardTitle = game == null
        ? 'Tahta'
        : 'Beyaz: ${game!.whitePlayer}  •  Siyah: ${game!.blackPlayer}';
    return _SectionCard(
      title: boardTitle,
      fillChild: true,
      child: LayoutBuilder(
        builder: (context, boardConstraints) {
          final isCompactBoard = boardConstraints.maxWidth < 920;
          final isShortBoard = boardConstraints.maxHeight < 620;
          final horizontalPadding = isCompactBoard ? 6.0 : 10.0;
          final availableBoardWidth = math.max(
            180.0,
            boardConstraints.maxWidth - (horizontalPadding * 2),
          );
          final navigatorHeight = isShortBoard
              ? 88.0
              : (boardConstraints.maxWidth < 760 ? 112.0 : 96.0);
          final verticalGap = isShortBoard ? 8.0 : 10.0;
          final minBoardSize = math.min(
            availableBoardWidth,
            boardConstraints.maxWidth < 680 ? 200.0 : 232.0,
          );
          final maxBoardHeight = math.max(
            minBoardSize,
            boardConstraints.maxHeight - navigatorHeight - verticalGap,
          );
          final fittedBoardSize = math.max(
            minBoardSize,
            math.min(
              availableBoardWidth,
              maxBoardHeight,
            ),
          );

          return Column(
            children: <Widget>[
              Expanded(
                child: Center(
                  child: Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: horizontalPadding),
                    child: SizedBox(
                      width: fittedBoardSize,
                      height: fittedBoardSize,
                      child: _AnalysisBoard(
                        size: fittedBoardSize,
                        fen: state.currentFen,
                        flipped: boardFlipped,
                        onMove: controller.playManualMove,
                        onToggleOrientation: onToggleBoardOrientation,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: verticalGap),
              _BoardNavigator(
                currentPly: state.currentPly,
                maxPly: game?.moves.length ?? 0,
                selectedMove: state.selectedMove,
                onStart: () => controller.jumpToPly(0),
                onPrevious: controller.stepBackward,
                onNext: controller.stepForward,
                onEnd: () => controller.jumpToPly(game?.moves.length ?? 0),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMovesPanel(BuildContext context) {
    return _DetailSurfaceCard(
      fillChild: true,
      child: game == null || game!.moves.isEmpty
          ? const Center(child: Text('Hamle listesi bulunmuyor.'))
          : _buildScoreSheetSurface(context, moveRows),
    );
  }

  Widget _buildInlineMovesPanel(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    if (game == null || game!.moves.isEmpty) {
      return _DetailSurfaceCard(
        fillChild: true,
        child: const Center(child: Text('Hamle listesi bulunmuyor.')),
      );
    }

    return _DetailSurfaceCard(
      fillChild: true,
      child: Scrollbar(
        thumbVisibility: true,
        child: SingleChildScrollView(
          padding: EdgeInsets.zero,
          physics: const ClampingScrollPhysics(),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF262626) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color:
                    isDark ? const Color(0xFF404040) : const Color(0xFFD6DAE1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  game!.localizedTitle,
                  style: FluentTheme.of(context).typography.subtitle?.copyWith(
                        color: isDark ? Colors.white : const Color(0xFF101828),
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${game?.opening?.localizedDisplayName ?? 'Acilis bilinmiyor'}  ${game?.createdAt == null ? '' : '${game!.createdAt!.day.toString().padLeft(2, '0')}.${game!.createdAt!.month.toString().padLeft(2, '0')}.${game!.createdAt!.year}'}',
                  style: FluentTheme.of(context).typography.caption?.copyWith(
                        color: isDark
                            ? const Color(0xFFB8B8B8)
                            : const Color(0xFF667085),
                      ),
                ),
                const SizedBox(height: 10),
                Container(
                  height: 1,
                  color: isDark
                      ? const Color(0xFF404040)
                      : const Color(0xFFD6DAE1),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 14,
                  runSpacing: 10,
                  children: moveRows.map((row) {
                    return _InlineNotationPair(
                      row: row,
                      currentPly: state.currentPly,
                      onJumpToPly: controller.jumpToPly,
                      darkTheme: isDark,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Text(
                  game!.result ?? '-',
                  style: FluentTheme.of(context)
                      .typography
                      .bodyStrong
                      ?.copyWith(
                        color: isDark ? Colors.white : const Color(0xFF101828),
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScoreSheetSurface(BuildContext context, List<_MoveRow> rows) {
    const paperColor = Color(0xFFF1EBD8);
    const paperBorder = Color(0xFFD8CCAA);
    return Scrollbar(
      thumbVisibility: true,
      child: SingleChildScrollView(
        padding: EdgeInsets.zero,
        physics: const ClampingScrollPhysics(),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: paperColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: paperBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                game?.localizedTitle ?? 'Kayitli oyun',
                style: FluentTheme.of(context).typography.subtitle?.copyWith(
                      color: const Color(0xFF1F2238),
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                '${game?.opening?.localizedDisplayName ?? 'Acilis bilinmiyor'}  ${game?.createdAt == null ? '' : '${game!.createdAt!.day.toString().padLeft(2, '0')}.${game!.createdAt!.month.toString().padLeft(2, '0')}.${game!.createdAt!.year}'}',
                style: FluentTheme.of(context).typography.caption?.copyWith(
                      color: const Color(0xFF6D6248),
                    ),
              ),
              const SizedBox(height: 10),
              Container(height: 1, color: paperBorder),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columnCount = constraints.maxWidth >= 960
                      ? 4
                      : constraints.maxWidth >= 700
                          ? 3
                          : constraints.maxWidth >= 460
                              ? 2
                              : 1;
                  final rowsPerColumn = (rows.length / columnCount).ceil();
                  final columns = List<List<_MoveRow>>.generate(
                    columnCount,
                    (columnIndex) {
                      final start = columnIndex * rowsPerColumn;
                      if (start >= rows.length) {
                        return const <_MoveRow>[];
                      }
                      final end = math.min(start + rowsPerColumn, rows.length);
                      return rows.sublist(start, end);
                    },
                  ).where((column) => column.isNotEmpty).toList();

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var columnIndex = 0;
                          columnIndex < columns.length;
                          columnIndex++) ...[
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              border: columnIndex == columns.length - 1
                                  ? null
                                  : const Border(
                                      right: BorderSide(color: paperBorder),
                                    ),
                            ),
                            child: Column(
                              children: [
                                for (var rowIndex = 0;
                                    rowIndex < columns[columnIndex].length;
                                    rowIndex++)
                                  _buildScoreSheetGridRow(
                                    context,
                                    row: columns[columnIndex][rowIndex],
                                    striped: rowIndex.isOdd,
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (columnIndex != columns.length - 1)
                          const SizedBox(width: 8),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScoreSheetGridRow(
    BuildContext context, {
    required _MoveRow row,
    required bool striped,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: striped ? const Color(0xFFF7F2E3) : Colors.transparent,
        border: const Border(
          bottom: BorderSide(color: Color(0xFFD8CCAA)),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '${row.moveNumber}.',
              style: FluentTheme.of(context).typography.caption?.copyWith(
                    color: const Color(0xFF6D6248),
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          Expanded(
            child: row.white == null
                ? const SizedBox.shrink()
                : _ScoreSheetMoveToken(
                    move: row.white!,
                    selected: row.white!.ply == state.currentPly,
                    onTap: () => controller.jumpToPly(row.white!.ply),
                  ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: row.black == null
                ? const SizedBox.shrink()
                : _ScoreSheetMoveToken(
                    move: row.black!,
                    selected: row.black!.ply == state.currentPly,
                    onTap: () => controller.jumpToPly(row.black!.ply),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildVariationChipsBar(
    BuildContext context,
    List<EngineLine> lines,
  ) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    if (lines.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2F2F2F) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF434343) : const Color(0xFFD6DAE1),
          ),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Motor varyanti henuz yok.',
            style: FluentTheme.of(context).typography.caption,
          ),
        ),
      );
    }

    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.zero,
      physics: const ClampingScrollPhysics(),
      itemCount: lines.length,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final line = lines[index];
        final variationRows = _buildVariationRows(
          fen: selectedAnalysis?.fen ?? state.currentFen,
          principalVariation: line.principalVariation,
        );
        final variationText = variationRows.isEmpty
            ? line.principalVariation.join(' ')
            : variationRows.take(2).map((row) {
                return formatNotationPair(
                  moveNumber: row.moveNumber,
                  whiteSan: row.whiteSan,
                  blackSan: row.blackSan,
                );
              }).join('   ');

        return Container(
          width: 250,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2F2F2F) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? const Color(0xFF434343) : const Color(0xFFD6DAE1),
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF213836),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '#${line.multiPv}',
                  style: FluentTheme.of(context).typography.caption?.copyWith(
                        color: const Color(0xFF9EF0E4),
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${line.score.label}  $variationText',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FluentTheme.of(context).typography.caption,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSelectedMoveMiniBar(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    if (selectedAnnotation == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2F2F2F) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF434343) : const Color(0xFFD6DAE1),
          ),
        ),
        child: Text(
          'Secili hamle bilgisi, bir hamleye tikladiginizda burada gorunur.',
          style: FluentTheme.of(context).typography.caption,
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2F2F2F) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _severityColor(selectedAnnotation!.severity)
              .withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: <Widget>[
          _SummaryPill(
            label: 'Hamle',
            value: selectedAnnotation!.san,
            color: _severityColor(selectedAnnotation!.severity),
          ),
          const SizedBox(width: 8),
          _SummaryPill(
            label: 'Durum',
            value: _severityLabel(selectedAnnotation!.severity),
            color: _severityColor(selectedAnnotation!.severity),
          ),
          const SizedBox(width: 8),
          _SummaryPill(
            label: 'Faz',
            value: _phaseLabel(selectedAnnotation!.phase),
            color: const Color(0xFF2E7D32),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              selectedAnnotation!.note,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FluentTheme.of(context).typography.caption,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartPanel() {
    return _DetailSurfaceCard(
      title: 'Degerlendirme grafigi',
      fillChild: true,
      child: LineChart(
        LineChartData(
          titlesData: const FlTitlesData(show: false),
          gridData: const FlGridData(show: true),
          borderData: FlBorderData(show: false),
          lineBarsData: <LineChartBarData>[
            LineChartBarData(
              color: const Color(0xFF2E7D32),
              isCurved: true,
              dotData: FlDotData(
                show: true,
                checkToShowDot: (spot, barData) {
                  return state.currentPly > 0 &&
                      spot.x.toInt() == state.currentPly - 1;
                },
              ),
              spots: <FlSpot>[
                for (var i = 0; i < state.annotations.length; i++)
                  FlSpot(i.toDouble(), state.annotations[i].evalAfter / 100),
              ],
            ),
          ],
          lineTouchData: LineTouchData(
            handleBuiltInTouches: true,
            touchCallback: (event, response) {
              final spots = response?.lineBarSpots;
              final spot =
                  spots != null && spots.isNotEmpty ? spots.first : null;
              if (spot != null) {
                controller.jumpToPly(spot.x.toInt() + 1);
              }
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCoachingPanel(
    BuildContext context,
    List<CoachingInsight> insights,
  ) {
    final engineSummary = selectedAnalysis == null
        ? 'Motor ciktisi bekleniyor.'
        : 'Derinlik ${selectedAnalysis!.depth} • En iyi ${_formatEngineBestMove(selectedAnalysis!)}';
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return _DetailSurfaceCard(
      fillChild: true,
      child: Scrollbar(
        thumbVisibility: true,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const ClampingScrollPhysics(),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF313131) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF404040)
                      : const Color(0xFFD6DAE1),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 520;
                  final summaryText = _humanizeMoveText(
                    state.summary?.summary ?? 'Henuz antrenor ozeti yok.',
                  );
                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          engineSummary,
                          style: FluentTheme.of(context)
                              .typography
                              .bodyStrong
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          summaryText,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        flex: 3,
                        child: Text(
                          engineSummary,
                          style: FluentTheme.of(context)
                              .typography
                              .bodyStrong
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 5,
                        child: Text(
                          summaryText,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            if (state.isAnalyzing) ...<Widget>[
              ProgressBar(value: state.analysisProgress),
              const SizedBox(height: 8),
              Text(state.analysisStepLabel ?? 'Analiz suruyor'),
              if (state.analysisTotalSteps > 0)
                Text(
                  '${state.analysisCurrentStep}/${state.analysisTotalSteps} adim',
                  style: FluentTheme.of(context).typography.caption,
                ),
              const SizedBox(height: 12),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ...AnnotationSeverity.values.map((severity) {
                  return _SummaryPill(
                    label: _severityLabel(severity),
                    value: '${severityCounts[severity] ?? 0}',
                    color: _severityColor(severity),
                  );
                }),
                ...GamePhase.values.map((phase) {
                  return _SummaryPill(
                    label: _phaseLabel(phase),
                    value: '${phaseCounts[phase] ?? 0}',
                    color: const Color(0xFF2E7D32),
                  );
                }),
              ],
            ),
            if (topMistakes.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                'Kritik anlar',
                style: FluentTheme.of(context).typography.bodyStrong?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              ...topMistakes.take(3).map((annotation) {
                final tone = _severityColor(annotation.severity);
                return GestureDetector(
                  onTap: () => controller.jumpToPly(annotation.ply),
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: tone.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: tone.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Icon(FluentIcons.flag, color: tone, size: 16),
                        const SizedBox(width: 10),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final compact = constraints.maxWidth < 500;
                              final title =
                                  '${_formatMoveStepReference(annotation.ply)} ${annotation.san} • ${_severityLabel(annotation.severity)}';
                              final note = _humanizeMoveText(annotation.note);
                              if (compact) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      title,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: tone,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Kayip ${annotation.centipawnLoss} • $note',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                );
                              }
                              return Row(
                                children: <Widget>[
                                  Expanded(
                                    flex: 4,
                                    child: Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: tone,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Kayip ${annotation.centipawnLoss}',
                                    style: FluentTheme.of(context)
                                        .typography
                                        .caption
                                        ?.copyWith(
                                          color: tone,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 5,
                                    child: Text(
                                      note,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
            if (insights.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                'Icgoruler',
                style: FluentTheme.of(context).typography.bodyStrong?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              ...insights.map(
                (insight) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF313131)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF404040)
                            : const Color(0xFFD6DAE1),
                      ),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth < 520) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                insight.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(insight.body),
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            SizedBox(
                              width: 150,
                              child: Text(
                                insight.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                insight.body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MoveRow {
  const _MoveRow({
    required this.moveNumber,
    required this.white,
    required this.black,
    required this.whiteAnnotation,
    required this.blackAnnotation,
    this.whiteVariations,
    this.blackVariations,
  });

  final int moveNumber;
  final ParsedMove? white;
  final ParsedMove? black;
  final MoveAnnotation? whiteAnnotation;
  final MoveAnnotation? blackAnnotation;
  final List<VariationNode>? whiteVariations;
  final List<VariationNode>? blackVariations;
}

class _AnalysisBoard extends StatelessWidget {
  const _AnalysisBoard({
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
                        builder: (context, candidateData, rejectedData) =>
                            ColoredBox(
                          color: (rank + file).isEven
                              ? const Color(0xFFE6D1AE)
                              : const Color(0xFFB98B63),
                        ),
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
                  style: FluentTheme.of(context).typography.caption?.copyWith(
                        color: const Color(0xFFF7EEE0),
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
                  style: FluentTheme.of(context).typography.caption?.copyWith(
                        color: const Color(0xFFF7EEE0),
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            if (onToggleOrientation != null)
              Positioned(
                top: 8,
                right: 8,
                child: Button(
                  onPressed: onToggleOrientation,
                  child: Icon(
                    flipped
                        ? FluentIcons.locale_language
                        : FluentIcons.switch_widget,
                    size: 14,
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

List<_VariationRow> _buildVariationRows({
  required String fen,
  required List<String> principalVariation,
}) {
  if (principalVariation.isEmpty) {
    return const <_VariationRow>[];
  }

  try {
    Position position = Chess.fromSetup(Setup.parseFen(fen));
    final rows = <_VariationRow>[];

    for (final uci in principalVariation) {
      final move = NormalMove.fromUci(uci);
      final moveNumber = position.fullmoves;
      final whiteToMove = position.turn == Side.white;
      final (nextPosition, san) = position.makeSan(move);

      if (whiteToMove) {
        rows.add(
          _VariationRow(
            moveNumber: moveNumber,
            whiteSan: san,
            blackSan: null,
          ),
        );
      } else if (rows.isNotEmpty && rows.last.moveNumber == moveNumber) {
        final last = rows.removeLast();
        rows.add(
          _VariationRow(
            moveNumber: last.moveNumber,
            whiteSan: last.whiteSan,
            blackSan: san,
          ),
        );
      } else {
        rows.add(
          _VariationRow(
            moveNumber: moveNumber,
            whiteSan: '...',
            blackSan: san,
          ),
        );
      }

      position = nextPosition;
    }

    return rows;
  } catch (_) {
    return const <_VariationRow>[];
  }
}

String _formatEngineBestMove(PositionAnalysis analysis) {
  final bestMove = analysis.bestMove;
  if (bestMove == null || bestMove.isEmpty) {
    return '--';
  }

  try {
    final position = Chess.fromSetup(Setup.parseFen(analysis.fen));
    final move = NormalMove.fromUci(bestMove);
    final (_, san) = position.makeSan(move);
    return '$san ($bestMove)';
  } catch (_) {
    return bestMove;
  }
}

class _VariationRow {
  const _VariationRow({
    required this.moveNumber,
    required this.whiteSan,
    required this.blackSan,
  });

  final int moveNumber;
  final String? whiteSan;
  final String? blackSan;
}

class _HoverSurface extends StatefulWidget {
  const _HoverSurface({
    required this.builder,
    this.cursor = SystemMouseCursors.click,
  });

  final Widget Function(BuildContext context, bool hovered) builder;
  final MouseCursor cursor;

  @override
  State<_HoverSurface> createState() => _HoverSurfaceState();
}

class _HoverSurfaceState extends State<_HoverSurface> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.cursor,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: widget.builder(context, _hovered),
    );
  }
}

class _AnimatedReveal extends StatelessWidget {
  const _AnimatedReveal({
    required this.child,
    this.duration = const Duration(milliseconds: 220),
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.98, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, builtChild) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 12),
            child: builtChild,
          ),
        );
      },
      child: child,
    );
  }
}

class _BoardNavigator extends StatelessWidget {
  const _BoardNavigator({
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
    final moveLabel = selectedMove == null
        ? 'Baslangic pozisyonu'
        : '${((selectedMove!.ply + 1) ~/ 2)}. ${selectedMove!.san}';
    final compact = maxPly >= 100 || moveLabel.length > 24;
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF404040) : const Color(0xFFD6DAE1),
        ),
      ),
      child: compact
          ? Column(
              children: <Widget>[
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.15),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Text(
                    moveLabel,
                    key: ValueKey<String>(moveLabel),
                    style: FluentTheme.of(context).typography.bodyStrong,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: _buildNavigatorButtons(),
                ),
              ],
            )
          : Row(
              children: <Widget>[
                ..._buildNavigatorButtons(),
                Expanded(
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.12),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: Text(
                        moveLabel,
                        key: ValueKey<String>(moveLabel),
                        style: FluentTheme.of(context).typography.bodyStrong,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  List<Widget> _buildNavigatorButtons() {
    return <Widget>[
      Tooltip(
        message: 'Basa don',
        child: IconButton(
          icon: const Icon(FluentIcons.previous, size: 14),
          onPressed: onStart,
        ),
      ),
      const SizedBox(width: 2),
      Tooltip(
        message: 'Onceki hamle',
        child: IconButton(
          icon: const Icon(FluentIcons.chevron_left, size: 14),
          onPressed: onPrevious,
        ),
      ),
      const SizedBox(width: 2),
      Tooltip(
        message: 'Sonraki hamle',
        child: IconButton(
          icon: const Icon(FluentIcons.chevron_right, size: 14),
          onPressed: onNext,
        ),
      ),
      const SizedBox(width: 2),
      Tooltip(
        message: 'Sona git',
        child: IconButton(
          icon: const Icon(FluentIcons.next, size: 14),
          onPressed: onEnd,
        ),
      ),
    ];
  }
}

class _MoveCell extends StatelessWidget {
  const _MoveCell({
    required this.move,
    required this.annotation,
    required this.selected,
    required this.onTap,
  });

  final ParsedMove? move;
  final MoveAnnotation? annotation;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (move == null) {
      return const SizedBox.shrink();
    }

    final color = annotation == null
        ? null
        : _severityColor(annotation?.severity ?? AnnotationSeverity.good);
    return AnimatedScale(
      scale: selected ? 1.01 : 1,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: _HoverSurface(
        cursor:
            onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
        builder: (context, hovered) => GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? FluentTheme.of(context).accentColor.withValues(alpha: 0.22)
                  : hovered
                      ? (color ?? const Color(0xFF4A4A4A))
                          .withValues(alpha: 0.16)
                      : color?.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected
                    ? FluentTheme.of(context).accentColor
                    : color?.withValues(alpha: hovered ? 0.40 : 0.25) ??
                        (FluentTheme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF404040)
                            : const Color(0xFFD6DAE1)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  move!.san,
                  style: FluentTheme.of(context).typography.bodyStrong,
                ),
                if (annotation != null)
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    style: FluentTheme.of(context).typography.caption!.copyWith(
                          color: color,
                          fontWeight: selected || hovered
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                    child: Text('Kayip ${annotation!.centipawnLoss}'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreSheetMoveToken extends StatelessWidget {
  const _ScoreSheetMoveToken({
    required this.move,
    required this.selected,
    required this.onTap,
    this.darkTheme = false,
  });

  final ParsedMove move;
  final bool selected;
  final VoidCallback onTap;
  final bool darkTheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: selected
              ? const Color(0xFF7FB3FF)
              : darkTheme
                  ? const Color(0xFF262626)
                  : Colors.transparent,
          width: selected ? 1.2 : 1,
        ),
        boxShadow: selected
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x553A78FF),
                  blurRadius: 10,
                  spreadRadius: 0.5,
                ),
              ]
            : null,
      ),
      child: Button(
        onPressed: onTap,
        style: ButtonStyle(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          ),
          backgroundColor: WidgetStatePropertyAll(
            selected
                ? const Color(0xFF162A63)
                : darkTheme
                    ? const Color(0xFF262626)
                    : Colors.transparent,
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(3),
              side: BorderSide(
                color: selected
                    ? const Color(0xFF162A63)
                    : darkTheme
                        ? const Color(0xFF262626)
                        : Colors.transparent,
              ),
            ),
          ),
        ),
        child: Text(
          move.san,
          style: FluentTheme.of(context).typography.body?.copyWith(
                color: darkTheme
                    ? const Color(0xFFF6F7FB)
                    : selected
                        ? const Color(0xFFF7F2E3)
                        : const Color(0xFF243A86),
                fontStyle: FontStyle.italic,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
        ),
      ),
    );
  }
}

class _InlineNotationPair extends StatelessWidget {
  const _InlineNotationPair({
    required this.row,
    required this.currentPly,
    required this.onJumpToPly,
    this.darkTheme = false,
  });

  final _MoveRow row;
  final int currentPly;
  final ValueChanged<int> onJumpToPly;
  final bool darkTheme;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        Text(
          '${row.moveNumber}.',
          style: FluentTheme.of(context).typography.body?.copyWith(
                color: darkTheme
                    ? const Color(0xFFE8ECF4)
                    : const Color(0xFF151A28),
                fontWeight: FontWeight.w700,
              ),
        ),
        if (row.white != null)
          _ScoreSheetMoveToken(
            move: row.white!,
            selected: row.white!.ply == currentPly,
            onTap: () => onJumpToPly(row.white!.ply),
            darkTheme: darkTheme,
          ),
        if (row.black != null)
          _ScoreSheetMoveToken(
            move: row.black!,
            selected: row.black!.ply == currentPly,
            onTap: () => onJumpToPly(row.black!.ply),
            darkTheme: darkTheme,
          ),
      ],
    );
  }
}

Color _severityColor(AnnotationSeverity severity) {
  switch (severity) {
    case AnnotationSeverity.good:
      return const Color(0xFF4CAF50);
    case AnnotationSeverity.inaccuracy:
      return const Color(0xFFE0A060);
    case AnnotationSeverity.mistake:
      return const Color(0xFFFF9800);
    case AnnotationSeverity.blunder:
      return const Color(0xFFEF5350);
  }
}

String _formatMoveStepValue(int ply) => formatMoveNumberValue(ply);

String _formatMoveStepReference(int ply) => formatMoveReference(ply);

String _humanizeMoveText(String text) {
  return text.replaceAllMapped(
    RegExp(
      r'(\d+)\.?\s*ply(?:\s+civarinda|\s+civarindaki)?',
      caseSensitive: false,
    ),
    (match) {
      final ply = int.tryParse(match.group(1) ?? '');
      if (ply == null) {
        return match.group(0) ?? '';
      }
      return formatMoveReference(ply);
    },
  );
}

String _severityLabel(AnnotationSeverity severity) {
  return switch (severity) {
    AnnotationSeverity.good => 'Dogru',
    AnnotationSeverity.inaccuracy => 'Isabetsizlik',
    AnnotationSeverity.mistake => 'Hata',
    AnnotationSeverity.blunder => 'Agir hata',
  };
}

String _phaseLabel(GamePhase phase) {
  return switch (phase) {
    GamePhase.opening => 'Acilis',
    GamePhase.middlegame => 'Orta oyun',
    GamePhase.endgame => 'Oyun sonu',
  };
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _HoverSurface(
      builder: (context, hovered) => GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: selected ? 1.03 : (hovered ? 1.01 : 1),
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? FluentTheme.of(context).accentColor.withValues(alpha: 0.28)
                  : hovered
                      ? const Color(0xFF3A3A3A)
                      : const Color(0xFF323232),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected
                    ? FluentTheme.of(context).accentColor
                    : hovered
                        ? const Color(0xFF5A5A5A)
                        : const Color(0xFF484848),
              ),
            ),
            child: Text(
              label,
              style: FluentTheme.of(context).typography.caption?.copyWith(
                    color: selected
                        ? FluentTheme.of(context).accentColor
                        : const Color(0xFFCCCCCC),
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return _AnimatedReveal(
      duration: const Duration(milliseconds: 200),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.30)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            '$label: $value',
            style: TextStyle(
              fontSize: 13,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileCoachBlock {
  const _ProfileCoachBlock({
    required this.title,
    required this.lines,
  });

  final String title;
  final List<String> lines;
}

class _ProfileCoachWrap extends StatelessWidget {
  const _ProfileCoachWrap({
    required this.items,
  });

  final List<_ProfileCoachBlock> items;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final visibleItems = items.where((item) => item.lines.isNotEmpty).toList();
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: visibleItems
          .map(
            (item) => Container(
              width: 260,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF343434) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF434343)
                      : const Color(0xFFD6DAE1),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item.title,
                    style: FluentTheme.of(context).typography.bodyStrong,
                  ),
                  const SizedBox(height: 8),
                  ...item.lines.take(3).map(
                        (line) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '• $line',
                            style: FluentTheme.of(context).typography.caption,
                          ),
                        ),
                      ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}

class _AnalysisArchivePanel extends StatelessWidget {
  const _AnalysisArchivePanel({
    required this.games,
    required this.currentGame,
    required this.onOpenGame,
    required this.totalGamesCount,
    required this.searchController,
    required this.archiveFilter,
    required this.onArchiveFilterChanged,
    required this.onSearchChanged,
  });

  final List<StoredGame> games;
  final StoredGame? currentGame;
  final ValueChanged<StoredGame> onOpenGame;
  final int totalGamesCount;
  final TextEditingController searchController;
  final _AnalysisArchiveFilter archiveFilter;
  final ValueChanged<_AnalysisArchiveFilter> onArchiveFilterChanged;
  final VoidCallback onSearchChanged;

  @override
  Widget build(BuildContext context) {
    final currentKey = currentGame == null
        ? null
        : '${currentGame!.id ?? '-'}|${currentGame!.title}|${currentGame!.createdAt?.toIso8601String() ?? '-'}';
    return _SectionCard(
      title: 'Analiz arsivi',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextBox(
            controller: searchController,
            placeholder: 'Oyuncu, acilis veya tarihe gore ara',
            onChanged: (_) => onSearchChanged(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _AnalysisArchiveFilter.values
                .map(
                  (filter) => _AnalysisArchiveFilterChip(
                    label: filter.label,
                    selected: archiveFilter == filter,
                    onTap: () => onArchiveFilterChanged(filter),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          const _AnalysisArchiveHeader(),
          const SizedBox(height: 6),
          SizedBox(
            height: 176,
            child: games.isEmpty
                ? const Center(
                    child: Text('Filtreye uyan analizli oyun bulunamadi.'),
                  )
                : ListView.separated(
                    physics: const ClampingScrollPhysics(),
                    itemCount: games.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final archiveGame = games[index];
                      final isCurrent =
                          '${archiveGame.id ?? '-'}|${archiveGame.title}|${archiveGame.createdAt?.toIso8601String() ?? '-'}' ==
                              currentKey;
                      return _AnalysisArchiveRow(
                        game: archiveGame,
                        isCurrent: isCurrent,
                        onOpen: () => onOpenGame(archiveGame),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _AnalysisArchiveHeader extends StatelessWidget {
  const _AnalysisArchiveHeader();

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final style = FluentTheme.of(context).typography.caption?.copyWith(
          color: isDark ? const Color(0xFF9F9F9F) : const Color(0xFF667085),
          fontWeight: FontWeight.w700,
        );
    return DefaultTextStyle(
      style: style ?? const TextStyle(),
      child: const Row(
        children: <Widget>[
          Expanded(flex: 4, child: Text('Oyun')),
          SizedBox(width: 12),
          Expanded(flex: 3, child: Text('Acilis')),
          SizedBox(width: 12),
          Expanded(flex: 2, child: Text('Durum')),
          SizedBox(width: 12),
          Expanded(flex: 2, child: Text('Tarih')),
          SizedBox(width: 12),
          SizedBox(width: 64, child: Text('Ac')),
        ],
      ),
    );
  }
}

class _AnalysisRightWorkspace extends StatefulWidget {
  const _AnalysisRightWorkspace({
    required this.searchController,
    required this.archiveFilter,
    required this.onArchiveFilterChanged,
    required this.onSearchChanged,
    required this.archiveView,
    required this.movesView,
    required this.summaryView,
    required this.chartView,
    required this.coachingView,
    required this.notationPaperView,
  });

  final TextEditingController searchController;
  final _AnalysisArchiveFilter archiveFilter;
  final ValueChanged<_AnalysisArchiveFilter> onArchiveFilterChanged;
  final VoidCallback onSearchChanged;
  final Widget archiveView;
  final Widget movesView;
  final Widget summaryView;
  final Widget chartView;
  final Widget coachingView;
  final Widget notationPaperView;

  @override
  State<_AnalysisRightWorkspace> createState() =>
      _AnalysisRightWorkspaceState();
}

class _AnalysisRightWorkspaceState extends State<_AnalysisRightWorkspace> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF404040) : const Color(0xFFD6DAE1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              _TopTabButton(
                label: 'Hamleler',
                selected: _tabIndex == 0,
                onTap: () => setState(() => _tabIndex = 0),
              ),
              const SizedBox(width: 8),
              _TopTabButton(
                label: 'Rapor',
                selected: _tabIndex == 1,
                onTap: () => setState(() => _tabIndex = 1),
              ),
              const SizedBox(width: 8),
              _TopTabButton(
                label: 'Antrenor',
                selected: _tabIndex == 2,
                onTap: () => setState(() => _tabIndex = 2),
              ),
              const SizedBox(width: 8),
              _TopTabButton(
                label: 'Grafik',
                selected: _tabIndex == 3,
                onTap: () => setState(() => _tabIndex = 3),
              ),
              const SizedBox(width: 8),
              _TopTabButton(
                label: 'Arsiv',
                selected: _tabIndex == 4,
                onTap: () => setState(() => _tabIndex = 4),
              ),
              const SizedBox(width: 8),
              _TopTabButton(
                label: 'Notasyon Kagidi',
                selected: _tabIndex == 5,
                onTap: () => setState(() => _tabIndex = 5),
              ),
            ],
          ),
          if (_tabIndex == 4) ...<Widget>[
            const SizedBox(height: 12),
            TextBox(
              controller: widget.searchController,
              placeholder: 'Oyuncu, acilis veya tarihe gore ara',
              onChanged: (_) => widget.onSearchChanged(),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _AnalysisArchiveFilter.values
                  .map(
                    (filter) => _AnalysisArchiveFilterChip(
                      label: filter.label,
                      selected: widget.archiveFilter == filter,
                      onTap: () => widget.onArchiveFilterChanged(filter),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
          ] else
            const SizedBox(height: 12),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: <Widget>[
                widget.movesView,
                widget.summaryView,
                widget.coachingView,
                widget.chartView,
                widget.archiveView,
                widget.notationPaperView,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopTabButton extends StatelessWidget {
  const _TopTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return Button(
      onPressed: onTap,
      style: ButtonStyle(
        padding: WidgetStateProperty.all(
          const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
        backgroundColor: WidgetStatePropertyAll(
          selected
              ? (isDark ? const Color(0xFF353535) : const Color(0xFFD9F5F1))
              : Colors.transparent,
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(0),
            side: BorderSide(
              color: selected
                  ? const Color(0xFF3FC9BC)
                  : (isDark
                      ? const Color(0xFF505050)
                      : const Color(0xFFD6DAE1)),
            ),
          ),
        ),
      ),
      child: Text(
        label,
        style: FluentTheme.of(context).typography.body?.copyWith(
              color: selected
                  ? (isDark ? const Color(0xFFF3FFFD) : const Color(0xFF0D7F74))
                  : (isDark
                      ? const Color(0xFFD0D0D0)
                      : const Color(0xFF344054)),
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
      ),
    );
  }
}

class _AnalysisArchiveFilterChip extends StatelessWidget {
  const _AnalysisArchiveFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return Button(
      onPressed: onTap,
      style: ButtonStyle(
        padding: WidgetStateProperty.all(
          const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        backgroundColor: WidgetStatePropertyAll(
          selected
              ? (isDark ? const Color(0xFF213836) : const Color(0xFFD9F5F1))
              : (isDark ? const Color(0xFF343434) : const Color(0xFFF7F9FC)),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: selected
                  ? const Color(0xFF3FC9BC)
                  : (isDark
                      ? const Color(0xFF4A4A4A)
                      : const Color(0xFFD6DAE1)),
            ),
          ),
        ),
      ),
      child: Text(
        label,
        style: FluentTheme.of(context).typography.caption?.copyWith(
              color: selected
                  ? const Color(0xFF3FC9BC)
                  : (isDark ? null : const Color(0xFF475467)),
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
      ),
    );
  }
}

class _DetailSurfaceCard extends StatelessWidget {
  const _DetailSurfaceCard({
    required this.child,
    this.fillChild = false,
    this.title,
  });

  final String? title;
  final Widget child;
  final bool fillChild;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2F2F2F) : const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF434343) : const Color(0xFFD6DAE1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (title != null) ...<Widget>[
            Text(
              title!,
              style: FluentTheme.of(context).typography.bodyStrong?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF101828),
                  ),
            ),
            const SizedBox(height: 10),
            Container(
              height: 1,
              color: isDark ? const Color(0xFF434343) : const Color(0xFFD6DAE1),
            ),
            const SizedBox(height: 12),
          ],
          if (fillChild) Expanded(child: child) else child,
        ],
      ),
    );
  }
}

class _AnalysisArchiveRow extends StatelessWidget {
  const _AnalysisArchiveRow({
    required this.game,
    required this.isCurrent,
    required this.onOpen,
  });

  final StoredGame game;
  final bool isCurrent;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final dateLabel = game.createdAt == null
        ? '-'
        : '${game.createdAt!.day.toString().padLeft(2, '0')}.${game.createdAt!.month.toString().padLeft(2, '0')}.${game.createdAt!.year}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isCurrent
            ? (isDark ? const Color(0xFF213836) : const Color(0xFFD9F5F1))
            : (isDark ? const Color(0xFF343434) : const Color(0xFFF7F9FC)),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isCurrent
              ? const Color(0xFF3FC9BC)
              : (isDark ? const Color(0xFF434343) : const Color(0xFFD6DAE1)),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 4,
            child: Text(
              game.localizedTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              game.opening?.localizedDisplayName ?? 'Acilis bilinmiyor',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text(
              isCurrent ? 'Acik' : 'Hazir',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FluentTheme.of(context).typography.caption?.copyWith(
                    color: isCurrent
                        ? const Color(0xFF3FC9BC)
                        : (isDark
                            ? const Color(0xFFD0D0D0)
                            : const Color(0xFF475467)),
                  ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text(
              dateLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 64,
            child: Button(
              onPressed: onOpen,
              child: const Text('Ac'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
    this.fillChild = false,
  });

  final String title;
  final Widget child;
  final bool fillChild;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return _AnimatedReveal(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFFFFFFF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? const Color(0xFF404040) : const Color(0xFFD6DAE1),
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x1A000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 16,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: FluentTheme.of(context).accentColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Text(
                    title,
                    style:
                        FluentTheme.of(context).typography.bodyStrong?.copyWith(
                              letterSpacing: 0.3,
                            ),
                  ),
                ],
              ),
            ),
            Divider(
              style: DividerThemeData(
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF404040)
                      : const Color(0xFFD6DAE1),
                ),
              ),
            ),
            const SizedBox(height: 14),
            fillChild ? Expanded(child: child) : child,
          ],
        ),
      ),
    );
  }
}

class _EvalBadge extends StatelessWidget {
  const _EvalBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: FluentTheme.of(context).accentColor,
        borderRadius: BorderRadius.circular(999),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: FluentTheme.of(context).accentColor.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: animation, child: child),
          ),
          child: Text(
            label,
            key: ValueKey<String>(label),
            style: TextStyle(
              fontSize: 16,
              color: FluentTheme.of(context).scaffoldBackgroundColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class VariationTreeWidget extends StatelessWidget {
  const VariationTreeWidget({
    super.key,
    required this.variations,
    required this.currentPath,
    required this.onNodeTap,
    required this.basePath,
  });

  final List<VariationNode> variations;
  final List<ParsedMove> currentPath;
  final void Function(List<ParsedMove>, int) onNodeTap;
  final List<ParsedMove> basePath;

  bool _isPathSelected(List<ParsedMove> path) {
    if (path.length > currentPath.length) return false;
    for (int i = 0; i < path.length; i++) {
      if (path[i].uci != currentPath[i].uci) return false;
    }
    return true;
  }

  Widget _buildNodeChip(
      BuildContext context, VariationNode node, List<ParsedMove> path) {
    final isSelected =
        _isPathSelected(path) && currentPath.length == path.length;
    final isInPath = _isPathSelected(path);

    final moveStr =
        '${node.move.whiteMove ? "${node.move.ply ~/ 2 + 1}." : ""} ${node.move.san}';

    return GestureDetector(
      onTap: () => onNodeTap(path, path.length),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: isSelected
              ? FluentTheme.of(context).accentColor.withValues(alpha: 0.3)
              : (isInPath ? const Color(0xFF383838) : Colors.transparent),
          borderRadius: BorderRadius.circular(4),
          border: isSelected
              ? Border.all(color: FluentTheme.of(context).accentColor)
              : Border.all(color: Colors.transparent),
        ),
        child: Text(
          moveStr.trim(),
          style: TextStyle(
            fontSize: 13,
            fontWeight: isInPath ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? const Color(0xFFE4E4E4) : null,
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTreeInline(BuildContext context, List<VariationNode> nodes,
      List<ParsedMove> pathSoFar) {
    if (nodes.isEmpty) return [];

    final widgets = <Widget>[];

    // İlk nod (Ana yol devamı)
    final mainNode = nodes[0];
    final mainPath = [...pathSoFar, mainNode.move];
    widgets.add(_buildNodeChip(context, mainNode, mainPath));

    if (mainNode.variations.isNotEmpty) {
      widgets.addAll(_buildTreeInline(context, mainNode.variations, mainPath));
    }

    // İkinci ve sonraki nodlar (Alt Varyasyonlar) -> Parantez içi
    for (int i = 1; i < nodes.length; i++) {
      final varNode = nodes[i];
      final varPath = [...pathSoFar, varNode.move];

      widgets.add(const Padding(
        padding: EdgeInsets.symmetric(horizontal: 2.0, vertical: 2.0),
        child: Text(' (',
            style: TextStyle(fontWeight: FontWeight.w500, color: Colors.grey)),
      ));

      widgets.add(_buildNodeChip(context, varNode, varPath));
      if (varNode.variations.isNotEmpty) {
        // Varyasyonun varyasyonları varsa devam et
        widgets.addAll(_buildTreeInline(context, varNode.variations, varPath));
      }

      widgets.add(const Padding(
        padding: EdgeInsets.symmetric(horizontal: 2.0, vertical: 2.0),
        child: Text(') ',
            style: TextStyle(fontWeight: FontWeight.w500, color: Colors.grey)),
      ));
    }

    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    if (variations.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(left: 12.0, top: 2.0, bottom: 4.0),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: _buildTreeInline(context, variations, basePath),
      ),
    );
  }
}
