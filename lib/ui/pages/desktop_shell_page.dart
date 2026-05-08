import 'dart:io';
import 'dart:math' as math;

import 'package:dartchess/dartchess.dart'
    show Chess, NormalMove, PieceKind, Position, Setup, Side;
import 'package:file_picker/file_picker.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:chesscoach/application/controllers/analysis_controller.dart';
import 'package:chesscoach/application/controllers/device_sync_controller.dart';
import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/engine/stockfish_locator.dart';
import 'package:chesscoach/domain/services/training_theme_service.dart';
import 'package:chesscoach/ui/board_piece_assets.dart';
import 'package:chesscoach/ui/notation_utils.dart';
import 'package:chesscoach/ui/pages/analysis_page.dart';

enum _ShellSection {
  dashboard,
  analysis,
  coach,
  puzzles,
  library,
  settings,
  profile,
}

enum _DesktopGameSearchField { all, white, black, opening, eco, tournament }
enum _DesktopQuickDateFilter { last7Days, last30Days, thisMonth, clear }

class _ManualGameStartRequest {
  const _ManualGameStartRequest({
    required this.whitePlayer,
    required this.blackPlayer,
    required this.initialFen,
  });

  final String whitePlayer;
  final String blackPlayer;
  final String initialFen;
}

const String _kBlackToMoveStartFen =
    'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 1';

class DesktopShellPage extends ConsumerStatefulWidget {
  const DesktopShellPage({super.key});

  @override
  ConsumerState<DesktopShellPage> createState() => _DesktopShellPageState();
}

class _DesktopShellPageState extends ConsumerState<DesktopShellPage> {
  _ShellSection _section = _ShellSection.dashboard;

  AnalysisController get _controller => ref.read(analysisProvider.notifier);

  Future<void> _applyThemeMode(ThemeMode mode) async {
    ref.read(themeModeProvider.notifier).state = mode;
    await ref.read(appDatabaseProvider).setThemeModePreference(mode.name);
  }

  @override
  Widget build(BuildContext context) {
    final analysisState = ref.watch(analysisProvider);
    final activeProfile = ref.watch(authProvider).valueOrNull;
    final recentGames = ref.watch(recentGamesProvider);
    final progressSnapshot = ref.watch(progressSnapshotProvider);
    final selectedPeriod = ref.watch(selectedProgressPeriodProvider);
    final stockfishLocation = StockfishLocator.locate();
    final theme = FluentTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final shellBackground =
        isDark ? const Color(0xFF202020) : const Color(0xFFF2F4F7);
    final shellSurface =
        isDark ? const Color(0xFF242424) : const Color(0xFFFFFFFF);
    final shellBorder =
        isDark ? const Color(0xFF353535) : const Color(0xFFD6DAE1);
    final headerBackground =
        isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF8FAFC);

    return LayoutBuilder(
      builder: (context, shellConstraints) {
        final isCompactHeader = shellConstraints.maxWidth < 1120;

        return ScaffoldPage(
          padding: EdgeInsets.zero,
          content: DecoratedBox(
            decoration: BoxDecoration(
              color: shellBackground,
            ),
            child: Column(
              children: [
                _buildShellHeader(
                  context,
                  activeProfile: activeProfile,
                  stockfishReady: stockfishLocation.exists,
                  analysisState: analysisState,
                  compact: isCompactHeader,
                  backgroundColor: headerBackground,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: shellSurface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: shellBorder),
                        boxShadow: [
                          BoxShadow(
                            color: isDark
                                ? const Color(0x14000000)
                                : const Color(0x100B1220),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeOutCubic,
                          child: _buildWorkspaceBody(
                            recentGames: recentGames,
                            progressSnapshot: progressSnapshot,
                            selectedPeriod: selectedPeriod,
                            stockfishReady: stockfishLocation.exists,
                            analysisState: analysisState,
                            stockfishLocation: stockfishLocation,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildShellHeader(
    BuildContext context, {
    AppProfile? activeProfile,
    required bool stockfishReady,
    required AnalysisState analysisState,
    required Color backgroundColor,
    bool compact = false,
  }) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final navItems = [
      (
        section: _ShellSection.dashboard,
        label: 'Masa',
        icon: FluentIcons.view_dashboard,
      ),
      (
        section: _ShellSection.analysis,
        label: 'Coklu Analiz',
        icon: FluentIcons.timeline_delivery,
      ),
      (
        section: _ShellSection.coach,
        label: 'Antrenor',
        icon: FluentIcons.chat,
      ),
      (
        section: _ShellSection.library,
        label: 'Oyunlar',
        icon: FluentIcons.library,
      ),
      (
        section: _ShellSection.puzzles,
        label: 'Puzzle',
        icon: FluentIcons.lightbulb,
      ),
      (
        section: _ShellSection.settings,
        label: 'Ayar',
        icon: FluentIcons.settings,
      ),
    ];

    final actionButtons = [
      _buildHeaderAction(
        context,
        icon: FluentIcons.settings,
        label: stockfishReady ? 'Ayarlar' : 'Motor/Ayar',
        onPressed: () async {
          setState(() => _section = _ShellSection.settings);
        },
      ),
      if (activeProfile != null)
        _buildHeaderAction(
          context,
          icon: FluentIcons.contact,
          label: activeProfile.displayName,
          onPressed: () async {
            setState(() => _section = _ShellSection.profile);
          },
        ),
      if (activeProfile == null)
        _buildHeaderAction(
          context,
          icon: FluentIcons.contact,
          label: 'Profil',
          onPressed: () async {
            setState(() => _section = _ShellSection.profile);
          },
        ),
    ];

    final navigationButtons = <Widget>[
      for (final item in navItems) ...[
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: _ShellNavButton(
            label: item.label,
            icon: item.icon,
            selected: _section == item.section,
            onPressed: () => setState(() => _section = item.section),
          ),
        ),
        if (item.section == _ShellSection.analysis)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _buildDetailedAnalysisButton(
              context,
              compact: compact,
              analysisState: analysisState,
              stockfishReady: stockfishReady,
            ),
          ),
      ],
    ];

    return Container(
      height: compact ? 136 : 82,
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(
          bottom: BorderSide(
            color: isDark ? const Color(0xFF2D2D2D) : const Color(0xFFD6DAE1),
          ),
        ),
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildBrand(context),
                    const Spacer(),
                  ],
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: navigationButtons),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: actionButtons,
                ),
              ],
            )
          : Row(
              children: [
                _buildBrand(context),
                const SizedBox(width: 24),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: navigationButtons),
                  ),
                ),
                const SizedBox(width: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: actionButtons,
                ),
              ],
            ),
    );
  }

  Widget _buildBrand(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF223836) : const Color(0xFFD9F5F1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? const Color(0xFF31514D) : const Color(0xFF9FDCD5),
            ),
          ),
          child: Icon(
            FluentIcons.game,
            color: isDark ? const Color(0xFF55D6CA) : const Color(0xFF0D7F74),
            size: 18,
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ChessCoach',
              style: FluentTheme.of(context).typography.subtitle?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
            ),
            Text(
              'Desktop Training Workspace',
              style: FluentTheme.of(context).typography.caption,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDetailedAnalysisButton(
    BuildContext context, {
    required bool compact,
    required bool stockfishReady,
    required AnalysisState analysisState,
  }) {
    final isAnalyzing = analysisState.isAnalyzing;
    final progressPercent = analysisState.analysisProgressPercent;
    return FilledButton(
      onPressed: isAnalyzing
          ? _stopAnalysis
          : stockfishReady
              ? _openAnalysis
              : null,
      style: ButtonStyle(
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(
            horizontal: compact ? 14 : 16,
            vertical: 10,
          ),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return const Color(0xFF3C4A49);
          }
          return const Color(0xFF3FC9BC);
        }),
        foregroundColor: const WidgetStatePropertyAll(Color(0xFF0E1F1D)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: animation, child: child),
        ),
        child: Row(
          key: ValueKey<String>(
            '${isAnalyzing}_${progressPercent ?? 0}',
          ),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isAnalyzing)
              const SizedBox(
                width: 12,
                height: 12,
                child: ProgressRing(strokeWidth: 2),
              )
            else
              const Icon(FluentIcons.open_in_new_window, size: 14),
            const SizedBox(width: 8),
            Text(
              isAnalyzing
                  ? 'Durdur %${analysisState.overallAnalysisProgressPercent ?? progressPercent ?? 0}'
                  : 'Detayli Analiz',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Future<void> Function() onPressed,
  }) {
    final theme = FluentTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Button(
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
        backgroundColor: WidgetStatePropertyAll(
          isDark ? const Color(0xFF262626) : const Color(0xFFFFFFFF),
        ),
        foregroundColor: WidgetStatePropertyAll(
          isDark ? const Color(0xFFE8E8E8) : const Color(0xFF1B2430),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: isDark ? const Color(0xFF343434) : const Color(0xFFD6DAE1),
            ),
          ),
        ),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 8),
          Text(label),
        ],
      ),
    );
  }

  Widget _buildWorkspaceBody({
    required AsyncValue<List<StoredGame>> recentGames,
    required AsyncValue<ProgressSnapshot?> progressSnapshot,
    required ProgressPeriod selectedPeriod,
    required bool stockfishReady,
    required AnalysisState analysisState,
    required StockfishLocation stockfishLocation,
  }) {
    return switch (_section) {
      _ShellSection.dashboard => _DashboardWorkspace(
          key: const ValueKey('dashboard'),
          recentGames: recentGames,
          progressSnapshot: progressSnapshot,
          selectedPeriod: selectedPeriod,
          stockfishReady: stockfishReady,
          analysisState: analysisState,
          onOpenAnalysis: _openAnalysis,
          onOpenDetailedGame: _openStoredGameInDetail,
        ),
      _ShellSection.analysis => _AnalysisWorkspace(
          key: const ValueKey('analysis'),
          analysisState: analysisState,
          recentGames: recentGames,
          onAnalyze: _analyzeCurrentGame,
          onOpenAnalysis: _openAnalysis,
          onOpenGame: _openStoredGame,
          onImportGames: _pickPgn,
        ),
      _ShellSection.coach => _CoachWorkspace(
          key: const ValueKey('coach'),
          analysisState: analysisState,
        ),
      _ShellSection.puzzles => _PuzzleWorkspace(
          key: const ValueKey('puzzles'),
          onOpenGame: _openStoredGame,
        ),
      _ShellSection.library => _LibraryWorkspace(
          key: const ValueKey('library'),
          recentGames: recentGames,
          analysisState: analysisState,
          importMessage: analysisState.importMessage,
          importDebugInfo: analysisState.importDebugInfo,
          errorMessage: analysisState.error,
          onDismissImportMessage: _controller.dismissImportMessage,
          onImportGames: _pickPgn,
          onCleanupDuplicateGames: _cleanupDuplicateGames,
          onRepairGameTextEncoding: _repairGameTextEncoding,
          onImportLichess: _importLichessGames,
          onImportChessCom: _importChessComGames,
          onSmartCloudSync: ({
            required String lichessUsername,
            required String chessComUsername,
            required int lichessMaxGames,
            required int chessComMaxGames,
          }) {
            return _controller.runSmartCloudSync(
              lichessUsername: lichessUsername,
              chessComUsername: chessComUsername,
              lichessMaxGames: lichessMaxGames,
              chessComMaxGames: chessComMaxGames,
            );
          },
          onOpenGame: _openStoredGame,
          onCreateManualGame: _startManualGame,
          onAnalyzeGames: _analyzeStoredGames,
          onStopAnalysis: _stopAnalysis,
        ),
      _ShellSection.settings => _SettingsWorkspace(
          key: const ValueKey('settings'),
          stockfishLocation: stockfishLocation,
          themeMode: ref.watch(themeModeProvider),
          loadCloudEvalToken: ref.watch(appDatabaseProvider).cloudEvalToken,
          saveCloudEvalToken: ref.watch(appDatabaseProvider).setCloudEvalToken,
          onEngineUpdated: () {
            ref.invalidate(chessEngineProvider);
            ref.invalidate(analysisProvider);
            setState(() {});
          },
          onThemeChanged: (mode) {
            _applyThemeMode(mode);
          },
        ),
      _ShellSection.profile => _ProfileWorkspace(
          key: const ValueKey('profile'),
          profile: ref.watch(authProvider).valueOrNull,
        ),
    };
  }

  Future<void> _pickPgn() async {
    await _controller.pickAndImportPgn();
    if (!mounted) return;
    final currentState = ref.read(analysisProvider);
    setState(() => _section = _ShellSection.library);
    if (currentState.importMessage != null &&
        currentState.importMessage!.trim().isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return ContentDialog(
            title: const Text('Ice aktarma tamamlandi'),
            content: Text(currentState.importMessage!),
            actions: <Widget>[
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Tamam'),
              ),
            ],
          );
        },
      );
    } else if (currentState.error != null &&
        currentState.error!.trim().isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return ContentDialog(
            title: const Text('Ice aktarma hatasi'),
            content: Text(currentState.error!),
            actions: <Widget>[
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Tamam'),
              ),
            ],
          );
        },
      );
    }
  }

  Future<void> _cleanupDuplicateGames() async {
    final removedCount = await _controller.cleanupDuplicateGames();
    if (!mounted) return;
    setState(() => _section = _ShellSection.library);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return ContentDialog(
          title: const Text('Tekrar oyun temizligi'),
          content: Text(
            removedCount == 0
                ? 'Ayni oyun bulunamadi.'
                : '$removedCount tekrar oyun silindi.',
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Tamam'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _repairGameTextEncoding() async {
    final repairedCount = await _controller.repairGameTextEncoding();
    if (!mounted) return;
    setState(() => _section = _ShellSection.library);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return ContentDialog(
          title: const Text('Karakter duzeltmesi'),
          content: Text(
            repairedCount == 0
                ? 'Karakter sorunu bulunan oyun bulunamadi.'
                : '$repairedCount oyundaki metin duzeltildi.',
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Tamam'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _analyzeCurrentGame() async {
    await _controller.analyzeCurrentGame();
    if (!mounted) return;
    setState(() => _section = _ShellSection.analysis);
  }

  Future<void> _stopAnalysis() async {
    await _controller.stopActiveAnalysis();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _openAnalysis() async {
    await Navigator.of(context).push(
      FluentPageRoute<void>(builder: (_) => const AnalysisPage()),
    );
  }

  Future<void> _openStoredGame(StoredGame game) async {
    await _controller.loadGame(game);
    if (!mounted) return;
    setState(() => _section = _ShellSection.analysis);
  }

  Future<void> _openStoredGameInDetail(StoredGame game) async {
    await _controller.loadGame(game);
    if (!mounted) return;
    await Navigator.of(context).push(
      FluentPageRoute<void>(builder: (_) => const AnalysisPage()),
    );
  }

  Future<void> _startManualGame() async {
    final request = await _showManualGameStartDialog();
    if (request == null) {
      return;
    }
    await _controller.startManualGame(
      whitePlayer: request.whitePlayer,
      blackPlayer: request.blackPlayer,
      initialFen: request.initialFen,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      FluentPageRoute<void>(builder: (_) => const AnalysisPage()),
    );
  }

  Future<_ManualGameStartRequest?> _showManualGameStartDialog() async {
    final whiteController = TextEditingController(text: 'Beyaz');
    final blackController = TextEditingController(text: 'Siyah');
    final fenController = TextEditingController();
    final result = await showDialog<_ManualGameStartRequest>(
      context: context,
      builder: (dialogContext) {
        return ContentDialog(
          title: const Text('Tahtada oyna'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Button(
                      child: const Text('Beyaz oynar'),
                      onPressed: () => fenController.text = kStartFen,
                    ),
                    Button(
                      child: const Text('Siyah oynar'),
                      onPressed: () =>
                          fenController.text = _kBlackToMoveStartFen,
                    ),
                    Button(
                      child: const Text('FEN temizle'),
                      onPressed: () => fenController.clear(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextBox(
                  controller: whiteController,
                  placeholder: 'Beyaz oyuncu',
                ),
                const SizedBox(height: 8),
                TextBox(
                  controller: blackController,
                  placeholder: 'Siyah oyuncu',
                ),
                const SizedBox(height: 8),
                TextBox(
                  controller: fenController,
                  placeholder: 'Baslangic FEN (bos ise normal dizilis)',
                ),
              ],
            ),
          ),
          actions: [
            Button(
              child: const Text('Iptal'),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            FilledButton(
              child: const Text('Baslat'),
              onPressed: () {
                final initialFen =
                    _normalizeManualFenOrDefault(fenController.text);
                Navigator.of(dialogContext).pop(
                  _ManualGameStartRequest(
                    whitePlayer: whiteController.text.trim().isEmpty
                        ? 'Beyaz'
                        : whiteController.text.trim(),
                    blackPlayer: blackController.text.trim().isEmpty
                        ? 'Siyah'
                        : blackController.text.trim(),
                    initialFen: initialFen,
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
    fenController.dispose();
    return result;
  }

  String _normalizeManualFenOrDefault(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return kStartFen;
    }
    try {
      Setup.parseFen(trimmed);
      return trimmed;
    } catch (_) {
      return kStartFen;
    }
  }

  Future<void> _analyzeStoredGames(
    List<StoredGame> games, {
    required int depth,
    required int multiPv,
    required bool onlyUnanalyzed,
    required bool protectSystem,
  }) async {
    await _controller.primeBatchSession(
      games,
      onlyUnanalyzed: onlyUnanalyzed,
    );
    if (!mounted) return;
    setState(() => _section = _ShellSection.analysis);
    await _controller.analyzeGames(
      games,
      depth: depth,
      multiPv: multiPv,
      onlyUnanalyzed: onlyUnanalyzed,
      protectSystem: protectSystem,
    );
    if (!mounted) return;
    setState(() => _section = _ShellSection.analysis);
  }

  Future<int> _importLichessGames(
    String username,
    int maxGames, {
    DateTime? fromDate,
    DateTime? toDate,
    bool ratedOnly = false,
    Set<String> timeClasses = const <String>{},
  }) {
    return _controller.importLichessGames(
      username: username,
      maxGames: maxGames,
      fromDate: fromDate,
      toDate: toDate,
      ratedOnly: ratedOnly,
      timeClasses: timeClasses,
    );
  }

  Future<int> _importChessComGames(
    String username,
    int maxGames, {
    DateTime? fromDate,
    DateTime? toDate,
    bool ratedOnly = false,
    Set<String> timeClasses = const <String>{},
  }) {
    return _controller.importChessComGames(
      username: username,
      maxGames: maxGames,
      fromDate: fromDate,
      toDate: toDate,
      ratedOnly: ratedOnly,
      timeClasses: timeClasses,
    );
  }
}

class _ShellNavButton extends StatelessWidget {
  const _ShellNavButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = const Color(0xFF3FC9BC);
    return Button(
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
        backgroundColor: WidgetStatePropertyAll(
          selected
              ? (isDark ? const Color(0xFF213836) : const Color(0xFFD9F5F1))
              : const Color(0x00000000),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: selected
                  ? (isDark ? const Color(0xFF31514D) : const Color(0xFF9FDCD5))
                  : Colors.transparent,
            ),
          ),
        ),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: selected
                ? (isDark ? accent : const Color(0xFF0D7F74))
                : (isDark ? const Color(0xFFC9C9C9) : const Color(0xFF5A6472)),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: FluentTheme.of(context).typography.body?.copyWith(
                  color: selected
                      ? (isDark ? accent : const Color(0xFF0D7F74))
                      : (isDark
                          ? const Color(0xFFE2E2E2)
                          : const Color(0xFF2A3441)),
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
          ),
        ],
      ),
    );
  }
}

enum _DashboardTab { progress, opening, plan, report, games }

class _DashboardWorkspace extends ConsumerStatefulWidget {
  const _DashboardWorkspace({
    super.key,
    required this.recentGames,
    required this.progressSnapshot,
    required this.selectedPeriod,
    required this.stockfishReady,
    required this.analysisState,
    required this.onOpenAnalysis,
    required this.onOpenDetailedGame,
  });

  final AsyncValue<List<StoredGame>> recentGames;
  final AsyncValue<ProgressSnapshot?> progressSnapshot;
  final ProgressPeriod selectedPeriod;
  final bool stockfishReady;
  final AnalysisState analysisState;
  final Future<void> Function() onOpenAnalysis;
  final Future<void> Function(StoredGame game) onOpenDetailedGame;

  @override
  ConsumerState<_DashboardWorkspace> createState() =>
      _DashboardWorkspaceState();
}

class _DashboardWorkspaceState extends ConsumerState<_DashboardWorkspace> {
  _DashboardTab _activeTab = _DashboardTab.progress;

  @override
  Widget build(BuildContext context) {
    final openingProfileSnapshot = ref.watch(openingProfileSnapshotProvider);
    final weeklyTrainingPlan = ref.watch(weeklyTrainingPlanProvider);
    final puzzleFocusSnapshot = ref.watch(puzzleFocusSnapshotProvider);
    final weeklyReportSnapshot = ref.watch(weeklyReportSnapshotProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 1120;

              final overviewRail = _buildDashboardOverviewRail(
                context,
                openingProfileSnapshot: openingProfileSnapshot,
                progressSnapshot: widget.progressSnapshot,
              );
              final tabPanel = _buildDashboardTabPanel(
                context,
                openingProfileSnapshot: openingProfileSnapshot,
                weeklyTrainingPlan: weeklyTrainingPlan,
                puzzleFocusSnapshot: puzzleFocusSnapshot,
                weeklyReportSnapshot: weeklyReportSnapshot,
              );

              if (isWide) {
                return Row(
                  children: <Widget>[
                    Expanded(
                      flex: 3,
                      child: overviewRail,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 5,
                      child: tabPanel,
                    ),
                  ],
                );
              }

              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  children: <Widget>[
                    SizedBox(height: 300, child: overviewRail),
                    const SizedBox(height: 12),
                    SizedBox(height: 520, child: tabPanel),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDashboardOverviewRail(
    BuildContext context, {
    required AsyncValue<OpeningProfileSnapshot?> openingProfileSnapshot,
    required AsyncValue<ProgressSnapshot?> progressSnapshot,
  }) {
    final currentGame =
        widget.analysisState.game?.localizedTitle ?? 'Oyun secilmedi';
    final moveStep = _formatMoveStepValue(widget.analysisState.currentPly);
    final openingHeadline = openingProfileSnapshot.valueOrNull?.headline ??
        'Acilis raporu ilk analizlerden sonra dolacak.';
    final progressHeadline = progressSnapshot.valueOrNull?.headline ??
        'Gelisim verisi ilk analizden sonra olusacak.';

    return Column(
      children: <Widget>[
        Expanded(
          flex: 2,
          child: _PanelCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _DesktopInsightPill(
                      label: 'Motor',
                      value: widget.stockfishReady ? 'Hazir' : 'Eksik',
                    ),
                    _DesktopInsightPill(
                      label: 'Analiz',
                      value: widget.analysisState.isAnalyzing
                          ? 'Calisiyor'
                          : 'Beklemede',
                    ),
                    _DesktopInsightPill(
                      label: 'Hamle',
                      value: moveStep,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  currentGame,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FluentTheme.of(context).typography.subtitle?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  progressHeadline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FluentTheme.of(context).typography.caption,
                ),
                const SizedBox(height: 4),
                Text(
                  openingHeadline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FluentTheme.of(context).typography.caption,
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: widget.onOpenAnalysis,
                    child: const Text('Detayli Analizi Ac'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          flex: 3,
          child: _buildRecentGamesCard(),
        ),
      ],
    );
  }

  Widget _buildDashboardTabPanel(
    BuildContext context, {
    required AsyncValue<OpeningProfileSnapshot?> openingProfileSnapshot,
    required AsyncValue<WeeklyTrainingPlan?> weeklyTrainingPlan,
    required AsyncValue<PuzzleFocusSnapshot?> puzzleFocusSnapshot,
    required AsyncValue<WeeklyReportSnapshot?> weeklyReportSnapshot,
  }) {
    Widget content;
    switch (_activeTab) {
      case _DashboardTab.progress:
        content = _buildProgressCard(context);
      case _DashboardTab.opening:
        content = _buildOpeningCard(context, openingProfileSnapshot);
      case _DashboardTab.plan:
        content = _buildTrainingPlanCard(
          context,
          weeklyTrainingPlan,
          puzzleFocusSnapshot,
        );
      case _DashboardTab.report:
        content = _buildWeeklyReportCard(context, weeklyReportSnapshot);
      case _DashboardTab.games:
        content = _buildRecentGamesCard();
    }

    return _PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _buildDashboardTabButton(_DashboardTab.progress, 'Gelisim'),
              _buildDashboardTabButton(_DashboardTab.opening, 'Acilis'),
              _buildDashboardTabButton(_DashboardTab.plan, 'Plan'),
              _buildDashboardTabButton(_DashboardTab.report, 'Rapor'),
              _buildDashboardTabButton(_DashboardTab.games, 'Oyunlar'),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(child: content),
        ],
      ),
    );
  }

  Widget _buildDashboardTabButton(_DashboardTab tab, String label) {
    final selected = _activeTab == tab;
    return ToggleButton(
      checked: selected,
      onChanged: (_) => setState(() => _activeTab = tab),
      child: Text(label),
    );
  }

  Widget _buildProgressCard(BuildContext context) {
    final lichessProgress = ref.watch(lichessProgressSnapshotProvider);
    return _PanelCard(
      title: 'Gelisim penceresi',
      child: widget.progressSnapshot.when(
        data: (snapshot) {
          if (snapshot == null) {
            return const Center(
              child: Text(
                'Henuz ilerleme verisi yok. Ilk analizden sonra bu panel dolacak.',
              ),
            );
          }
          return ListView(
            physics: const ClampingScrollPhysics(),
            children: <Widget>[
              Text(
                snapshot.headline,
                style: FluentTheme.of(context).typography.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 14),
              _SummaryLine(
                label: 'Pencere',
                value: snapshot.periodLabel,
              ),
              _SummaryLine(
                label: 'Analizli oyun',
                value: '${snapshot.analyzedGames}',
              ),
              _SummaryLine(
                label: 'Ort. CPL',
                value: snapshot.averageCentipawnLoss.toStringAsFixed(0),
              ),
              _SummaryLine(
                label: 'Agir hata',
                value: '%${snapshot.blunderRate.toStringAsFixed(1)}',
              ),
              const SizedBox(height: 12),
              lichessProgress.when(
                data: (remote) {
                  if (remote == null || remote.series.isEmpty) {
                    return const Text(
                      'Lichess grafigi icin Oyunlar > Bulut ice aktarma ile bir Lichess kullanici adi kaydedin.',
                    );
                  }
                  final dominant = remote.series.first;
                  final trend = dominant.delta30d >= 0
                      ? '+${dominant.delta30d}'
                      : '${dominant.delta30d}';
                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color:
                          FluentTheme.of(context).brightness == Brightness.dark
                              ? const Color(0xFF313131)
                              : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: FluentTheme.of(context).brightness ==
                                Brightness.dark
                            ? const Color(0xFF404040)
                            : const Color(0xFFD6DAE1),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Lichess ${remote.username}',
                          style: FluentTheme.of(context)
                              .typography
                              .bodyStrong
                              ?.copyWith(color: const Color(0xFF3FC9BC)),
                        ),
                        const SizedBox(height: 6),
                        Text(remote.headline),
                        const SizedBox(height: 6),
                        Text(
                          '${dominant.label}: ${dominant.latestRating}  •  30g: $trend  •  Oyun: ${dominant.games}',
                        ),
                      ],
                    ),
                  );
                },
                loading: () => const ProgressRing(strokeWidth: 2),
                error: (error, _) => Text(error.toString()),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ProgressPeriod.values
                    .map(
                      (period) => Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: ToggleButton(
                          checked: widget.selectedPeriod == period,
                          onChanged: (_) => ref
                              .read(selectedProgressPeriodProvider.notifier)
                              .state = period,
                          child: Text(period.label),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          );
        },
        error: (error, _) => Center(child: Text(error.toString())),
        loading: () => const Center(child: ProgressRing()),
      ),
    );
  }

  Widget _buildTrainingPlanCard(
    BuildContext context,
    AsyncValue<WeeklyTrainingPlan?> planValue,
    AsyncValue<PuzzleFocusSnapshot?> puzzleFocusValue,
  ) {
    return _PanelCard(
      title: 'Haftalik calisma plani',
      child: planValue.when(
        data: (plan) {
          if (plan == null) {
            return const Center(
              child: Text(
                'Plan olusturmak icin ilerleme ve acilis verisi bekleniyor.',
              ),
            );
          }

          return ListView(
            physics: const ClampingScrollPhysics(),
            children: <Widget>[
              Text(
                plan.headline,
                style: FluentTheme.of(context).typography.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _DesktopInsightPill(
                    label: 'Odak',
                    value: plan.primaryFocus,
                  ),
                  _DesktopInsightPill(
                    label: 'Sure',
                    value: '${plan.totalMinutes} dk',
                  ),
                  _DesktopInsightPill(
                    label: 'Seans',
                    value: '${plan.sessions.length}',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...plan.sessions.take(3).map(
                    (session) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: FluentTheme.of(context).brightness ==
                                Brightness.dark
                            ? const Color(0xFF383838)
                            : const Color(0xFFF7F9FC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: FluentTheme.of(context).brightness ==
                                  Brightness.dark
                              ? const Color(0xFF3A3A3A)
                              : const Color(0xFFD6DAE1),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  [
                                    if (!RegExp(r'^Oturum\\s+\\d+$',
                                            caseSensitive: false)
                                        .hasMatch(session.title))
                                      session.title,
                                    session.focus,
                                  ].join('  •  '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FluentTheme.of(context)
                                      .typography
                                      .bodyStrong
                                      ?.copyWith(
                                        color: const Color(0xFF3FC9BC),
                                      ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  session.drill,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FluentTheme.of(context)
                                      .typography
                                      .caption,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${session.durationMinutes} dk',
                            style:
                                FluentTheme.of(context).typography.bodyStrong,
                          ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 6),
              puzzleFocusValue.when(
                data: (snapshot) {
                  if (snapshot == null || snapshot.items.isEmpty) {
                    return const SizedBox.shrink();
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        snapshot.headline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: FluentTheme.of(context).typography.caption,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: snapshot.items
                            .take(3)
                            .map(
                              (item) => Container(
                                constraints:
                                    const BoxConstraints(minWidth: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: FluentTheme.of(context).brightness ==
                                          Brightness.dark
                                      ? const Color(0xFF343434)
                                      : const Color(0xFFF7F9FC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: FluentTheme.of(context).brightness ==
                                            Brightness.dark
                                        ? const Color(0xFF3A3A3A)
                                        : const Color(0xFFD6DAE1),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${item.title} - ${item.sampleMove}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: FluentTheme.of(context)
                                          .typography
                                          .bodyStrong,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.drill,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: FluentTheme.of(context)
                                          .typography
                                          .caption,
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  );
                },
                error: (_, __) => const SizedBox.shrink(),
                loading: () => const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: ProgressRing(strokeWidth: 2),
                ),
              ),
            ],
          );
        },
        error: (error, _) => Center(child: Text(error.toString())),
        loading: () => const Center(child: ProgressRing()),
      ),
    );
  }

  Widget _buildOpeningCard(
    BuildContext context,
    AsyncValue<OpeningProfileSnapshot?> snapshotValue,
  ) {
    return _PanelCard(
      title: 'Acilis zekasi',
      child: snapshotValue.when(
        data: (snapshot) {
          if (snapshot == null) {
            return const Center(
              child: Text(
                'Acilis profili icin henuz yeterli analiz yok. Birkac analizden sonra repertuar karti dolacak.',
              ),
            );
          }

          final weakest = snapshot.weakestOpening;
          final topOpenings = snapshot.topOpenings.take(4).toList();
          final recommendations = snapshot.recommendations.take(3).toList();

          return ListView(
            physics: const ClampingScrollPhysics(),
            children: <Widget>[
              Text(
                snapshot.headline,
                style: FluentTheme.of(context).typography.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _DesktopInsightPill(
                    label: 'Pencere',
                    value: snapshot.period.label,
                  ),
                  _DesktopInsightPill(
                    label: 'Acilis',
                    value: '${snapshot.distinctOpenings}',
                  ),
                  _DesktopInsightPill(
                    label: 'Analizli oyun',
                    value: '${snapshot.analyzedGames}',
                  ),
                ],
              ),
              if (weakest != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: FluentTheme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF383838)
                        : const Color(0xFFF7F9FC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color:
                          FluentTheme.of(context).brightness == Brightness.dark
                              ? const Color(0xFF3A3A3A)
                              : const Color(0xFFD6DAE1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Zayif cizgi: ${weakest.eco} ${weakest.openingName}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: FluentTheme.of(context)
                            .typography
                            .bodyStrong
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Kayip ${weakest.averageCentipawnLoss.toStringAsFixed(0)} • Agir hata %{(weakest.blunderRate * 100).toStringAsFixed(1)}',
                        style: FluentTheme.of(context).typography.caption,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              ...topOpenings.map(
                (entry) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: FluentTheme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF383838)
                        : const Color(0xFFF7F9FC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color:
                          FluentTheme.of(context).brightness == Brightness.dark
                              ? const Color(0xFF3A3A3A)
                              : const Color(0xFFD6DAE1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${entry.eco} ${entry.openingName}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  FluentTheme.of(context).typography.bodyStrong,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${entry.gamesCount} oyun • Kayip ${entry.averageCentipawnLoss.toStringAsFixed(0)}',
                              style: FluentTheme.of(context).typography.caption,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '%${(entry.blunderRate * 100).toStringAsFixed(0)}',
                        style: FluentTheme.of(context)
                            .typography
                            .bodyStrong
                            ?.copyWith(
                              color: const Color(0xFFE0A060),
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              if (recommendations.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: recommendations
                      .map(
                        (item) => Container(
                          constraints: const BoxConstraints(minWidth: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: FluentTheme.of(context).brightness ==
                                    Brightness.dark
                                ? const Color(0xFF343434)
                                : const Color(0xFFF7F9FC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: FluentTheme.of(context).brightness ==
                                      Brightness.dark
                                  ? const Color(0xFF3A3A3A)
                                  : const Color(0xFFD6DAE1),
                            ),
                          ),
                          child: Text(
                            item,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: FluentTheme.of(context).typography.caption,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          );
        },
        error: (error, _) => Center(child: Text(error.toString())),
        loading: () => const Center(child: ProgressRing()),
      ),
    );
  }

  Widget _buildWeeklyReportCard(
    BuildContext context,
    AsyncValue<WeeklyReportSnapshot?> snapshotValue,
  ) {
    return _PanelCard(
      title: 'Haftalik rapor',
      child: snapshotValue.when(
        data: (snapshot) {
          if (snapshot == null) {
            return const Center(
              child: Text(
                'Rapor icin yeterli veri yok. Birkac analizden sonra haftalik ozet burada gorunecek.',
              ),
            );
          }

          return ListView(
            physics: const ClampingScrollPhysics(),
            children: [
              Text(
                snapshot.headline,
                style: FluentTheme.of(context).typography.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _DesktopInsightPill(label: 'Baslik', value: snapshot.title),
                  if (snapshot.focusAreas.isNotEmpty)
                    _DesktopInsightPill(
                      label: 'Odak',
                      value: '${snapshot.focusAreas.length}',
                    ),
                  if (snapshot.summaryPoints.isNotEmpty)
                    _DesktopInsightPill(
                      label: 'Ozet',
                      value: '${snapshot.summaryPoints.length}',
                    ),
                ],
              ),
              if (snapshot.summaryPoints.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: snapshot.summaryPoints
                      .take(4)
                      .map(
                        (item) => Container(
                          constraints: const BoxConstraints(minWidth: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: FluentTheme.of(context).brightness ==
                                    Brightness.dark
                                ? const Color(0xFF343434)
                                : const Color(0xFFF7F9FC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: FluentTheme.of(context).brightness ==
                                      Brightness.dark
                                  ? const Color(0xFF3A3A3A)
                                  : const Color(0xFFD6DAE1),
                            ),
                          ),
                          child: Text(
                            item,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
              if (snapshot.focusAreas.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: snapshot.focusAreas
                      .take(4)
                      .map(
                        (item) => Container(
                          constraints: const BoxConstraints(minWidth: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF343434),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF3A3A3A)),
                          ),
                          child: Text(
                            item,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: FluentTheme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF343434)
                      : const Color(0xFFF7F9FC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: FluentTheme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF3A3A3A)
                        : const Color(0xFFD6DAE1),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(FluentIcons.forward, size: 14),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        snapshot.nextStep,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: FluentTheme.of(context)
                            .typography
                            .caption
                            ?.copyWith(
                              color: FluentTheme.of(context).brightness ==
                                      Brightness.dark
                                  ? const Color(0xFFD9D9D9)
                                  : const Color(0xFF475467),
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        error: (error, _) => Center(child: Text(error.toString())),
        loading: () => const Center(child: ProgressRing()),
      ),
    );
  }

  Widget _buildRecentGamesCard() {
    return _PanelCard(
      title: 'Son oyunlar',
      child: widget.recentGames.when(
        data: (games) {
          if (games.isEmpty) {
            return const Center(
              child: Text('Kutuphane bos. Ilk oyunu yukleyelim.'),
            );
          }
          return ListView.separated(
            physics: const ClampingScrollPhysics(),
            itemCount: games.length.clamp(0, 10),
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final game = games[index];
              final analyzed = game.summary != null;
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: FluentTheme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF383838)
                      : const Color(0xFFF7F9FC),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: FluentTheme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF3A3A3A)
                        : const Color(0xFFD6DAE1),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      analyzed ? FluentIcons.check_mark : FluentIcons.clock,
                      size: 14,
                      color: analyzed
                          ? FluentTheme.of(context).accentColor
                          : FluentTheme.of(context).inactiveColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            game.localizedTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                FluentTheme.of(context).typography.bodyStrong,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            game.opening?.localizedDisplayName ??
                                'Acılış tespit edilmedi',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FluentTheme.of(context).typography.caption,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 64,
                      child: Button(
                        onPressed: () => widget.onOpenDetailedGame(game),
                        child: const Text('Ac'),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
        error: (error, _) => Center(child: Text(error.toString())),
        loading: () => const Center(child: ProgressRing()),
      ),
    );
  }
}

class _CoachWorkspace extends ConsumerStatefulWidget {
  const _CoachWorkspace({
    super.key,
    required this.analysisState,
  });

  final AnalysisState analysisState;

  @override
  ConsumerState<_CoachWorkspace> createState() => _CoachWorkspaceState();
}

class _CoachWorkspaceState extends ConsumerState<_CoachWorkspace> {
  final TextEditingController _messageController = TextEditingController();
  final List<_ChatMessage> _messages = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _ensureWelcomeMessage());
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _ensureWelcomeMessage() {
    if (_messages.isNotEmpty) {
      return;
    }

    final progress = ref.read(progressSnapshotProvider).valueOrNull;
    final opening = ref.read(openingProfileSnapshotProvider).valueOrNull;
    final trainingPlan = ref.read(weeklyTrainingPlanProvider).valueOrNull;
    final puzzleFocus = ref.read(puzzleFocusSnapshotProvider).valueOrNull;
    final profileCoach = ref.read(profileCoachSnapshotProvider).valueOrNull;
    final reply = ref.read(coachChatServiceProvider).buildWelcome(
          analysisState: widget.analysisState,
          progress: progress,
          opening: opening,
          trainingPlan: trainingPlan,
          puzzleFocus: puzzleFocus,
          profileCoach: profileCoach,
        );

    if (!mounted) {
      return;
    }

    setState(() {
      _messages.add(_ChatMessage.assistant(reply));
    });
  }

  void _sendMessage(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return;
    }

    final progress = ref.read(progressSnapshotProvider).valueOrNull;
    final opening = ref.read(openingProfileSnapshotProvider).valueOrNull;
    final trainingPlan = ref.read(weeklyTrainingPlanProvider).valueOrNull;
    final puzzleFocus = ref.read(puzzleFocusSnapshotProvider).valueOrNull;
    final profileCoach = ref.read(profileCoachSnapshotProvider).valueOrNull;
    final reply = ref.read(coachChatServiceProvider).respond(
          query: trimmed,
          analysisState: widget.analysisState,
          progress: progress,
          opening: opening,
          trainingPlan: trainingPlan,
          puzzleFocus: puzzleFocus,
          profileCoach: profileCoach,
        );

    setState(() {
      _messages.add(_ChatMessage.user(trimmed));
      _messages.add(_ChatMessage.assistant(reply));
      _messageController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressSnapshotProvider);
    final opening = ref.watch(openingProfileSnapshotProvider);
    final trainingPlan = ref.watch(weeklyTrainingPlanProvider);
    final puzzleFocus = ref.watch(puzzleFocusSnapshotProvider);
    final profileCoach = ref.watch(profileCoachSnapshotProvider);
    final latestReply = _messages.isEmpty ? null : _messages.last;
    final suggestionPrompts =
        latestReply?.reply?.followUpPrompts ?? const <String>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _WorkspaceHeader(
          title: 'Antrenor sohbeti',
          subtitle:
              'Analiz, gelisim ve antrenman verisini tek sohbette toplayan masaustu antrenor paneli.',
        ),
        const SizedBox(height: 14),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 1180;

              final chatPanel = _buildChatPanel(context, suggestionPrompts);
              final contextPanel = _buildCoachContextPanel(
                context,
                progress: progress,
                opening: opening,
                trainingPlan: trainingPlan,
                puzzleFocus: puzzleFocus,
                profileCoach: profileCoach,
              );

              if (isWide) {
                return Row(
                  children: [
                    Expanded(flex: 5, child: chatPanel),
                    const SizedBox(width: 12),
                    Expanded(flex: 3, child: contextPanel),
                  ],
                );
              }

              return Column(
                children: [
                  Expanded(flex: 5, child: chatPanel),
                  const SizedBox(height: 12),
                  Expanded(flex: 3, child: contextPanel),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildChatPanel(BuildContext context, List<String> suggestionPrompts) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return _PanelCard(
      title: 'Konusma',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _messages.isEmpty
                ? const Center(child: ProgressRing())
                : ListView.separated(
                    physics: const ClampingScrollPhysics(),
                    itemCount: _messages.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      final isUser = message.role == _ChatRole.user;
                      return Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 640),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isUser
                                ? (isDark
                                    ? const Color(0xFF213836)
                                    : const Color(0xFFD9F5F1))
                                : (isDark
                                    ? const Color(0xFF343434)
                                    : const Color(0xFFF7F9FC)),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isUser
                                  ? const Color(0xFF3FC9BC)
                                  : (isDark
                                      ? const Color(0xFF3A3A3A)
                                      : const Color(0xFFD6DAE1)),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isUser ? 'Siz' : 'Antrenor',
                                style: FluentTheme.of(context)
                                    .typography
                                    .bodyStrong
                                    ?.copyWith(
                                      color: isUser
                                          ? const Color(0xFF3FC9BC)
                                          : (isDark
                                              ? null
                                              : const Color(0xFF344054)),
                                    ),
                              ),
                              const SizedBox(height: 6),
                              Text(_humanizeMoveText(message.text)),
                              if (message.reply?.supportingPoints.isNotEmpty ??
                                  false) ...[
                                const SizedBox(height: 10),
                                ...message.reply!.supportingPoints.map(
                                  (item) => Padding(
                                    padding: const EdgeInsets.only(bottom: 5),
                                    child: Text('• ${_humanizeMoveText(item)}'),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (suggestionPrompts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Hazir sorular',
              style: FluentTheme.of(context).typography.bodyStrong,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: suggestionPrompts
                  .map(
                    (prompt) => Button(
                      onPressed: () => _sendMessage(prompt),
                      child: Text(prompt),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextBox(
                  controller: _messageController,
                  minLines: 2,
                  maxLines: 4,
                  placeholder:
                      'Antrenore bir soru sorun. Ornek: Bu hafta neye calismaliyim?',
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: () => _sendMessage(_messageController.text),
                child: const Text('Gonder'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCoachContextPanel(
    BuildContext context, {
    required AsyncValue<ProgressSnapshot?> progress,
    required AsyncValue<OpeningProfileSnapshot?> opening,
    required AsyncValue<WeeklyTrainingPlan?> trainingPlan,
    required AsyncValue<PuzzleFocusSnapshot?> puzzleFocus,
    required AsyncValue<ProfileCoachSnapshot?> profileCoach,
  }) {
    final quickContext = <Widget>[
      _buildAsyncContextLine(
        context,
        title: 'Profil antrenoru',
        body: _humanizeMoveText(
          profileCoach.valueOrNull?.headline ??
              'Tüm analizli oyunlardan profil raporu bekleniyor.',
        ),
      ),
      _buildAsyncContextLine(
        context,
        title: 'Gecerli oyun',
        body: widget.analysisState.game?.localizedTitle ?? 'Acik oyun yok',
      ),
      _buildAsyncContextLine(
        context,
        title: 'Son ozet',
        body: _humanizeMoveText(
          widget.analysisState.summary?.summary ??
              'Bu oyun icin antrenor ozeti henuz hazir degil.',
        ),
      ),
      _buildAsyncContextLine(
        context,
        title: 'Ilerleme',
        body: progress.valueOrNull?.headline ?? 'Ilerleme verisi bekleniyor.',
      ),
      _buildAsyncContextLine(
        context,
        title: 'Acilis',
        body: opening.valueOrNull?.headline ?? 'Acilis profili bekleniyor.',
      ),
      _buildAsyncContextLine(
        context,
        title: 'Plan',
        body: trainingPlan.valueOrNull?.headline ?? 'Haftalik plan bekleniyor.',
      ),
      _buildAsyncContextLine(
        context,
        title: 'Puzzle',
        body: puzzleFocus.valueOrNull?.headline ?? 'Puzzle odagi bekleniyor.',
      ),
      if (profileCoach.valueOrNull?.recurringMistakes.isNotEmpty ?? false)
        _buildAsyncContextLine(
          context,
          title: 'Tekrarlayan hata',
          body: _humanizeMoveText(
            profileCoach.valueOrNull!.recurringMistakes.first,
          ),
        ),
      if (profileCoach.valueOrNull?.openingAdvice.isNotEmpty ?? false)
        _buildAsyncContextLine(
          context,
          title: 'Acilis tavsiyesi',
          body:
              _humanizeMoveText(profileCoach.valueOrNull!.openingAdvice.first),
        ),
    ];

    return _PanelCard(
      title: 'Baglam panosu',
      child: ListView.separated(
        physics: const ClampingScrollPhysics(),
        itemCount: quickContext.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) => quickContext[index],
      ),
    );
  }

  Widget _buildAsyncContextLine(
    BuildContext context, {
    required String title,
    required String body,
  }) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF343434) : const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF3A3A3A) : const Color(0xFFD6DAE1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: FluentTheme.of(context).typography.bodyStrong,
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: FluentTheme.of(context).typography.caption,
          ),
        ],
      ),
    );
  }
}

enum _ChatRole { user, assistant }

class _ChatMessage {
  const _ChatMessage({
    required this.role,
    required this.text,
    this.reply,
  });

  factory _ChatMessage.user(String text) {
    return _ChatMessage(role: _ChatRole.user, text: text);
  }

  factory _ChatMessage.assistant(CoachChatReply reply) {
    return _ChatMessage(
      role: _ChatRole.assistant,
      text: reply.answer,
      reply: reply,
    );
  }

  final _ChatRole role;
  final String text;
  final CoachChatReply? reply;
}

class _PuzzleWorkspace extends ConsumerStatefulWidget {
  const _PuzzleWorkspace({
    super.key,
    required this.onOpenGame,
  });

  final Future<void> Function(StoredGame game) onOpenGame;

  @override
  ConsumerState<_PuzzleWorkspace> createState() => _PuzzleWorkspaceState();
}

class _PuzzleWorkspaceState extends ConsumerState<_PuzzleWorkspace> {
  static int _lastSourceTabIndex = 0;

  int _selectedIndex = 0;
  int _sourceTabIndex = _lastSourceTabIndex;
  int _detailTabIndex = 0;
  bool _revealed = false;
  bool _boardFlipped = false;
  String? _feedback;
  String? _selectedSquare;
  Set<String> _legalTargets = <String>{};
  String? _attemptFen;
  String? _attemptMove;
  bool? _attemptCorrect;

  @override
  void dispose() {
    super.dispose();
  }

  void _selectPuzzle(int index) {
    setState(() {
      _selectedIndex = index;
      _detailTabIndex = 0;
      _resetAttemptState();
    });
  }

  void _selectSourceTab(int index) {
    setState(() {
      _sourceTabIndex = index;
      _lastSourceTabIndex = index;
      _selectedIndex = 0;
      _detailTabIndex = 0;
      _resetAttemptState();
    });
  }

  void _resetAttemptState() {
    _revealed = false;
    _feedback = null;
    _selectedSquare = null;
    _legalTargets = <String>{};
    _attemptFen = null;
    _attemptMove = null;
    _attemptCorrect = null;
  }

  void _handleSquareTap(PuzzleExercise exercise, String square) {
    if (_revealed || _attemptCorrect != null) {
      return;
    }

    final position = Chess.fromSetup(Setup.parseFen(exercise.fen));
    final pieces = _pieceMapForFen(exercise.fen);
    final selectedPiece = pieces[square];
    final sideToMove = position.turn;
    final ownsSelectedPiece = selectedPiece != null &&
        ((sideToMove == Side.white && _isWhitePiece(selectedPiece.kind)) ||
            (sideToMove == Side.black && !_isWhitePiece(selectedPiece.kind)));

    if (_selectedSquare == null) {
      if (!ownsSelectedPiece) {
        return;
      }
      _activatePuzzlePiece(position, square);
      return;
    }

    if (square == _selectedSquare) {
      setState(() {
        _selectedSquare = null;
        _legalTargets = <String>{};
      });
      return;
    }

    if (_legalTargets.contains(square)) {
      _commitPuzzleMove(position, exercise, _selectedSquare!, square);
      return;
    }

    if (ownsSelectedPiece) {
      _activatePuzzlePiece(position, square);
    }
  }

  void _activatePuzzlePiece(Position position, String square) {
    final targets = _legalTargetsFor(position, square);
    if (targets.isEmpty) {
      return;
    }
    setState(() {
      _selectedSquare = square;
      _legalTargets = targets;
    });
  }

  void _handlePieceDragStart(PuzzleExercise exercise, String square) {
    if (_revealed || _attemptCorrect != null) {
      return;
    }
    final position = Chess.fromSetup(Setup.parseFen(exercise.fen));
    final pieces = _pieceMapForFen(exercise.fen);
    final piece = pieces[square];
    if (piece == null) {
      return;
    }
    final ownsSelectedPiece =
        (position.turn == Side.white && _isWhitePiece(piece.kind)) ||
            (position.turn == Side.black && !_isWhitePiece(piece.kind));
    if (!ownsSelectedPiece) {
      return;
    }
    _activatePuzzlePiece(position, square);
  }

  void _handlePieceDrop(
    PuzzleExercise exercise,
    String fromSquare,
    String toSquare,
  ) {
    if (_revealed || _attemptCorrect != null) {
      return;
    }
    final position = Chess.fromSetup(Setup.parseFen(exercise.fen));
    _commitPuzzleMove(position, exercise, fromSquare, toSquare);
  }

  void _commitPuzzleMove(
    Position position,
    PuzzleExercise exercise,
    String fromSquare,
    String toSquare,
  ) {
    final move = _resolveMove(position, fromSquare, toSquare);
    if (move == null) {
      return;
    }
    final (nextPosition, _) = position.makeSan(move);
    final attemptedMove = move.uci;
    final isCorrect = _matchesExpectedPuzzleMove(
      exercise: exercise,
      attemptedMove: attemptedMove,
      attemptedFen: nextPosition.fen,
    );

    setState(() {
      _attemptFen = nextPosition.fen;
      _attemptMove = attemptedMove;
      _attemptCorrect = isCorrect;
      _selectedSquare = null;
      _legalTargets = <String>{};
      _detailTabIndex = 0;
      _feedback = isCorrect
          ? 'Dogru. En iyi hamle tahtada uygulandi.'
          : 'Bu hamle oynanabilir ama en guclu devam bu degil. Tahtada sonucunu gorebilirsiniz.';
    });

    _recordPuzzleResult(isCorrect);
    if (isCorrect) {
      _scheduleNextPuzzleAdvance();
    }
  }

  Future<void> _recordPuzzleResult(bool success) async {
    final database = ref.read(appDatabaseProvider);
    final updated = await database.applyPuzzleScoreResult(success: success);
    if (updated != null && mounted) {
      await ref.read(authProvider.notifier).refreshCurrentProfile();
    }
  }

  void _scheduleNextPuzzleAdvance() {
    final count = _activePuzzleCount();
    if (count <= 1) {
      return;
    }
    final nextIndex = (_selectedIndex + 1) % count;
    Future<void>.delayed(const Duration(milliseconds: 1300), () {
      if (!mounted) {
        return;
      }
      if (_attemptCorrect != true) {
        return;
      }
      _goToPuzzleIndex(nextIndex);
    });
  }

  void _goToNextPuzzle() {
    final count = _activePuzzleCount();
    if (count <= 1) {
      setState(_resetAttemptState);
      return;
    }
    _goToPuzzleIndex((_selectedIndex + 1) % count);
  }

  int _activePuzzleCount() {
    final personal = ref.read(puzzleWorkspaceSnapshotProvider).valueOrNull;
    final gm = ref.read(gmPuzzleWorkspaceSnapshotProvider).valueOrNull;
    final activeSnapshot = _sourceTabIndex == 0 ? personal : gm;
    return activeSnapshot?.exercises.length ?? 0;
  }

  void _goToPuzzleIndex(int nextIndex) {
    setState(() {
      _selectedIndex = nextIndex;
      _detailTabIndex = 0;
      _resetAttemptState();
    });
  }

  bool _matchesExpectedPuzzleMove({
    required PuzzleExercise exercise,
    required String attemptedMove,
    required String attemptedFen,
  }) {
    final normalizedAttempt = attemptedMove.trim().toLowerCase();
    final normalizedExpected = exercise.expectedMove.trim().toLowerCase();
    if (normalizedAttempt == normalizedExpected) {
      return true;
    }

    final shortAttempt =
        normalizedAttempt.length >= 4 ? normalizedAttempt.substring(0, 4) : '';
    final shortExpected = normalizedExpected.length >= 4
        ? normalizedExpected.substring(0, 4)
        : '';
    if (shortAttempt.isNotEmpty && shortAttempt == shortExpected) {
      return true;
    }

    final expectedFen = _applyMoveToFen(exercise.fen, exercise.expectedMove);
    return _normalizeFenPosition(expectedFen) ==
        _normalizeFenPosition(attemptedFen);
  }

  String _normalizeFenPosition(String fen) {
    final parts = fen.split(' ');
    if (parts.length < 4) {
      return fen.trim().toLowerCase();
    }
    return '${parts[0]} ${parts[1]} ${parts[2]} ${parts[3]}'
        .trim()
        .toLowerCase();
  }

  Map<String, _WorkspaceBoardPiece> _pieceMapForFen(String fen) {
    final map = <String, _WorkspaceBoardPiece>{};
    for (final piece in _parseWorkspaceBoardPieces(fen.split(' ').first)) {
      map[_boardSquareLabel(piece.file, piece.rank)] = piece;
    }
    return map;
  }

  bool _isWhitePiece(PieceKind kind) {
    return switch (kind) {
      PieceKind.whitePawn ||
      PieceKind.whiteKnight ||
      PieceKind.whiteBishop ||
      PieceKind.whiteRook ||
      PieceKind.whiteQueen ||
      PieceKind.whiteKing =>
        true,
      _ => false,
    };
  }

  Set<String> _legalTargetsFor(Position position, String fromSquare) {
    final targets = <String>{};
    for (var rank = 8; rank >= 1; rank--) {
      for (var fileCode = 97; fileCode <= 104; fileCode++) {
        final toSquare = '${String.fromCharCode(fileCode)}$rank';
        final move = _resolveMove(position, fromSquare, toSquare);
        if (move != null) {
          targets.add(toSquare);
        }
      }
    }
    return targets;
  }

  NormalMove? _resolveMove(
    Position position,
    String fromSquare,
    String toSquare,
  ) {
    final promotionSuffixes = _needsPromotion(fromSquare, toSquare)
        ? <String>['q', 'n', 'r', 'b']
        : <String>[''];

    for (final suffix in promotionSuffixes) {
      final candidate = NormalMove.fromUci('$fromSquare$toSquare$suffix');
      if (position.isLegal(candidate)) {
        return candidate;
      }
    }
    return null;
  }

  bool _needsPromotion(String fromSquare, String toSquare) {
    return (fromSquare.endsWith('7') && toSquare.endsWith('8')) ||
        (fromSquare.endsWith('2') && toSquare.endsWith('1'));
  }

  String _applyMoveToFen(String fen, String uci) {
    try {
      final position = Chess.fromSetup(Setup.parseFen(fen));
      final move = NormalMove.fromUci(uci);
      final (nextPosition, _) = position.makeSan(move);
      return nextPosition.fen;
    } catch (_) {
      return fen;
    }
  }

  (String, String)? _uciSquares(String uci) {
    if (uci.length < 4) {
      return null;
    }
    return (uci.substring(0, 2), uci.substring(2, 4));
  }

  @override
  Widget build(BuildContext context) {
    final puzzleSnapshot = ref.watch(puzzleWorkspaceSnapshotProvider);
    final gmPuzzleSnapshot = ref.watch(gmPuzzleWorkspaceSnapshotProvider);
    final activeSnapshotValue =
        _sourceTabIndex == 0 ? puzzleSnapshot : gmPuzzleSnapshot;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Button(
              onPressed: () => _selectSourceTab(0),
              style: ButtonStyle(
                backgroundColor: WidgetStatePropertyAll(
                  _sourceTabIndex == 0
                      ? FluentTheme.of(context).accentColor
                      : null,
                ),
              ),
              child: const Text('Kisisel Puzzlelar'),
            ),
            const SizedBox(width: 10),
            Button(
              onPressed: () => _selectSourceTab(1),
              style: ButtonStyle(
                backgroundColor: WidgetStatePropertyAll(
                  _sourceTabIndex == 1
                      ? FluentTheme.of(context).accentColor
                      : null,
                ),
              ),
              child: const Text('GM Puzzlelari'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: activeSnapshotValue.when(
            data: (snapshot) {
              if (snapshot == null || snapshot.exercises.isEmpty) {
                return _PanelCard(
                  title: _sourceTabIndex == 0
                      ? 'Puzzle seansi'
                      : 'GM puzzle havuzu',
                  child: Center(
                    child: Text(
                      _sourceTabIndex == 0
                          ? 'Puzzle ekranini doldurmak icin once analizli oyun birikmesi gerekiyor.'
                          : 'GM puzzle havuzu su an doldurulamadi. Agi kontrol edip tekrar deneyin.',
                    ),
                  ),
                );
              }

              final safeIndex =
                  _selectedIndex.clamp(0, snapshot.exercises.length - 1);
              if (safeIndex != _selectedIndex) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    _selectPuzzle(safeIndex);
                  }
                });
              }
              final selected = snapshot.exercises[safeIndex];

              return LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 1180;
                  final isMedium = constraints.maxWidth >= 900;

                  final boardPanel = _buildPuzzleBoardPanel(context, selected);
                  final rightPanel = _buildPuzzleRightWorkspace(
                      context, snapshot, selected, safeIndex);

                  if (isWide) {
                    return Row(
                      children: [
                        Expanded(flex: 4, child: boardPanel),
                        const SizedBox(width: 12),
                        Expanded(flex: 5, child: rightPanel),
                      ],
                    );
                  }

                  if (isMedium) {
                    return Column(
                      children: [
                        SizedBox(height: 360, child: boardPanel),
                        const SizedBox(height: 12),
                        Expanded(child: rightPanel),
                      ],
                    );
                  }

                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: Column(
                      children: [
                        SizedBox(height: 380, child: boardPanel),
                        const SizedBox(height: 12),
                        SizedBox(height: 760, child: rightPanel),
                      ],
                    ),
                  );
                },
              );
            },
            error: (error, _) => Center(child: Text(error.toString())),
            loading: () => const Center(child: ProgressRing()),
          ),
        ),
      ],
    );
  }

  Widget _buildPuzzleBoardPanel(BuildContext context, PuzzleExercise exercise) {
    final resolvedFen = _revealed
        ? _applyMoveToFen(exercise.fen, exercise.expectedMove)
        : _attemptFen ?? exercise.fen;
    final boardFen = resolvedFen.split(' ').first;
    final moveAccent = _revealed
        ? const Color(0xFF3FC9BC)
        : _attemptCorrect == null
            ? null
            : _attemptCorrect!
                ? const Color(0xFF58B96E)
                : const Color(0xFFEF5350);
    final moveSquares = _revealed
        ? _uciSquares(exercise.expectedMove)
        : _attemptMove == null
            ? null
            : _uciSquares(_attemptMove!);
    final sideToMove = _sideToMoveLabel(exercise.fen);
    final whitePlayer = exercise.sourceGame.headers['White'] ?? 'Beyaz oyuncu';
    final blackPlayer = exercise.sourceGame.headers['Black'] ?? 'Siyah oyuncu';

    return _PanelCard(
      title: 'Beyaz: $whitePlayer  •  Siyah: $blackPlayer',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final boardSize = math.min(constraints.maxWidth, 430.0);
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _PuzzleBoardPreview(
                      size: boardSize,
                      fen: boardFen,
                      sourceFen: exercise.fen,
                      flipped: _boardFlipped,
                      onToggleOrientation: () =>
                          setState(() => _boardFlipped = !_boardFlipped),
                      selectedSquare: _selectedSquare,
                      targetSquares: _legalTargets,
                      moveFromSquare: moveSquares?.$1,
                      moveToSquare: moveSquares?.$2,
                      moveAccent: moveAccent,
                      draggableEnabled: !_revealed && _attemptCorrect == null,
                      onSquareTap: (square) =>
                          _handleSquareTap(exercise, square),
                      onPieceDragStart: (square) =>
                          _handlePieceDragStart(exercise, square),
                      onPieceDrop: (from, to) =>
                          _handlePieceDrop(exercise, from, to),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Button(
              onPressed: () => setState(() => _boardFlipped = !_boardFlipped),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(FluentIcons.switch_widget, size: 14),
                  const SizedBox(width: 8),
                  Text(_boardFlipped ? 'Normal gorunum' : 'Tahtayi dondur'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _DesktopInsightPill(
                label: 'Oyun',
                value: exercise.sourceGame.localizedTitle,
              ),
              _DesktopInsightPill(
                label: 'Sira',
                value: sideToMove,
              ),
              _DesktopInsightPill(
                label: 'Hamle',
                value: exercise.sourceMoveLabel,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _attemptCorrect == null
                ? 'Bir tas secin veya surukleyin; sonra hedef kareye birakin.'
                : _attemptCorrect!
                    ? 'Puzzle dogru cozuldu.'
                    : 'Bu hamle en iyi devam degil.',
            style: FluentTheme.of(context).typography.caption,
          ),
          if (_attemptCorrect != null) ...[
            const SizedBox(height: 8),
            _PuzzleOutcomeStrip(
              success: _attemptCorrect!,
              text: _attemptCorrect!
                  ? 'Dogru hamle bulundu'
                  : 'En iyi devam farkli',
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton(
                onPressed: (_attemptCorrect == null || _revealed)
                    ? null
                    : () {
                        setState(_resetAttemptState);
                      },
                child: const Text('Tekrar dene'),
              ),
              Button(
                onPressed: () {
                  setState(() {
                    _revealed = !_revealed;
                    if (_revealed) {
                      _selectedSquare = null;
                      _legalTargets = <String>{};
                      _feedback =
                          'Dogru hamle ve devam tahta uzerinde gosteriliyor.';
                    } else {
                      _feedback ??=
                          'Cozum gorunumu kapandi. Puzzle konumundan devam edebilirsiniz.';
                    }
                  });
                },
                child: Text(
                  _revealed ? 'Cozumu kapat' : 'Dogru hamleyi goster',
                ),
              ),
              Button(
                onPressed: () => widget.onOpenGame(exercise.sourceGame),
                child: const Text('Kaynak oyunu ac'),
              ),
              Button(
                onPressed: _goToNextPuzzle,
                child: const Text('Sonraki puzzle'),
              ),
            ],
          ),
          if (_feedback != null && _attemptCorrect == null) ...[
            const SizedBox(height: 8),
            Text(
              _feedback!,
              style: FluentTheme.of(context).typography.caption,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPuzzleRightWorkspace(
    BuildContext context,
    PuzzleWorkspaceSnapshot snapshot,
    PuzzleExercise exercise,
    int selectedIndex,
  ) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final surfaceColor =
        isDark ? const Color(0xFF2E2E2E) : const Color(0xFFF7F9FC);
    final softBorderColor =
        isDark ? const Color(0xFF3A3A3A) : const Color(0xFFD6DAE1);
    final eventName = exercise.sourceGame.headers['Event'] ?? '-';
    final result = exercise.sourceGame.result ?? '-';
    final openingName = exercise.sourceGame.opening?.localizedDisplayName ??
        'Acilis bilinmiyor';
    final sideToMove = _sideToMoveLabel(exercise.fen);
    final variationPreview = _formatPuzzleVariation(
      exercise.fen,
      exercise.principalVariation,
    );

    return _PanelCard(
      title: null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _PuzzleTopTabButton(
                label: 'Cozum',
                selected: _detailTabIndex == 0,
                onTap: () => setState(() => _detailTabIndex = 0),
              ),
              _PuzzleTopTabButton(
                label: 'Kaynak',
                selected: _detailTabIndex == 1,
                onTap: () => setState(() => _detailTabIndex = 1),
              ),
              _PuzzleTopTabButton(
                label: 'Varyant',
                selected: _detailTabIndex == 2,
                onTap: () => setState(() => _detailTabIndex = 2),
              ),
              _PuzzleTopTabButton(
                label: 'Liste',
                selected: _detailTabIndex == 3,
                onTap: () => setState(() => _detailTabIndex = 3),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _DesktopInsightPill(
                  label: 'Tema', value: _phaseLabel(exercise.phase)),
              _DesktopInsightPill(label: 'Sira', value: sideToMove),
              _DesktopInsightPill(
                  label: 'Kaynak', value: exercise.sourceMoveLabel),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: IndexedStack(
              index: _detailTabIndex,
              children: <Widget>[
                SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        exercise.title,
                        style: FluentTheme.of(context).typography.title,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$sideToMove oynar. ${exercise.prompt}',
                        style: FluentTheme.of(context)
                            .typography
                            .body
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: softBorderColor),
                        ),
                        child: Text(
                          exercise.note,
                          style: FluentTheme.of(context).typography.body,
                        ),
                      ),
                      if (_revealed) ...<Widget>[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF213836)
                                : const Color(0xFFE7F7F4),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF3FC9BC)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                FluentIcons.check_mark,
                                size: 14,
                                color: Color(0xFF3FC9BC),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'En iyi hamle: ${exercise.expectedMove}',
                                  style: FluentTheme.of(context)
                                      .typography
                                      .bodyStrong
                                      ?.copyWith(
                                        color: isDark
                                            ? const Color(0xFF3FC9BC)
                                            : const Color(0xFF0D8F84),
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _buildPuzzleInfoCard(
                        context,
                        title: 'Kaynak oyun',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              exercise.sourceGame.localizedTitle,
                              style:
                                  FluentTheme.of(context).typography.bodyStrong,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _DesktopInsightPill(
                                  label: 'Etkinlik',
                                  value: eventName,
                                ),
                                _DesktopInsightPill(
                                  label: 'Sonuc',
                                  value: result,
                                ),
                                _DesktopInsightPill(
                                  label: 'Acilis',
                                  value: openingName,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Button(
                        onPressed: () => widget.onOpenGame(exercise.sourceGame),
                        child: const Text('Kaynak oyunu ac'),
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildPuzzleInfoCard(
                        context,
                        title: 'Devam hamleleri',
                        child: Text(
                          variationPreview,
                          style: FluentTheme.of(context).typography.body,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: softBorderColor),
                        ),
                        child: Text(
                          'Varyant zinciri, GM oyunundaki en kuvvetli devam akisini hizli tekrar etmeniz icin burada tutuluyor.',
                          style: FluentTheme.of(context).typography.caption,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF242424)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: softBorderColor),
                  ),
                  padding: const EdgeInsets.all(8),
                  child: _buildPuzzleList(
                    context,
                    snapshot,
                    selectedIndex,
                    compact: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPuzzleList(
    BuildContext context,
    PuzzleWorkspaceSnapshot snapshot,
    int selectedIndex, {
    bool compact = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
            child: Text(
              '${snapshot.exercises.length} puzzle hazir. Istediginiz konumu listeden degistirin.',
              style: FluentTheme.of(context).typography.caption,
            ),
          ),
        ],
        Expanded(
          child: ListView.separated(
            itemCount: snapshot.exercises.length,
            itemBuilder: (context, index) {
              final exercise = snapshot.exercises[index];
              final selected = index == selectedIndex;
              return _buildPuzzleListRow(
                context,
                exercise: exercise,
                index: index,
                selected: selected,
                compact: compact,
              );
            },
            separatorBuilder: (_, __) => const SizedBox(height: 8),
          ),
        ),
      ],
    );
  }

  Widget _buildPuzzleListRow(
    BuildContext context, {
    required PuzzleExercise exercise,
    required int index,
    required bool selected,
    required bool compact,
  }) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final rowColor = selected
        ? (isDark ? const Color(0xFF183B3A) : const Color(0xFFE7F7F4))
        : (isDark ? const Color(0xFF2C2C2C) : const Color(0xFFF8FAFC));
    final outlineColor = selected
        ? const Color(0xFF3FC9BC)
        : (isDark ? const Color(0xFF3A3A3A) : const Color(0xFFD6DAE1));

    return GestureDetector(
      onTap: () => _selectPuzzle(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.all(compact ? 10 : 12),
        decoration: BoxDecoration(
          color: rowColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: outlineColor),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFF3FC9BC).withValues(alpha: 0.18)
                    : (isDark
                        ? const Color(0xFF353535)
                        : const Color(0xFFF0F3F8)),
                shape: BoxShape.circle,
              ),
              child: Text(
                '${index + 1}',
                style: FluentTheme.of(context).typography.caption?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: selected ? const Color(0xFF3FC9BC) : null,
                    ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    exercise.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        FluentTheme.of(context).typography.bodyStrong?.copyWith(
                              color: selected ? const Color(0xFF3FC9BC) : null,
                            ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    exercise.sourceGame.localizedTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FluentTheme.of(context).typography.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              exercise.sourceMoveLabel,
              style: FluentTheme.of(context).typography.caption,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPuzzleInfoCard(
    BuildContext context, {
    required String title,
    required Widget child,
  }) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF343434) : const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF3A3A3A) : const Color(0xFFD6DAE1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: FluentTheme.of(context).typography.bodyStrong,
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  String _phaseLabel(GamePhase phase) {
    return switch (phase) {
      GamePhase.opening => 'Acilis',
      GamePhase.middlegame => 'Orta oyun',
      GamePhase.endgame => 'Oyun sonu',
    };
  }

  String _sideToMoveLabel(String fen) {
    final parts = fen.split(' ');
    if (parts.length < 2) {
      return 'Beyaz';
    }
    return parts[1] == 'b' ? 'Siyah' : 'Beyaz';
  }

  String _formatPuzzleVariation(String fen, List<String> variation) {
    if (variation.isEmpty) {
      return 'Varyant bulunamadi.';
    }

    try {
      Position position = Chess.fromSetup(Setup.parseFen(fen));
      final rows = <({int moveNumber, String? whiteSan, String? blackSan})>[];
      for (final uci in variation) {
        final move = NormalMove.fromUci(uci);
        final moveNumber = position.fullmoves;
        final whiteToMove = position.turn == Side.white;
        final (nextPosition, san) = position.makeSan(move);
        if (whiteToMove) {
          rows.add((moveNumber: moveNumber, whiteSan: san, blackSan: null));
        } else if (rows.isNotEmpty && rows.last.moveNumber == moveNumber) {
          final last = rows.removeLast();
          rows.add((
            moveNumber: last.moveNumber,
            whiteSan: last.whiteSan,
            blackSan: san,
          ));
        } else {
          rows.add((moveNumber: moveNumber, whiteSan: null, blackSan: san));
        }
        position = nextPosition;
      }
      return rows
          .map(
            (row) => formatNotationPair(
              moveNumber: row.moveNumber,
              whiteSan: row.whiteSan,
              blackSan: row.blackSan,
            ),
          )
          .join(' ');
    } catch (_) {
      return variation.join('  ');
    }
  }
}

class _AnalysisWorkspace extends ConsumerStatefulWidget {
  const _AnalysisWorkspace({
    super.key,
    required this.analysisState,
    required this.recentGames,
    required this.onAnalyze,
    required this.onOpenAnalysis,
    required this.onOpenGame,
    required this.onImportGames,
  });

  final AnalysisState analysisState;
  final AsyncValue<List<StoredGame>> recentGames;
  final Future<void> Function() onAnalyze;
  final Future<void> Function() onOpenAnalysis;
  final Future<void> Function(StoredGame game) onOpenGame;
  final Future<void> Function() onImportGames;

  @override
  ConsumerState<_AnalysisWorkspace> createState() => _AnalysisWorkspaceState();
}

class _AnalysisWorkspaceState extends ConsumerState<_AnalysisWorkspace> {
  static const TrainingThemeService _trainingThemeService =
      TrainingThemeService();

  final FocusNode _focusNode = FocusNode(debugLabel: 'analysis-workspace');
  final TextEditingController _archiveSearchController =
      TextEditingController();
  int _tabIndex = 0;
  bool _autoLoadAttempted = false;
  bool _boardFlipped = false;
  _ArchiveFilter _archiveFilter = _ArchiveFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryAutoLoadLatest());
  }

  @override
  void didUpdateWidget(covariant _AnalysisWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.analysisState.game == null &&
        !widget.analysisState.hasBatchSession &&
        oldWidget.recentGames != widget.recentGames) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryAutoLoadLatest());
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _archiveSearchController.dispose();
    super.dispose();
  }

  Future<void> _tryAutoLoadLatest() async {
    if (!mounted ||
        _autoLoadAttempted ||
        widget.analysisState.game != null ||
        widget.analysisState.hasBatchSession) {
      return;
    }

    final recentGames = widget.recentGames.valueOrNull ?? const <StoredGame>[];
    final analyzedGames =
        recentGames.where((game) => game.summary != null).toList();
    final latestGame = analyzedGames.isNotEmpty
        ? analyzedGames.first
        : (recentGames.isNotEmpty ? recentGames.first : null);
    if (latestGame == null) {
      return;
    }

    _autoLoadAttempted = true;
    await widget.onOpenGame(latestGame);
  }

  KeyEventResult _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    final controller = ref.read(analysisProvider.notifier);
    final maxPly = widget.analysisState.game?.moves.length ?? 0;

    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      controller.stepBackward();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      controller.stepForward();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.home) {
      controller.jumpToPly(0);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.end) {
      controller.jumpToPly(maxPly);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  String _resolveTrainingKnowledgePath(
    TrainingKnowledgeEntry entry, {
    String? rootPath,
  }) {
    final normalizedRelative =
        entry.relativePath.replaceAll('/', Platform.pathSeparator);
    final resolvedRoot = (rootPath == null || rootPath.trim().isEmpty)
        ? '${Directory.current.path}${Platform.pathSeparator}training_data'
        : rootPath;
    return '$resolvedRoot${Platform.pathSeparator}$normalizedRelative';
  }

  Future<void> _openTrainingKnowledge(
    BuildContext context,
    TrainingKnowledgeEntry entry, {
    String? rootPath,
  }) async {
    final path = _resolveTrainingKnowledgePath(entry, rootPath: rootPath);
    final file = File(path);
    if (await file.exists()) {
      final opened = await launchUrl(Uri.file(path));
      if (opened) {
        return;
      }
    }
    await Clipboard.setData(ClipboardData(text: path));
    if (!context.mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return ContentDialog(
          title: const Text('Kaynak acilamadi'),
          content: Text('Dosya acilamadi. Yol panoya kopyalandi:\n$path'),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Tamam'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final analysisState = widget.analysisState;
    final controller = ref.read(analysisProvider.notifier);
    final learnedMemoryAsync = ref.watch(
      learnedPositionMemoryProvider(analysisState.currentFen),
    );
    final trainingPhase = _analysisPhaseForDesktop(
      analysisState.currentPly,
      annotations: analysisState.annotations,
    );
    final matchingAnnotations = analysisState.annotations
        .where((item) => item.ply == analysisState.currentPly)
        .toList(growable: false);
    final selectedDesktopAnnotation =
        matchingAnnotations.isEmpty ? null : matchingAnnotations.first;
    final preferredThemes = _trainingThemeService.extractPreferredThemes(
      selectedAnnotation: selectedDesktopAnnotation,
      summary: analysisState.summary,
      topNotes: analysisState.summary?.trainingFocus ?? const <String>[],
    );
    final trainingKnowledgeAsync = ref.watch(
      trainingKnowledgeRecommendationsProvider(
        TrainingKnowledgeQuery(
          phase: trainingPhase,
          preferredThemes: preferredThemes,
        ),
      ),
    );
    final trainingDataSnapshot =
        ref.watch(trainingDataIndexSnapshotProvider).valueOrNull;
    final game = analysisState.game;
    final recentGames = widget.recentGames.valueOrNull ?? const <StoredGame>[];
    final analyzedGames =
        recentGames.where((item) => item.summary != null).toList();
    final filteredAnalyzedGames = _filterAnalyzedGames(
      analyzedGames,
      currentGame: game,
    );
    final latestGame = analyzedGames.isNotEmpty
        ? analyzedGames.first
        : (recentGames.isNotEmpty ? recentGames.first : null);
    final annotations = analysisState.annotations.take(12).toList();
    final topNotes = analysisState.summary?.trainingFocus ?? const <String>[];
    final boardFen = analysisState.currentFen.split(' ').first;
    final maxPly = game?.moves.length ?? 0;
    final quickStats = <({String label, String value})>[
      (
        label: 'Secili hamle',
        value: analysisState.selectedMove?.san ?? 'Baslangic pozisyonu',
      ),
      (
        label: 'Hamle',
        value: _formatMoveStepValue(analysisState.currentPly),
      ),
      (
        label: 'Durum',
        value: analysisState.isAnalyzing ? 'Analiz calisiyor' : 'Hazir',
      ),
    ];

    return Focus(
      autofocus: true,
      focusNode: _focusNode,
      onKeyEvent: (_, event) => _handleKeyEvent(event),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 1180;
          final isMedium = constraints.maxWidth >= 860;
          final isShort = constraints.maxHeight < 760;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (analysisState.hasBatchSession) ...[
                InfoBar(
                  title: Text(
                    'Toplu oturum: secilen ${analysisState.batchRequestedGamesCount}, kuyruk ${analysisState.batchGames.length}, atlanan ${analysisState.skippedBatchGamesCount}, hazir ${analysisState.completedBatchGamesCount}, bekleyen ${analysisState.pendingBatchGamesCount}, hata ${analysisState.failedBatchGamesCount}',
                  ),
                  severity: InfoBarSeverity.warning,
                ),
                const SizedBox(height: 10),
                _buildBatchSessionPanel(context, analysisState),
              ],
              if (analysisState.hasBatchSession) const SizedBox(height: 8),
              Expanded(
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            flex: 4,
                            child: _buildPositionPanel(
                              context,
                              game: game,
                              boardFen: boardFen,
                              flipped: _boardFlipped,
                              quickStats: quickStats,
                              learnedMemoryAsync: learnedMemoryAsync,
                              trainingKnowledgeAsync: trainingKnowledgeAsync,
                              preferredThemes: preferredThemes,
                              trainingPhase: trainingPhase,
                              trainingDataRootPath:
                                  trainingDataSnapshot?.rootPath,
                              topNotes: topNotes,
                              latestGame: latestGame,
                              currentPly: analysisState.currentPly,
                              maxPly: maxPly,
                              selectedMove: analysisState.selectedMove,
                              previewMaxSize: isShort ? 280 : 360,
                              onStart: () => controller.jumpToPly(0),
                              onPrevious: controller.stepBackward,
                              onNext: controller.stepForward,
                              onEnd: () => controller.jumpToPly(maxPly),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 6,
                            child: _buildWorkspaceTabs(
                              context,
                              game: game,
                              annotations: annotations,
                              topNotes: topNotes,
                              latestGame: latestGame,
                              currentPly: analysisState.currentPly,
                              onJumpToPly: controller.jumpToPly,
                              analyzedGames: filteredAnalyzedGames,
                              totalAnalyzedGames: analyzedGames.length,
                            ),
                          ),
                        ],
                      )
                    : isMedium
                        ? Column(
                            children: <Widget>[
                              Expanded(
                                flex: 5,
                                child: _buildPositionPanel(
                                  context,
                                  game: game,
                                  boardFen: boardFen,
                                  flipped: _boardFlipped,
                                  quickStats: quickStats,
                                  learnedMemoryAsync: learnedMemoryAsync,
                                  trainingKnowledgeAsync:
                                      trainingKnowledgeAsync,
                                  preferredThemes: preferredThemes,
                                  trainingPhase: trainingPhase,
                                  trainingDataRootPath:
                                      trainingDataSnapshot?.rootPath,
                                  topNotes: topNotes,
                                  latestGame: latestGame,
                                  currentPly: analysisState.currentPly,
                                  maxPly: maxPly,
                                  selectedMove: analysisState.selectedMove,
                                  previewMaxSize: isShort ? 260 : 340,
                                  onStart: () => controller.jumpToPly(0),
                                  onPrevious: controller.stepBackward,
                                  onNext: controller.stepForward,
                                  onEnd: () => controller.jumpToPly(maxPly),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Expanded(
                                flex: 6,
                                child: _buildWorkspaceTabs(
                                  context,
                                  game: game,
                                  annotations: annotations,
                                  topNotes: topNotes,
                                  latestGame: latestGame,
                                  currentPly: analysisState.currentPly,
                                  onJumpToPly: controller.jumpToPly,
                                  analyzedGames: filteredAnalyzedGames,
                                  totalAnalyzedGames: analyzedGames.length,
                                ),
                              ),
                            ],
                          )
                        : SingleChildScrollView(
                            child: Column(
                              children: <Widget>[
                                SizedBox(
                                  height: isShort ? 720 : 840,
                                  child: _buildPositionPanel(
                                    context,
                                    game: game,
                                    boardFen: boardFen,
                                    flipped: _boardFlipped,
                                    quickStats: quickStats,
                                    learnedMemoryAsync: learnedMemoryAsync,
                                    trainingKnowledgeAsync:
                                        trainingKnowledgeAsync,
                                    preferredThemes: preferredThemes,
                                    trainingPhase: trainingPhase,
                                    trainingDataRootPath:
                                        trainingDataSnapshot?.rootPath,
                                    topNotes: topNotes,
                                    latestGame: latestGame,
                                    currentPly: analysisState.currentPly,
                                    maxPly: maxPly,
                                    selectedMove: analysisState.selectedMove,
                                    previewMaxSize: isShort ? 300 : 360,
                                    onStart: () => controller.jumpToPly(0),
                                    onPrevious: controller.stepBackward,
                                    onNext: controller.stepForward,
                                    onEnd: () => controller.jumpToPly(maxPly),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: isShort ? 500 : 620,
                                  child: _buildWorkspaceTabs(
                                    context,
                                    game: game,
                                    annotations: annotations,
                                    topNotes: topNotes,
                                    latestGame: latestGame,
                                    currentPly: analysisState.currentPly,
                                    onJumpToPly: controller.jumpToPly,
                                    analyzedGames: filteredAnalyzedGames,
                                    totalAnalyzedGames: analyzedGames.length,
                                  ),
                                ),
                              ],
                            ),
                          ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPositionPanel(
    BuildContext context, {
    required StoredGame? game,
    required String boardFen,
    required bool flipped,
    required List<({String label, String value})> quickStats,
    required AsyncValue<LearnedPositionMemory?> learnedMemoryAsync,
    required AsyncValue<List<TrainingKnowledgeEntry>> trainingKnowledgeAsync,
    required List<String> preferredThemes,
    required GamePhase trainingPhase,
    required String? trainingDataRootPath,
    required List<String> topNotes,
    required StoredGame? latestGame,
    required int currentPly,
    required int maxPly,
    required ParsedMove? selectedMove,
    required double previewMaxSize,
    required VoidCallback onStart,
    required VoidCallback onPrevious,
    required VoidCallback onNext,
    required VoidCallback onEnd,
  }) {
    final panelTitle = game == null
        ? 'Gecerli pozisyon'
        : 'Beyaz: ${game.whitePlayer}  •  Siyah: ${game.blackPlayer}';
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return _PanelCard(
      title: panelTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final boardSize = math.min(
                        constraints.maxWidth,
                        previewMaxSize,
                      );
                      return Column(
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: Button(
                              onPressed: () => setState(
                                  () => _boardFlipped = !_boardFlipped),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(FluentIcons.switch_widget,
                                      size: 14),
                                  const SizedBox(width: 8),
                                  Text(flipped
                                      ? 'Normal gorunum'
                                      : 'Tahtayi dondur'),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _WorkspaceBoardPreview(
                                size: boardSize,
                                fen: boardFen,
                                flipped: flipped,
                                onToggleOrientation: () => setState(
                                  () => _boardFlipped = !_boardFlipped,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  _buildNavigatorBar(
                    context,
                    currentPly: currentPly,
                    maxPly: maxPly,
                    selectedMove: selectedMove,
                    onStart: onStart,
                    onPrevious: onPrevious,
                    onNext: onNext,
                    onEnd: onEnd,
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          [
                            'Secili hamle: ${selectedMove?.san ?? 'Baslangic pozisyonu'}',
                            'Hamle: ${_formatMoveStepValue(currentPly)}',
                            'Durum: ${widget.analysisState.isAnalyzing ? 'Analiz calisiyor' : 'Hazir'}',
                          ].join('  •  '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FluentTheme.of(context)
                              .typography
                              .caption
                              ?.copyWith(
                                color: isDark
                                    ? const Color(0xFFE2E2E2)
                                    : const Color(0xFF344054),
                                fontWeight: FontWeight.w600,
                                height: 1.25,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            'Not: ${widget.analysisState.annotations.length} motor kaydi',
                            'Odak: ${topNotes.isEmpty ? 'Hazirlaniyor' : '${topNotes.length} madde'}',
                            'Detay: ${widget.analysisState.game == null ? 'Oyun bekleniyor' : 'Tahta ve notasyon hazir'}',
                          ].join('  •  '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FluentTheme.of(context)
                              .typography
                              .caption
                              ?.copyWith(
                                color: isDark
                                    ? const Color(0xFFBFC3C9)
                                    : const Color(0xFF667085),
                                height: 1.25,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF313131)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF404040)
                            : const Color(0xFFD6DAE1),
                      ),
                    ),
                    child: Text(
                      _humanizeMoveText(
                        widget.analysisState.summary?.summary ??
                            'Bir oyun secildiginde analiz ozeti ve antrenor notlari burada gorunecek.',
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: FluentTheme.of(context)
                          .typography
                          .body
                          ?.copyWith(height: 1.35),
                    ),
                  ),
                  learnedMemoryAsync.when(
                    data: (memory) {
                      if (memory == null) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF26352B)
                                : const Color(0xFFF3FBF6),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF355443)
                                  : const Color(0xFFB9DEC6),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Ogrenilmis pozisyon',
                                style: FluentTheme.of(context)
                                    .typography
                                    .bodyStrong
                                    ?.copyWith(
                                      color: isDark
                                          ? const Color(0xFFD7F2DF)
                                          : const Color(0xFF175C38),
                                    ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                [
                                  'Faz: ${_phaseLabel(memory.phase)}',
                                  'Onerilen hamle: ${memory.bestMove}',
                                  'Guven skoru: ${_desktopMemoryScoreLabel(memory.scoreCp)}',
                                  'Tekrar sayisi: ${memory.hitCount}',
                                  if (memory.note != null &&
                                      memory.note!.trim().isNotEmpty)
                                    'Plan: ${memory.note!}',
                                ].join('  •  '),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: FluentTheme.of(context)
                                    .typography
                                    .caption
                                    ?.copyWith(
                                      height: 1.35,
                                      color: isDark
                                          ? const Color(0xFFE8F5EC)
                                          : const Color(0xFF24543A),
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
                  trainingKnowledgeAsync.when(
                    data: (entries) {
                      if (entries.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF2E2D3A)
                                : const Color(0xFFF6F5FF),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF4E4A68)
                                  : const Color(0xFFDAD5FF),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Ilgili egitim kaynaklari',
                                style: FluentTheme.of(context)
                                    .typography
                                    .bodyStrong
                                    ?.copyWith(
                                      color: isDark
                                          ? const Color(0xFFE6E3FF)
                                          : const Color(0xFF4338A0),
                                    ),
                              ),
                              const SizedBox(height: 6),
                              ...entries.map(
                                (entry) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Button(
                                    onPressed: () => _openTrainingKnowledge(
                                      context,
                                      entry,
                                      rootPath: trainingDataRootPath,
                                    ),
                                    style: ButtonStyle(
                                      padding: WidgetStateProperty.all(
                                        const EdgeInsets.all(10),
                                      ),
                                      backgroundColor: WidgetStatePropertyAll(
                                        isDark
                                            ? const Color(0xFF36344A)
                                            : const Color(0xFFFFFFFF),
                                      ),
                                      shape: WidgetStatePropertyAll(
                                        RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          side: BorderSide(
                                            color: isDark
                                                ? const Color(0xFF59547A)
                                                : const Color(0xFFDAD5FF),
                                          ),
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        const Icon(
                                          FluentIcons.open_file,
                                          size: 14,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            [
                                              '${entry.title} • ${entry.bucketLabel}',
                                              if (entry.themes.isNotEmpty)
                                                'Tema: ${entry.themes.take(3).join(' • ')}',
                                              _desktopTrainingKnowledgeReason(
                                                entry,
                                                trainingPhase: trainingPhase,
                                                preferredThemes:
                                                    preferredThemes,
                                              ),
                                              entry.relativePath,
                                            ].join('\n'),
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: FluentTheme.of(context)
                                                .typography
                                                .caption
                                                ?.copyWith(
                                                  height: 1.3,
                                                  color: isDark
                                                      ? const Color(0xFFECEAFF)
                                                      : const Color(0xFF51459E),
                                                ),
                                          ),
                                        ),
                                      ],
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              FilledButton(
                onPressed: widget.onOpenAnalysis,
                style: ButtonStyle(
                  padding: WidgetStateProperty.all(const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  )),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(FluentIcons.open_in_new_window),
                    SizedBox(width: 8),
                    Text('Analizi ac'),
                  ],
                ),
              ),
              Button(
                onPressed: widget.onImportGames,
                style: ButtonStyle(
                  padding: WidgetStateProperty.all(const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  )),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(FluentIcons.folder_open),
                    SizedBox(width: 8),
                    Text('PGN/CBH Ac'),
                  ],
                ),
              ),
              Button(
                onPressed: widget.analysisState.game == null ||
                        widget.analysisState.isAnalyzing
                    ? null
                    : widget.onAnalyze,
                style: ButtonStyle(
                  padding: WidgetStateProperty.all(const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  )),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(FluentIcons.robot),
                    SizedBox(width: 8),
                    Text('Tekrar analiz'),
                  ],
                ),
              ),
              if (widget.analysisState.game == null && latestGame != null)
                Button(
                  onPressed: () => widget.onOpenGame(latestGame),
                  style: ButtonStyle(
                    padding: WidgetStateProperty.all(const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    )),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(FluentIcons.history, size: 14),
                      const SizedBox(width: 8),
                      Text('Son oyunu ac: ${latestGame.localizedTitle}'),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBatchSessionPanel(
    BuildContext context,
    AnalysisState analysisState,
  ) {
    final controller = ref.read(analysisProvider.notifier);
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return _PanelCard(
      title: 'Toplu analiz oturumu',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            analysisState.isAnalyzing
                ? analysisState.analysisStepLabel ?? 'Toplu analiz suruyor'
                : '${analysisState.batchRequestedGamesCount} secimlik oturum',
            style: FluentTheme.of(context).typography.bodyStrong,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _DesktopInsightPill(
                label: 'Secilen',
                value: '${analysisState.batchRequestedGamesCount}',
              ),
              _DesktopInsightPill(
                label: 'Kuyruk',
                value: '${analysisState.batchGames.length}',
              ),
              _DesktopInsightPill(
                label: 'Atlanan',
                value: '${analysisState.skippedBatchGamesCount}',
              ),
              _DesktopInsightPill(
                label: 'Hazir',
                value: '${analysisState.completedBatchGamesCount}',
              ),
              _DesktopInsightPill(
                label: 'Bekleyen',
                value: '${analysisState.pendingBatchGamesCount}',
              ),
              _DesktopInsightPill(
                label: 'Hata',
                value: '${analysisState.failedBatchGamesCount}',
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: analysisState.batchGames.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final batchGame = analysisState.batchGames[index];
                final selected = index == analysisState.batchSelectedIndex;
                final isCurrent =
                    index == analysisState.batchAnalysisCurrentGame - 1;
                final isDone = batchGame.summary != null;
                final isFailed = analysisState.batchFailedGameKeys.contains(
                  '${batchGame.id ?? '-'}|${batchGame.title}|${batchGame.createdAt?.toIso8601String() ?? '-'}',
                );
                return SizedBox(
                  width: 220,
                  child: Button(
                    onPressed: analysisState.isAnalyzing && !selected
                        ? null
                        : () => controller.selectBatchGame(index),
                    style: ButtonStyle(
                      padding: WidgetStateProperty.all(
                        const EdgeInsets.all(12),
                      ),
                      backgroundColor: WidgetStatePropertyAll(
                        selected
                            ? (isDark
                                ? const Color(0xFF213836)
                                : const Color(0xFFD9F5F1))
                            : (isDark
                                ? const Color(0xFF2A2A2A)
                                : const Color(0xFFF8FAFC)),
                      ),
                      shape: WidgetStatePropertyAll(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: selected
                                ? const Color(0xFF3FC9BC)
                                : (isDark
                                    ? const Color(0xFF404040)
                                    : const Color(0xFFD6DAE1)),
                          ),
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${index + 1}. ${batchGame.localizedTitle}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          isCurrent
                              ? 'Analiz ediliyor'
                              : isFailed
                                  ? 'Hata aldi'
                                  : isDone
                                      ? 'Analiz hazir'
                                      : 'Sirada',
                          style: FluentTheme.of(context)
                              .typography
                              .caption
                              ?.copyWith(
                                color: isCurrent
                                    ? const Color(0xFF3FC9BC)
                                    : isFailed
                                        ? const Color(0xFFE06464)
                                        : isDone
                                            ? const Color(0xFF58B96E)
                                            : (isDark
                                                ? const Color(0xFFD0D0D0)
                                                : const Color(0xFF667085)),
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

  Widget _buildAnalyzedArchivePanel(
    BuildContext context, {
    required List<StoredGame> analyzedGames,
    required StoredGame? currentGame,
    required int totalGamesCount,
    bool compact = false,
    bool stretchList = false,
  }) {
    final currentKey =
        currentGame == null ? null : _archiveGameKey(currentGame);
    return _PanelCard(
      title: 'Analiz arsivi',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _DesktopInsightPill(
                label: 'Gorunen',
                value: '${analyzedGames.length}/$totalGamesCount',
              ),
              _DesktopInsightPill(
                label: 'Filtre',
                value: _archiveFilter.label,
              ),
              if (currentGame?.opening != null)
                _DesktopInsightPill(
                  label: 'Acilis',
                  value: currentGame!.opening!.eco,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextBox(
                  controller: _archiveSearchController,
                  placeholder: 'Oyuncu, acilis veya tarihe gore ara',
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ArchiveFilterChip(
                label: 'Tumu',
                selected: _archiveFilter == _ArchiveFilter.all,
                onTap: () =>
                    setState(() => _archiveFilter = _ArchiveFilter.all),
              ),
              _ArchiveFilterChip(
                label: 'Ayni acilis',
                selected: _archiveFilter == _ArchiveFilter.sameOpening,
                onTap: () => setState(
                  () => _archiveFilter = _ArchiveFilter.sameOpening,
                ),
              ),
              _ArchiveFilterChip(
                label: 'Ayni rakip',
                selected: _archiveFilter == _ArchiveFilter.sameOpponent,
                onTap: () => setState(
                  () => _archiveFilter = _ArchiveFilter.sameOpponent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            compact
                ? 'Kayitli analizlerden secip calisma panelini hizla degistirin.'
                : '${analyzedGames.length} analizli oyun hazir. Buradan secip analiz masasina veya detayli analize gecis yapabilirsiniz.',
            style: FluentTheme.of(context).typography.caption,
          ),
          const SizedBox(height: 10),
          _ArchiveTableHeader(showStatus: true),
          const SizedBox(height: 4),
          if (stretchList)
            Expanded(
              child: analyzedGames.isEmpty
                  ? const Center(
                      child: Text('Filtreye uyan analizli oyun bulunamadi.'),
                    )
                  : ListView.separated(
                      physics: const ClampingScrollPhysics(),
                      itemCount: analyzedGames.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final archiveGame = analyzedGames[index];
                        final isCurrent =
                            _archiveGameKey(archiveGame) == currentKey;
                        return _ArchiveGameRow(
                          game: archiveGame,
                          isCurrent: isCurrent,
                          statusLabel: isCurrent ? 'Acik' : 'Hazir',
                          onOpen: () => widget.onOpenGame(archiveGame),
                          actionLabel: 'Yukle',
                        );
                      },
                    ),
            )
          else
            SizedBox(
              height: compact ? 156 : 176,
              child: analyzedGames.isEmpty
                  ? const Center(
                      child: Text('Filtreye uyan analizli oyun bulunamadi.'),
                    )
                  : ListView.separated(
                      physics: const ClampingScrollPhysics(),
                      itemCount: analyzedGames.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final archiveGame = analyzedGames[index];
                        final isCurrent =
                            _archiveGameKey(archiveGame) == currentKey;
                        return _ArchiveGameRow(
                          game: archiveGame,
                          isCurrent: isCurrent,
                          statusLabel: isCurrent ? 'Acik' : 'Hazir',
                          onOpen: () => widget.onOpenGame(archiveGame),
                          actionLabel: 'Yukle',
                        );
                      },
                    ),
            ),
        ],
      ),
    );
  }

  String _archiveGameKey(StoredGame game) {
    return '${game.id ?? '-'}|${game.title}|${game.createdAt?.toIso8601String() ?? '-'}';
  }

  String _phaseLabel(GamePhase phase) {
    return switch (phase) {
      GamePhase.opening => 'Acilis',
      GamePhase.middlegame => 'Orta oyun',
      GamePhase.endgame => 'Oyun sonu',
    };
  }

  String _desktopMemoryScoreLabel(int scoreCp) {
    final value = (scoreCp / 100).clamp(-99.0, 99.0);
    return value >= 0
        ? '+${value.toStringAsFixed(1)}'
        : value.toStringAsFixed(1);
  }

  String _desktopTrainingKnowledgeReason(
    TrainingKnowledgeEntry entry, {
    required GamePhase trainingPhase,
    required List<String> preferredThemes,
  }) {
    final matchingThemes = entry.themes
        .where((theme) => preferredThemes.contains(theme))
        .take(2)
        .toList(growable: false);
    if (matchingThemes.isNotEmpty) {
      return 'Neden: ${matchingThemes.join(' ve ')} temasiyla eslesiyor.';
    }
    if (entry.phase == trainingPhase) {
      return 'Neden: ${_phaseLabel(trainingPhase)} fazina uygun.';
    }
    return 'Neden: mevcut analiz baglamina yakin bir kaynak.';
  }

  GamePhase _analysisPhaseForDesktop(
    int ply, {
    required List<MoveAnnotation> annotations,
  }) {
    final selected = annotations.where((item) => item.ply == ply);
    if (selected.isNotEmpty) {
      return selected.first.phase;
    }
    if (ply <= 16) {
      return GamePhase.opening;
    }
    if (ply >= 60) {
      return GamePhase.endgame;
    }
    return GamePhase.middlegame;
  }

  List<StoredGame> _filterAnalyzedGames(
    List<StoredGame> games, {
    required StoredGame? currentGame,
  }) {
    final query = _archiveSearchController.text.trim().toLowerCase();
    return games.where((game) {
      final matchesFilter = switch (_archiveFilter) {
        _ArchiveFilter.all => true,
        _ArchiveFilter.sameOpening => currentGame?.opening?.eco != null &&
            game.opening?.eco == currentGame!.opening!.eco,
        _ArchiveFilter.sameOpponent => currentGame != null &&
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

  Widget _buildWorkspaceTabs(
    BuildContext context, {
    required StoredGame? game,
    required List<MoveAnnotation> annotations,
    required List<String> topNotes,
    required StoredGame? latestGame,
    required int currentPly,
    required void Function(int ply) onJumpToPly,
    required List<StoredGame> analyzedGames,
    required int totalAnalyzedGames,
  }) {
    return _PanelCard(
      title: null,
      child: Column(
        children: <Widget>[
          Expanded(
            child: TabView(
              currentIndex: _tabIndex,
              onChanged: (index) => setState(() => _tabIndex = index),
              tabs: [
                Tab(
                  text: const Text('Notasyon'),
                  body: game == null || game.moves.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Notasyon icin once bir oyun acin.'),
                              if (latestGame != null) ...[
                                const SizedBox(height: 12),
                                Button(
                                  onPressed: () =>
                                      widget.onOpenGame(latestGame),
                                  child: Text(
                                    'Son kayitli oyunu ac: ${latestGame.localizedTitle}',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        )
                      : _buildNotationTab(
                          context,
                          game: game,
                          currentPly: currentPly,
                          annotations: widget.analysisState.annotations,
                          onJumpToPly: onJumpToPly,
                        ),
                ),
                Tab(
                  text: const Text('Notlar'),
                  body: annotations.isEmpty
                      ? const Center(
                          child: Text('Henuz analiz notu yok.'),
                        )
                      : ListView.separated(
                          physics: const ClampingScrollPhysics(),
                          itemCount: annotations.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final annotation = annotations[index];
                            final isDark = FluentTheme.of(context).brightness ==
                                Brightness.dark;
                            return Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF383838)
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: isDark
                                      ? const Color(0xFF3A3A3A)
                                      : const Color(0xFFD6DAE1),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${_formatMoveStepReference(annotation.ply)} ${annotation.san}',
                                    style: FluentTheme.of(context)
                                        .typography
                                        .bodyStrong,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    annotation.note,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Kayip ${annotation.centipawnLoss}',
                                    style: FluentTheme.of(context)
                                        .typography
                                        .caption,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                Tab(
                  text: const Text('Odak'),
                  body: topNotes.isEmpty
                      ? const Center(
                          child: Text(
                            'Analiz sonrasi odak maddeleri burada listelenecek.',
                          ),
                        )
                      : ListView.separated(
                          physics: const ClampingScrollPhysics(),
                          itemCount: topNotes.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final isDark = FluentTheme.of(context).brightness ==
                                Brightness.dark;
                            return Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF383838)
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: isDark
                                      ? const Color(0xFF3A3A3A)
                                      : const Color(0xFFD6DAE1),
                                ),
                              ),
                              child: Text(topNotes[index]),
                            );
                          },
                        ),
                ),
                Tab(
                  text: const Text('Akis'),
                  body: ListView(
                    physics: const ClampingScrollPhysics(),
                    children: <Widget>[
                      const _NoteRow(
                        title: '1. Oyunu ac',
                        body:
                            'PGN veya ornek oyun yukledikten sonra detay analiz ekranina gec.',
                      ),
                      const _NoteRow(
                        title: '2. Detay analizi kullan',
                        body:
                            'Buradaki tahta ve notasyonla hizli tekrar yap; daha derin motor incelemesi icin "Analizi ac" eylemini kullan.',
                      ),
                      _NoteRow(
                        title: '3. Tekrar analiz',
                        body: widget.analysisState.game == null
                            ? 'Yeni bir oyun secildiginde bu aksiyon aktif olur.'
                            : 'Motor ciktilarini guncelleyip notlari yeniden uretir.',
                      ),
                    ],
                  ),
                ),
                Tab(
                  text: const Text('Arsiv'),
                  body: _buildAnalyzedArchivePanel(
                    context,
                    analyzedGames: analyzedGames,
                    currentGame: game,
                    totalGamesCount: totalAnalyzedGames,
                    compact: true,
                    stretchList: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavigatorBar(
    BuildContext context, {
    required int currentPly,
    required int maxPly,
    required ParsedMove? selectedMove,
    required VoidCallback onStart,
    required VoidCallback onPrevious,
    required VoidCallback onNext,
    required VoidCallback onEnd,
  }) {
    final moveLabel = selectedMove == null
        ? 'Baslangic pozisyonu'
        : '${((selectedMove.ply + 1) ~/ 2)}. ${selectedMove.san}';
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF404040) : const Color(0xFFD6DAE1),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(FluentIcons.previous, size: 14),
            onPressed: currentPly == 0 ? null : onStart,
          ),
          IconButton(
            icon: const Icon(FluentIcons.chevron_left, size: 14),
            onPressed: currentPly == 0 ? null : onPrevious,
          ),
          Expanded(
            child: Center(
              child: Text(
                moveLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FluentTheme.of(context).typography.bodyStrong,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(FluentIcons.chevron_right, size: 14),
            onPressed: currentPly >= maxPly ? null : onNext,
          ),
          IconButton(
            icon: const Icon(FluentIcons.next, size: 14),
            onPressed: currentPly >= maxPly ? null : onEnd,
          ),
        ],
      ),
    );
  }

  Widget _buildNotationTab(
    BuildContext context, {
    required StoredGame game,
    required int currentPly,
    required List<MoveAnnotation> annotations,
    required void Function(int ply) onJumpToPly,
  }) {
    final annotationMap = {
      for (final annotation in annotations) annotation.ply: annotation,
    };
    final rows = <({int moveNumber, ParsedMove? white, ParsedMove? black})>[];
    for (var index = 0; index < game.moves.length; index += 2) {
      rows.add((
        moveNumber: (index ~/ 2) + 1,
        white: game.moves[index],
        black: index + 1 < game.moves.length ? game.moves[index + 1] : null,
      ));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const paperColor = Color(0xFFF1EBD8);
        const paperBorder = Color(0xFFD8CCAA);
        final columnCount = constraints.maxWidth >= 980
            ? 4
            : constraints.maxWidth >= 760
                ? 3
                : constraints.maxWidth >= 520
                    ? 2
                    : 1;
        final rowsPerColumn = (rows.length / columnCount).ceil();
        final columns = List<
            List<
                ({
                  int moveNumber,
                  ParsedMove? white,
                  ParsedMove? black
                })>>.generate(
          columnCount,
          (columnIndex) {
            final start = columnIndex * rowsPerColumn;
            if (start >= rows.length) {
              return const <({
                int moveNumber,
                ParsedMove? white,
                ParsedMove? black
              })>[];
            }
            final end = math.min(start + rowsPerColumn, rows.length);
            return rows.sublist(start, end);
          },
        ).where((column) => column.isNotEmpty).toList();

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: paperColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: paperBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var columnIndex = 0;
                  columnIndex < columns.length;
                  columnIndex++) ...[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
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
                          _buildNotationGridRow(
                            context,
                            row: columns[columnIndex][rowIndex],
                            currentPly: currentPly,
                            annotationMap: annotationMap,
                            onJumpToPly: onJumpToPly,
                            striped: rowIndex.isOdd,
                          ),
                      ],
                    ),
                  ),
                ),
                if (columnIndex != columns.length - 1) const SizedBox(width: 8),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildNotationGridRow(
    BuildContext context, {
    required ({int moveNumber, ParsedMove? white, ParsedMove? black}) row,
    required int currentPly,
    required Map<int, MoveAnnotation> annotationMap,
    required void Function(int ply) onJumpToPly,
    required bool striped,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: striped ? const Color(0xFFF7F2E3) : Colors.transparent,
        border: const Border(
          bottom: BorderSide(color: Color(0xFFD8CCAA)),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '${row.moveNumber}.',
              style: FluentTheme.of(context).typography.caption?.copyWith(
                    color: const Color(0xFF6D6248),
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          Expanded(
            child: _buildNotationMoveButton(
              context,
              move: row.white,
              annotation:
                  row.white == null ? null : annotationMap[row.white!.ply],
              selected: row.white?.ply == currentPly,
              onTap:
                  row.white == null ? null : () => onJumpToPly(row.white!.ply),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildNotationMoveButton(
              context,
              move: row.black,
              annotation:
                  row.black == null ? null : annotationMap[row.black!.ply],
              selected: row.black?.ply == currentPly,
              onTap:
                  row.black == null ? null : () => onJumpToPly(row.black!.ply),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotationMoveButton(
    BuildContext context, {
    required ParsedMove? move,
    required MoveAnnotation? annotation,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    if (move == null) {
      return const SizedBox.shrink();
    }

    final accent = annotation == null
        ? const Color(0xFF4A4A4A)
        : _severityAccent(annotation.severity);

    return Button(
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        ),
        backgroundColor: WidgetStatePropertyAll(
          selected ? const Color(0xFF232645) : Colors.transparent,
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
            side: BorderSide(
              color: selected ? const Color(0xFF232645) : Colors.transparent,
            ),
          ),
        ),
      ),
      onPressed: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              move.san,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FluentTheme.of(context).typography.bodyStrong?.copyWith(
                    color: selected
                        ? const Color(0xFFF7F2E3)
                        : const Color(0xFF243A86),
                    fontStyle: FontStyle.italic,
                  ),
            ),
          ),
          if (annotation != null) ...[
            const SizedBox(width: 8),
            Text(
              annotation.centipawnLoss.toString(),
              style: FluentTheme.of(context).typography.caption?.copyWith(
                    color: selected ? const Color(0xFFF7F2E3) : accent,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ],
      ),
    );
  }

  Color _severityAccent(AnnotationSeverity severity) {
    return switch (severity) {
      AnnotationSeverity.good => const Color(0xFF58B96E),
      AnnotationSeverity.inaccuracy => const Color(0xFFE0A060),
      AnnotationSeverity.mistake => const Color(0xFFFF9800),
      AnnotationSeverity.blunder => const Color(0xFFEF5350),
    };
  }
}

enum _ArchiveFilter {
  all('Tum analizler'),
  sameOpening('Ayni acilis'),
  sameOpponent('Ayni rakip');

  const _ArchiveFilter(this.label);

  final String label;
}

class _DesktopInsightPill extends StatelessWidget {
  const _DesktopInsightPill({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF383838) : const Color(0xFFF7F9FC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark ? const Color(0xFF3A3A3A) : const Color(0xFFD6DAE1),
        ),
      ),
      child: Text(
        '$label: $value',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: FluentTheme.of(context).typography.caption?.copyWith(
              color: isDark ? const Color(0xFFD2D2D2) : const Color(0xFF475467),
            ),
      ),
    );
  }
}

class _WorkspaceBoardPreview extends StatelessWidget {
  const _WorkspaceBoardPreview({
    required this.size,
    required this.fen,
    this.flipped = false,
    this.onToggleOrientation,
  });

  final double size;
  final String fen;
  final bool flipped;
  final VoidCallback? onToggleOrientation;

  @override
  Widget build(BuildContext context) {
    final boardPadding = math.max(10.0, size * 0.04);
    final boardSize = size - (boardPadding * 2);
    final squareSize = boardSize / 8;
    final pieceSize = squareSize * 0.94;
    final pieces = _parseWorkspaceBoardPieces(fen);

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
                Positioned(
                  left:
                      boardPadding + ((flipped ? 7 - file : file) * squareSize),
                  top:
                      boardPadding + ((flipped ? 7 - rank : rank) * squareSize),
                  width: squareSize,
                  height: squareSize,
                  child: ColoredBox(
                    color: (rank + file).isEven
                        ? const Color(0xFFE6D1AE)
                        : const Color(0xFFB98B63),
                  ),
                ),
            for (final piece in pieces)
              Positioned(
                left: boardPadding +
                    ((flipped ? 7 - piece.file : piece.file) * squareSize),
                top: boardPadding +
                    ((flipped ? 7 - piece.rank : piece.rank) * squareSize),
                width: squareSize,
                height: squareSize,
                child: Center(
                  child: Transform.translate(
                    offset: Offset(
                        0,
                        piece.kind == PieceKind.blackPawn ||
                                piece.kind == PieceKind.whitePawn
                            ? squareSize * 0.06
                            : 0),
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

class _PuzzleTopTabButton extends StatelessWidget {
  const _PuzzleTopTabButton({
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
    final backgroundColor = selected
        ? (isDark ? const Color(0xFF183B3A) : const Color(0xFFE4F6F2))
        : (isDark ? const Color(0xFF262626) : const Color(0xFFF7F9FC));
    final borderColor = selected
        ? const Color(0xFF3FC9BC)
        : (isDark ? const Color(0xFF3A3A3A) : const Color(0xFFD6DAE1));
    final textColor = selected
        ? const Color(0xFF0D8F84)
        : (isDark ? Colors.white : const Color(0xFF384250));

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: FluentTheme.of(context).typography.bodyStrong?.copyWith(
                color: textColor,
              ),
        ),
      ),
    );
  }
}

class _PuzzleOutcomeStrip extends StatelessWidget {
  const _PuzzleOutcomeStrip({
    required this.success,
    required this.text,
  });

  final bool success;
  final String text;

  @override
  Widget build(BuildContext context) {
    final backgroundColor =
        success ? const Color(0xFF213A2A) : const Color(0xFF4B3320);
    final borderColor =
        success ? const Color(0xFF58B96E) : const Color(0xFFFFB74D);
    final iconColor =
        success ? const Color(0xFF7AD98E) : const Color(0xFFFFC970);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            success ? FluentIcons.checkbox_composite : FluentIcons.warning,
            size: 15,
            color: iconColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FluentTheme.of(context).typography.bodyStrong?.copyWith(
                    color: Colors.white,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PuzzleBoardPreview extends StatelessWidget {
  const _PuzzleBoardPreview({
    required this.size,
    required this.fen,
    required this.sourceFen,
    this.flipped = false,
    this.onToggleOrientation,
    required this.onSquareTap,
    this.onPieceDragStart,
    this.onPieceDrop,
    this.draggableEnabled = false,
    this.selectedSquare,
    this.targetSquares = const <String>{},
    this.moveFromSquare,
    this.moveToSquare,
    this.moveAccent,
  });

  final double size;
  final String fen;
  final String sourceFen;
  final bool flipped;
  final VoidCallback? onToggleOrientation;
  final void Function(String square) onSquareTap;
  final void Function(String square)? onPieceDragStart;
  final void Function(String fromSquare, String toSquare)? onPieceDrop;
  final bool draggableEnabled;
  final String? selectedSquare;
  final Set<String> targetSquares;
  final String? moveFromSquare;
  final String? moveToSquare;
  final Color? moveAccent;

  @override
  Widget build(BuildContext context) {
    final boardPadding = math.max(10.0, size * 0.04);
    final boardSize = size - (boardPadding * 2);
    final squareSize = boardSize / 8;
    final pieceSize = squareSize * 0.94;
    final pieces = _parseWorkspaceBoardPieces(fen);
    final currentMap = <String, _WorkspaceBoardPiece>{
      for (final piece in pieces)
        _boardSquareLabel(piece.file, piece.rank): piece,
    };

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
                Positioned(
                  left:
                      boardPadding + ((flipped ? 7 - file : file) * squareSize),
                  top:
                      boardPadding + ((flipped ? 7 - rank : rank) * squareSize),
                  width: squareSize,
                  height: squareSize,
                  child: _buildPuzzleSquare(
                    context,
                    file: file,
                    rank: rank,
                    squareSize: squareSize,
                    currentMap: currentMap,
                  ),
                ),
            for (final piece in pieces)
              Positioned(
                left: boardPadding +
                    ((flipped ? 7 - piece.file : piece.file) * squareSize),
                top: boardPadding +
                    ((flipped ? 7 - piece.rank : piece.rank) * squareSize),
                width: squareSize,
                height: squareSize,
                child: _buildPuzzlePiece(
                  piece,
                  squareSize: squareSize,
                  pieceSize: pieceSize,
                  onSquareTap: onSquareTap,
                ),
              ),
            for (final piece in pieces)
              if (_boardSquareLabel(piece.file, piece.rank) == selectedSquare)
                Positioned(
                  left: boardPadding +
                      ((flipped ? 7 - piece.file : piece.file) * squareSize),
                  top: boardPadding +
                      ((flipped ? 7 - piece.rank : piece.rank) * squareSize),
                  width: squareSize,
                  height: squareSize,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.18,
                      child: Center(
                        child: Transform.translate(
                          offset: Offset(
                            0,
                            piece.kind == PieceKind.blackPawn ||
                                    piece.kind == PieceKind.whitePawn
                                ? squareSize * 0.06
                                : 0,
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

  Widget _buildPuzzleSquare(
    BuildContext context, {
    required int file,
    required int rank,
    required double squareSize,
    required Map<String, _WorkspaceBoardPiece> currentMap,
  }) {
    final square = _boardSquareLabel(file, rank);
    final isSelected = square == selectedSquare;
    final isTarget = targetSquares.contains(square);
    final isMoveFrom = square == moveFromSquare;
    final isMoveTo = square == moveToSquare;
    final piece = currentMap[square];

    final baseColor = (rank + file).isEven
        ? const Color(0xFFE6D1AE)
        : const Color(0xFFB98B63);
    final overlayColor = isMoveFrom || isMoveTo
        ? (moveAccent ?? const Color(0xFF3FC9BC)).withValues(alpha: 0.44)
        : isSelected
            ? const Color(0xFF3FC9BC).withValues(alpha: 0.34)
            : isTarget
                ? const Color(0xFFFFD166).withValues(alpha: 0.34)
                : null;

    final borderColor = isMoveFrom || isMoveTo
        ? moveAccent ?? const Color(0xFF3FC9BC)
        : isSelected
            ? const Color(0xFF3FC9BC)
            : isTarget
                ? const Color(0xFFFFD166)
                : Colors.transparent;

    final canTap = piece != null || isTarget;

    return DragTarget<String>(
      onWillAcceptWithDetails: (details) =>
          draggableEnabled && details.data != square,
      onAcceptWithDetails: (details) {
        onPieceDrop?.call(details.data, square);
      },
      builder: (context, candidateData, rejectedData) {
        final dropHover = candidateData.isNotEmpty;
        return GestureDetector(
          onTap: canTap ? () => onSquareTap(square) : null,
          child: Stack(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: dropHover
                      ? Color.alphaBlend(
                          const Color(0xFF3FC9BC).withValues(alpha: 0.22),
                          baseColor,
                        )
                      : overlayColor == null
                          ? baseColor
                          : Color.alphaBlend(overlayColor, baseColor),
                  border: Border.all(
                    color: dropHover ? const Color(0xFF3FC9BC) : borderColor,
                    width: isTarget ? 2 : 3,
                  ),
                ),
              ),
              if (isTarget)
                Center(
                  child: Container(
                    width: squareSize * 0.22,
                    height: squareSize * 0.22,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFD166).withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPuzzlePiece(
    _WorkspaceBoardPiece piece, {
    required double squareSize,
    required double pieceSize,
    required void Function(String square) onSquareTap,
  }) {
    final square = _boardSquareLabel(piece.file, piece.rank);
    final pieceWidget = Center(
      child: Transform.translate(
        offset: Offset(
          0,
          piece.kind == PieceKind.blackPawn || piece.kind == PieceKind.whitePawn
              ? squareSize * 0.06
              : 0,
        ),
        child: Image(
          image: piece.asset,
          width: pieceSize,
          height: pieceSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ),
    );

    final tappablePiece = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => onSquareTap(square),
      child: pieceWidget,
    );

    final dropReadyPiece = DragTarget<String>(
      onWillAcceptWithDetails: (details) =>
          draggableEnabled && details.data != square,
      onAcceptWithDetails: (details) {
        onPieceDrop?.call(details.data, square);
      },
      builder: (context, candidateData, rejectedData) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: candidateData.isNotEmpty
                ? Border.all(color: const Color(0xFF3FC9BC), width: 2)
                : null,
          ),
          child: tappablePiece,
        );
      },
    );

    if (!draggableEnabled) {
      return dropReadyPiece;
    }

    return Draggable<String>(
      data: square,
      feedback: SizedBox(
        width: squareSize,
        height: squareSize,
        child: IgnorePointer(child: Opacity(opacity: 0.92, child: pieceWidget)),
      ),
      childWhenDragging: const SizedBox.shrink(),
      onDragStarted: () => onPieceDragStart?.call(square),
      child: dropReadyPiece,
    );
  }
}

String _boardSquareLabel(int file, int rank) {
  return '${String.fromCharCode(97 + file)}${8 - rank}';
}

List<_WorkspaceBoardPiece> _parseWorkspaceBoardPieces(String fen) {
  final placement = fen.split('/');
  final pieces = <_WorkspaceBoardPiece>[];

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
          _WorkspaceBoardPiece(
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

class _WorkspaceBoardPiece {
  const _WorkspaceBoardPiece({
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

enum _BatchAnalysisPreset { light, balanced, deep }

extension on _BatchAnalysisPreset {
  String get label {
    return switch (this) {
      _BatchAnalysisPreset.light => 'Hafif',
      _BatchAnalysisPreset.balanced => 'Dengeli',
      _BatchAnalysisPreset.deep => 'Derin',
    };
  }

  String get description {
    return switch (this) {
      _BatchAnalysisPreset.light => 'Depth 10, MultiPV 1',
      _BatchAnalysisPreset.balanced => 'Depth 14, MultiPV 2',
      _BatchAnalysisPreset.deep => 'Depth 18, MultiPV 3',
    };
  }

  int get depth {
    return switch (this) {
      _BatchAnalysisPreset.light => 10,
      _BatchAnalysisPreset.balanced => 14,
      _BatchAnalysisPreset.deep => 18,
    };
  }

  int get multiPv {
    return switch (this) {
      _BatchAnalysisPreset.light => 1,
      _BatchAnalysisPreset.balanced => 2,
      _BatchAnalysisPreset.deep => 3,
    };
  }
}

class _LibraryWorkspace extends ConsumerStatefulWidget {
  const _LibraryWorkspace({
    super.key,
    required this.recentGames,
    required this.analysisState,
    required this.importMessage,
    required this.importDebugInfo,
    required this.errorMessage,
    required this.onDismissImportMessage,
    required this.onImportGames,
    required this.onCleanupDuplicateGames,
    required this.onRepairGameTextEncoding,
    required this.onImportLichess,
    required this.onImportChessCom,
    required this.onSmartCloudSync,
    required this.onOpenGame,
    required this.onCreateManualGame,
    required this.onAnalyzeGames,
    required this.onStopAnalysis,
  });

  final AsyncValue<List<StoredGame>> recentGames;
  final AnalysisState analysisState;
  final String? importMessage;
  final String? importDebugInfo;
  final String? errorMessage;
  final VoidCallback onDismissImportMessage;
  final Future<void> Function() onImportGames;
  final Future<void> Function() onCleanupDuplicateGames;
  final Future<void> Function() onRepairGameTextEncoding;
  final Future<int> Function(
    String username,
    int maxGames, {
    DateTime? fromDate,
    DateTime? toDate,
    bool ratedOnly,
    Set<String> timeClasses,
  }) onImportLichess;
  final Future<int> Function(
    String username,
    int maxGames, {
    DateTime? fromDate,
    DateTime? toDate,
    bool ratedOnly,
    Set<String> timeClasses,
  }) onImportChessCom;
  final Future<SmartCloudSyncResult> Function({
    required String lichessUsername,
    required String chessComUsername,
    required int lichessMaxGames,
    required int chessComMaxGames,
  }) onSmartCloudSync;
  final Future<void> Function(StoredGame game) onOpenGame;
  final Future<void> Function() onCreateManualGame;
  final Future<void> Function(
    List<StoredGame> games, {
    required int depth,
    required int multiPv,
    required bool onlyUnanalyzed,
    required bool protectSystem,
  }) onAnalyzeGames;
  final Future<void> Function() onStopAnalysis;

  @override
  ConsumerState<_LibraryWorkspace> createState() => _LibraryWorkspaceState();
}

class _LibraryWorkspaceState extends ConsumerState<_LibraryWorkspace> {
  static const int _pageSize = 15;
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _countController =
      TextEditingController(text: '20');
  final TextEditingController _chessComUsernameController =
      TextEditingController();
  final TextEditingController _chessComCountController =
      TextEditingController(text: '20');
  final TextEditingController _lichessFromDateController =
      TextEditingController();
  final TextEditingController _lichessToDateController =
      TextEditingController();
  final TextEditingController _chessComFromDateController =
      TextEditingController();
  final TextEditingController _chessComToDateController =
      TextEditingController();
  final TextEditingController _gamesSearchController = TextEditingController();
  final TextEditingController _gamesFromDateController = TextEditingController();
  final TextEditingController _gamesToDateController = TextEditingController();
  int _tabIndex = 0;
  int _localPageIndex = 0;
  int _lichessPageIndex = 0;
  int _chessComPageIndex = 0;
  bool _isImporting = false;
  bool _isChessComImporting = false;
  bool _lichessRatedOnly = false;
  bool _chessComRatedOnly = false;
  final Set<String> _lichessTimeClasses = <String>{};
  final Set<String> _chessComTimeClasses = <String>{};
  String? _importMessage;
  String? _chessComImportMessage;
  final Set<int> _selectedGameIds = <int>{};
  _BatchAnalysisPreset _batchPreset = _BatchAnalysisPreset.balanced;
  bool _onlyUnanalyzed = false;
  bool _protectSystem = true;
  bool _showGameFilters = false;
  bool _showBatchTools = false;
  _DesktopGameSearchField _gameSearchField = _DesktopGameSearchField.all;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_loadCloudDefaults);
  }

  @override
  void didUpdateWidget(covariant _LibraryWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hasNewLocalImportMessage =
        oldWidget.importMessage != widget.importMessage &&
            (widget.importMessage ?? '').trim().isNotEmpty;
    final hasNewLocalError =
        oldWidget.errorMessage != widget.errorMessage &&
            (widget.errorMessage ?? '').trim().isNotEmpty;
    if (hasNewLocalImportMessage || hasNewLocalError) {
      setState(() {
        _tabIndex = 0;
        _localPageIndex = 0;
      });
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _countController.dispose();
    _chessComUsernameController.dispose();
    _chessComCountController.dispose();
    _lichessFromDateController.dispose();
    _lichessToDateController.dispose();
    _chessComFromDateController.dispose();
    _chessComToDateController.dispose();
    _gamesSearchController.dispose();
    _gamesFromDateController.dispose();
    _gamesToDateController.dispose();
    super.dispose();
  }

  Future<void> _loadCloudDefaults() async {
    final defaults =
        await ref.read(analysisProvider.notifier).loadCloudImportPreferences();
    if (!mounted) {
      return;
    }
    setState(() {
      if (_usernameController.text.trim().isEmpty) {
        _usernameController.text = defaults.lichessUsername ?? '';
      }
      if (_chessComUsernameController.text.trim().isEmpty) {
        _chessComUsernameController.text = defaults.chessComUsername ?? '';
      }
      _countController.text = defaults.lichessMaxGames.toString();
      _chessComCountController.text = defaults.chessComMaxGames.toString();
    });
  }

  Future<void> _runLichessImport() async {
    final username = _usernameController.text.trim();
    final maxGames = int.tryParse(_countController.text.trim()) ?? 20;
    final fromDate = _parseImportDate(_lichessFromDateController.text);
    final toDate = _parseImportDate(_lichessToDateController.text);
    if (username.isEmpty) {
      return;
    }

    setState(() {
      _isImporting = true;
      _importMessage = null;
    });

    try {
      final importedCount = await widget.onImportLichess(
        username,
        maxGames.clamp(1, 100),
        fromDate: fromDate,
        toDate: toDate,
        ratedOnly: _lichessRatedOnly,
        timeClasses: _lichessTimeClasses,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _tabIndex = 1;
        _isImporting = false;
        _importMessage =
            '$username icin $importedCount oyun Lichess\'ten ice aktarıldi.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isImporting = false;
        _importMessage = error.toString();
      });
    }
  }

  Future<void> _runChessComImport() async {
    final username = _chessComUsernameController.text.trim();
    final maxGames = int.tryParse(_chessComCountController.text.trim()) ?? 20;
    final fromDate = _parseImportDate(_chessComFromDateController.text);
    final toDate = _parseImportDate(_chessComToDateController.text);
    if (username.isEmpty) {
      return;
    }

    setState(() {
      _isChessComImporting = true;
      _chessComImportMessage = null;
    });

    try {
      final importedCount = await widget.onImportChessCom(
        username,
        maxGames.clamp(1, 100),
        fromDate: fromDate,
        toDate: toDate,
        ratedOnly: _chessComRatedOnly,
        timeClasses: _chessComTimeClasses,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _tabIndex = 2;
        _isChessComImporting = false;
        _chessComImportMessage =
            '$username icin $importedCount oyun Chess.com\'dan ice aktarildi.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isChessComImporting = false;
        _chessComImportMessage = error.toString();
      });
    }
  }

  Future<void> _runSmartCloudImport() async {
    final lichessUsername = _usernameController.text.trim();
    final chessComUsername = _chessComUsernameController.text.trim();
    if (lichessUsername.isEmpty && chessComUsername.isEmpty) {
      return;
    }

    final lichessMax = int.tryParse(_countController.text.trim()) ?? 20;
    final chessComMax =
        int.tryParse(_chessComCountController.text.trim()) ?? 20;

    setState(() {
      _isImporting = true;
      _isChessComImporting = true;
      _importMessage = null;
      _chessComImportMessage = null;
    });
    final result = await widget.onSmartCloudSync(
      lichessUsername: lichessUsername,
      chessComUsername: chessComUsername,
      lichessMaxGames: lichessMax.clamp(1, 100),
      chessComMaxGames: chessComMax.clamp(1, 100),
    );

    if (!mounted) {
      return;
    }
    final detail = result.notes.isEmpty ? '' : ' ${result.notes.join(' | ')}';
    setState(() {
      _isImporting = false;
      _isChessComImporting = false;
      _tabIndex = 0;
      _importMessage = '${result.summary}.$detail';
      _chessComImportMessage = '${result.summary}.$detail';
    });
  }

  Future<void> _runSmartCloudImportFromSaved() async {
    final controller = ref.read(analysisProvider.notifier);
    final defaults = await controller.loadCloudImportPreferences();
    final hasUsernames = (defaults.lichessUsername?.isNotEmpty ?? false) ||
        (defaults.chessComUsername?.isNotEmpty ?? false);
    if (!hasUsernames) {
      if (!mounted) {
        return;
      }
      setState(() {
        _importMessage =
            'Kayitli kullanici adi yok. Once Akilli senkron ile hesaplari kaydedin.';
      });
      return;
    }

    setState(() {
      _isImporting = true;
      _isChessComImporting = true;
      _importMessage = null;
      _chessComImportMessage = null;
    });

    final result = await controller.runSmartCloudSyncWithSavedPreferences();
    if (!mounted) {
      return;
    }
    final detail = result.notes.isEmpty ? '' : ' ${result.notes.join(' | ')}';
    setState(() {
      _isImporting = false;
      _isChessComImporting = false;
      _tabIndex = 0;
      _importMessage = '${result.summary}.$detail';
      _chessComImportMessage = '${result.summary}.$detail';
    });
  }

  Future<void> _runBatchAnalysis(List<StoredGame> games) {
    return widget.onAnalyzeGames(
      games,
      depth: _batchPreset.depth,
      multiPv: _batchPreset.multiPv,
      onlyUnanalyzed: _onlyUnanalyzed,
      protectSystem: _protectSystem,
    );
  }

  void _toggleTimeClass(Set<String> values, String value) {
    if (values.contains(value)) {
      values.remove(value);
    } else {
      values.add(value);
    }
  }

  DateTime? _parseImportDate(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final normalized = trimmed.replaceAll('.', '-').replaceAll('/', '-');
    return DateTime.tryParse(normalized);
  }

  @override
  Widget build(BuildContext context) {
    final lichessGames = ref.watch(recentLichessGamesProvider);
    final chessComGames = ref.watch(recentChessComGamesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (widget.analysisState.isAnalyzing) ...[
          InfoBar(
            title: Text(
              widget.analysisState.analysisStepLabel ??
                  'Toplu analiz calisiyor',
            ),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.analysisState.isBatchAnalyzing)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ProgressBar(
                      value: widget.analysisState.overallAnalysisProgress,
                    ),
                  ),
                if (widget.analysisState.isBatchAnalyzing)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Toplam %${widget.analysisState.overallAnalysisProgressPercent ?? 0} • Oyun ${widget.analysisState.batchAnalysisCurrentGame}/${widget.analysisState.batchAnalysisTotalGames}',
                    ),
                  ),
              ],
            ),
            severity: InfoBarSeverity.info,
            action: Button(
              onPressed: widget.onStopAnalysis,
              child: const Text('Durdur'),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Expanded(
          child: _PanelCard(
            child: TabView(
              currentIndex: _tabIndex,
              onChanged: (index) => setState(() => _tabIndex = index),
              tabs: [
                Tab(
                  text: const Text('Yerel'),
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.importMessage != null) ...[
                        InfoBar(
                          title: Text(widget.importMessage!),
                          severity: InfoBarSeverity.success,
                          action: IconButton(
                            icon: const Icon(FluentIcons.chrome_close),
                            onPressed: widget.onDismissImportMessage,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (widget.errorMessage != null) ...[
                        InfoBar(
                          title: Text(widget.errorMessage!),
                          severity: InfoBarSeverity.error,
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (widget.importDebugInfo != null) ...[
                        InfoLabel(
                          label: 'Import debug',
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: FluentTheme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.white.withValues(alpha: 0.02)
                                  : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: FluentTheme.of(context).brightness ==
                                        Brightness.dark
                                    ? Colors.white.withValues(alpha: 0.06)
                                    : const Color(0xFFD6DAE1),
                              ),
                            ),
                            child: SelectableText(
                              widget.importDebugInfo!,
                              style: FluentTheme.of(context)
                                  .typography
                                  .body
                                  ?.copyWith(
                                    fontFamily: 'Consolas',
                                    height: 1.35,
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: FluentTheme.of(context).brightness ==
                                  Brightness.dark
                              ? Colors.white.withValues(alpha: 0.03)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: FluentTheme.of(context).brightness ==
                                    Brightness.dark
                                ? Colors.white.withValues(alpha: 0.08)
                                : const Color(0xFFD6DAE1),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                SizedBox(
                                  width: 520,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Yerel ice aktarma',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'PGN veya CBH dosyalarini kutuphaneye al, istersen ayni yerden tahtada yeni oyun baslat.',
                                        style: FluentTheme.of(context)
                                            .typography
                                            .body
                                            ?.copyWith(
                                              color: FluentTheme.of(context)
                                                  .inactiveColor,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                FilledButton(
                                  onPressed: widget.onImportGames,
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(FluentIcons.folder_open, size: 14),
                                      SizedBox(width: 8),
                                      Text('PGN/CBH Ac'),
                                    ],
                                  ),
                                ),
                                Button(
                                  onPressed: widget.onCreateManualGame,
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        FluentIcons.edit_create,
                                        size: 14,
                                      ),
                                      SizedBox(width: 8),
                                      Text('Tahtada oyna'),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: _buildGameTable(
                          widget.recentGames,
                          emptyText: 'Kayitli yerel oyun bulunmuyor.',
                          tabIndex: 0,
                          localOnly: true,
                        ),
                      ),
                    ],
                  ),
                ),
                Tab(
                  text: const Text('Lichess'),
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        children: [
                          SizedBox(
                            width: 220,
                            child: TextBox(
                              controller: _usernameController,
                              placeholder: 'Lichess kullanici adi',
                            ),
                          ),
                          SizedBox(
                            width: 100,
                            child: TextBox(
                              controller: _countController,
                              placeholder: 'Oyun',
                            ),
                          ),
                          FilledButton(
                            onPressed: _isImporting ? null : _runLichessImport,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_isImporting)
                                  const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: ProgressRing(strokeWidth: 2),
                                  )
                                else
                                  const Icon(FluentIcons.cloud_download,
                                      size: 14),
                                const SizedBox(width: 8),
                                const Text('Lichess ice aktar'),
                              ],
                            ),
                          ),
                          Button(
                            onPressed: (_isImporting || _isChessComImporting)
                                ? null
                                : _runSmartCloudImport,
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(FluentIcons.sync_status, size: 14),
                                SizedBox(width: 8),
                                Text('Akilli senkron'),
                              ],
                            ),
                          ),
                          Button(
                            onPressed: (_isImporting || _isChessComImporting)
                                ? null
                                : _runSmartCloudImportFromSaved,
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(FluentIcons.history, size: 14),
                                SizedBox(width: 8),
                                Text('Hizli tekrar'),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 120,
                            child: TextBox(
                              controller: _lichessFromDateController,
                              placeholder: 'Baslangic 2026-03-01',
                            ),
                          ),
                          SizedBox(
                            width: 120,
                            child: TextBox(
                              controller: _lichessToDateController,
                              placeholder: 'Bitis 2026-03-31',
                            ),
                          ),
                          Checkbox(
                            checked: _lichessRatedOnly,
                            onChanged: (value) => setState(
                              () => _lichessRatedOnly = value ?? false,
                            ),
                            content: const Text('Sadece rated'),
                          ),
                          _SpeedFilterButton(
                            label: 'Blitz',
                            selected: _lichessTimeClasses.contains('blitz'),
                            onPressed: () => setState(() {
                              _toggleTimeClass(_lichessTimeClasses, 'blitz');
                            }),
                          ),
                          _SpeedFilterButton(
                            label: 'Rapid',
                            selected: _lichessTimeClasses.contains('rapid'),
                            onPressed: () => setState(() {
                              _toggleTimeClass(_lichessTimeClasses, 'rapid');
                            }),
                          ),
                          _SpeedFilterButton(
                            label: 'Classical',
                            selected: _lichessTimeClasses.contains('classical'),
                            onPressed: () => setState(() {
                              _toggleTimeClass(
                                _lichessTimeClasses,
                                'classical',
                              );
                            }),
                          ),
                        ],
                      ),
                      if (_importMessage != null) ...[
                        const SizedBox(height: 10),
                        InfoBar(
                          title: Text(_importMessage!),
                          severity: _importMessage!.contains('ice aktarıldi')
                              ? InfoBarSeverity.success
                              : InfoBarSeverity.info,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Expanded(
                        child: _buildGameTable(
                          lichessGames,
                          emptyText:
                              'Henuz Lichess oyunu yok. Kullanici adi girip oyunlari ice aktarabilirsiniz.',
                          tabIndex: 1,
                          showSourceDetails: true,
                        ),
                      ),
                    ],
                  ),
                ),
                Tab(
                  text: const Text('Chess.com'),
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        children: [
                          SizedBox(
                            width: 220,
                            child: TextBox(
                              controller: _chessComUsernameController,
                              placeholder: 'Chess.com kullanici adi',
                            ),
                          ),
                          SizedBox(
                            width: 100,
                            child: TextBox(
                              controller: _chessComCountController,
                              placeholder: 'Oyun',
                            ),
                          ),
                          FilledButton(
                            onPressed: _isChessComImporting
                                ? null
                                : _runChessComImport,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_isChessComImporting)
                                  const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: ProgressRing(strokeWidth: 2),
                                  )
                                else
                                  const Icon(
                                    FluentIcons.cloud_download,
                                    size: 14,
                                  ),
                                const SizedBox(width: 8),
                                const Text('Chess.com ice aktar'),
                              ],
                            ),
                          ),
                          Button(
                            onPressed: (_isImporting || _isChessComImporting)
                                ? null
                                : _runSmartCloudImport,
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(FluentIcons.sync_status, size: 14),
                                SizedBox(width: 8),
                                Text('Akilli senkron'),
                              ],
                            ),
                          ),
                          Button(
                            onPressed: (_isImporting || _isChessComImporting)
                                ? null
                                : _runSmartCloudImportFromSaved,
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(FluentIcons.history, size: 14),
                                SizedBox(width: 8),
                                Text('Hizli tekrar'),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 120,
                            child: TextBox(
                              controller: _chessComFromDateController,
                              placeholder: 'Baslangic 2026-03-01',
                            ),
                          ),
                          SizedBox(
                            width: 120,
                            child: TextBox(
                              controller: _chessComToDateController,
                              placeholder: 'Bitis 2026-03-31',
                            ),
                          ),
                          Checkbox(
                            checked: _chessComRatedOnly,
                            onChanged: (value) => setState(
                              () => _chessComRatedOnly = value ?? false,
                            ),
                            content: const Text('Sadece rated'),
                          ),
                          _SpeedFilterButton(
                            label: 'Blitz',
                            selected: _chessComTimeClasses.contains('blitz'),
                            onPressed: () => setState(() {
                              _toggleTimeClass(_chessComTimeClasses, 'blitz');
                            }),
                          ),
                          _SpeedFilterButton(
                            label: 'Rapid',
                            selected: _chessComTimeClasses.contains('rapid'),
                            onPressed: () => setState(() {
                              _toggleTimeClass(_chessComTimeClasses, 'rapid');
                            }),
                          ),
                          _SpeedFilterButton(
                            label: 'Classical',
                            selected:
                                _chessComTimeClasses.contains('classical'),
                            onPressed: () => setState(() {
                              _toggleTimeClass(
                                _chessComTimeClasses,
                                'classical',
                              );
                            }),
                          ),
                        ],
                      ),
                      if (_chessComImportMessage != null) ...[
                        const SizedBox(height: 10),
                        InfoBar(
                          title: Text(_chessComImportMessage!),
                          severity:
                              _chessComImportMessage!.contains('ice aktarildi')
                                  ? InfoBarSeverity.success
                                  : InfoBarSeverity.info,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Expanded(
                        child: _buildGameTable(
                          chessComGames,
                          emptyText:
                              'Henuz Chess.com oyunu yok. Kullanici adi girip oyunlari ice aktarabilirsiniz.',
                          tabIndex: 2,
                          showSourceDetails: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGameTable(
    AsyncValue<List<StoredGame>> gamesValue, {
    required String emptyText,
    required int tabIndex,
    bool showSourceDetails = false,
    bool localOnly = false,
  }) {
    return gamesValue.when(
      data: (games) {
        final searchQuery = _gamesSearchController.text.trim().toLowerCase();
        final fromDate = _parseGameFilterDate(_gamesFromDateController.text);
        final toDate = _parseGameFilterDate(_gamesToDateController.text);
        final sourceFilteredGames = localOnly
            ? games
                .where((game) => !game.isLichessGame && !game.isChessComGame)
                .toList()
            : games;
        final filteredGames = sourceFilteredGames
            .where(
              (game) => _matchesGameSearch(
                game,
                query: searchQuery,
                field: _gameSearchField,
                fromDate: fromDate,
                toDate: toDate,
              ),
            )
            .toList();
        final totalPages = filteredGames.isEmpty
            ? 1
            : (filteredGames.length / _pageSize).ceil();
        final pageIndex = _pageIndexForTab(tabIndex).clamp(0, totalPages - 1);
        if (pageIndex != _pageIndexForTab(tabIndex)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() => _setPageIndexForTab(tabIndex, pageIndex));
            }
          });
        }
        final start = pageIndex * _pageSize;
        final end = (start + _pageSize).clamp(0, filteredGames.length);
        final visibleGames = filteredGames.sublist(start, end);
        final filteredKeys = filteredGames.map(_gameSelectionKey).toSet();
        final visibleKeys = visibleGames.map(_gameSelectionKey).toSet();
        final selectedFilteredCount =
            filteredKeys.where(_selectedGameIds.contains).length;
        final selectedVisibleCount =
            visibleKeys.where(_selectedGameIds.contains).length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 420,
              child: TextBox(
                controller: _gamesSearchController,
                placeholder:
                    'Oyuncu, acilis, ECO, sonuc veya turnuvaya gore ara',
                prefix: const Padding(
                  padding: EdgeInsets.only(left: 10),
                  child: Icon(FluentIcons.search),
                ),
                suffix: searchQuery.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(FluentIcons.chrome_close),
                        onPressed: () => setState(() {
                          _gamesSearchController.clear();
                          _setPageIndexForTab(tabIndex, 0);
                        }),
                      ),
                onChanged: (_) => setState(() {
                  _setPageIndexForTab(tabIndex, 0);
                }),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Toplam ${filteredGames.length} oyun • Sayfa ${pageIndex + 1}/$totalPages',
                ),
                if (searchQuery.isNotEmpty || fromDate != null || toDate != null)
                  Text('Arama sonucu: ${filteredGames.length}'),
                if (selectedFilteredCount > 0)
                  Text('$selectedFilteredCount oyun secili'),
                Button(
                  onPressed: () => setState(() {
                    _showGameFilters = !_showGameFilters;
                  }),
                  child: Text(_showGameFilters
                      ? 'Filtreleri gizle'
                      : 'Filtreleri goster'),
                ),
                Button(
                  onPressed: () => setState(() {
                    _showBatchTools = !_showBatchTools;
                  }),
                  child: Text(_showBatchTools
                      ? 'Toplu islemleri gizle'
                      : 'Toplu islemleri goster'),
                ),
                Button(
                  onPressed: tabIndex != 0 || widget.analysisState.isAnalyzing
                      ? null
                      : widget.onCleanupDuplicateGames,
                  child: const Text('Ayni oyunlari temizle'),
                ),
                Button(
                  onPressed: tabIndex != 0 || widget.analysisState.isAnalyzing
                      ? null
                      : widget.onRepairGameTextEncoding,
                  child: const Text('Turkce karakterleri duzelt'),
                ),
              ],
            ),
            if (_showGameFilters) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _DesktopGameSearchField.values
                    .map(
                      (field) => Button(
                        onPressed: () => setState(() {
                          _gameSearchField = field;
                          _setPageIndexForTab(tabIndex, 0);
                        }),
                        style: ButtonStyle(
                          backgroundColor: WidgetStatePropertyAll(
                            _gameSearchField == field
                                ? const Color(0xFF213836)
                                : const Color(0xFF2A2A2A),
                          ),
                          foregroundColor: WidgetStatePropertyAll(
                            _gameSearchField == field
                                ? const Color(0xFFB7F0EA)
                                : const Color(0xFFE8E8E8),
                          ),
                        ),
                        child: Text(
                          switch (field) {
                            _DesktopGameSearchField.all => 'Tum alanlar',
                            _DesktopGameSearchField.white => 'Beyaz',
                            _DesktopGameSearchField.black => 'Siyah',
                            _DesktopGameSearchField.opening => 'Acilis',
                            _DesktopGameSearchField.eco => 'ECO',
                            _DesktopGameSearchField.tournament => 'Turnuva',
                          },
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 170,
                    child: TextBox(
                      controller: _gamesFromDateController,
                      placeholder: 'Tarih baslangic',
                      onChanged: (_) => setState(() {
                        _setPageIndexForTab(tabIndex, 0);
                      }),
                    ),
                  ),
                  SizedBox(
                    width: 170,
                    child: TextBox(
                      controller: _gamesToDateController,
                      placeholder: 'Tarih bitis',
                      onChanged: (_) => setState(() {
                        _setPageIndexForTab(tabIndex, 0);
                      }),
                    ),
                  ),
                  Button(
                    onPressed: () => setState(
                      () => _applyQuickDateFilter(
                        _DesktopQuickDateFilter.last7Days,
                        tabIndex,
                      ),
                    ),
                    child: const Text('Son 7 gun'),
                  ),
                  Button(
                    onPressed: () => setState(
                      () => _applyQuickDateFilter(
                        _DesktopQuickDateFilter.last30Days,
                        tabIndex,
                      ),
                    ),
                    child: const Text('Son 30 gun'),
                  ),
                  Button(
                    onPressed: () => setState(
                      () => _applyQuickDateFilter(
                        _DesktopQuickDateFilter.thisMonth,
                        tabIndex,
                      ),
                    ),
                    child: const Text('Bu ay'),
                  ),
                  Button(
                    onPressed: () => setState(
                      () => _applyQuickDateFilter(
                        _DesktopQuickDateFilter.clear,
                        tabIndex,
                      ),
                    ),
                    child: const Text('Temizle'),
                  ),
                ],
              ),
            ],
            if (_showBatchTools) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 176,
                    child: ComboBox<_BatchAnalysisPreset>(
                      value: _batchPreset,
                      items: _BatchAnalysisPreset.values
                          .map(
                            (preset) => ComboBoxItem<_BatchAnalysisPreset>(
                              value: preset,
                              child: Text(
                                '${preset.label} • ${preset.description}',
                              ),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: widget.analysisState.isAnalyzing
                          ? null
                          : (value) {
                              if (value == null) {
                                return;
                              }
                              setState(() => _batchPreset = value);
                            },
                    ),
                  ),
                  ToggleSwitch(
                    checked: _onlyUnanalyzed,
                    onChanged: widget.analysisState.isAnalyzing
                        ? null
                        : (value) => setState(() => _onlyUnanalyzed = value),
                    content: const Text('Sadece analizsizler'),
                  ),
                  ToggleSwitch(
                    checked: _protectSystem,
                    onChanged: widget.analysisState.isAnalyzing
                        ? null
                        : (value) => setState(() => _protectSystem = value),
                    content: const Text('Sistem korumasi'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                Button(
                  onPressed:
                      filteredGames.isEmpty || widget.analysisState.isAnalyzing
                          ? null
                          : () => setState(
                                () => _selectAllGames(
                                  filteredGames,
                                  selectedFilteredCount != filteredGames.length,
                                ),
                              ),
                  child: Text(
                    selectedFilteredCount == filteredGames.length
                        ? 'Tumunu kaldir'
                        : 'Tumunu sec',
                  ),
                ),
                Button(
                  onPressed:
                      visibleGames.isEmpty || widget.analysisState.isAnalyzing
                          ? null
                          : () => setState(
                                () => _selectVisibleGames(
                                  visibleGames,
                                  selectedVisibleCount != visibleGames.length,
                                ),
                              ),
                  child: Text(
                    selectedVisibleCount == visibleGames.length
                        ? 'Sayfadakileri kaldir'
                        : 'Sayfadakileri sec',
                  ),
                ),
                Button(
                  onPressed: _selectedGameIds.isEmpty ||
                          widget.analysisState.isAnalyzing
                      ? null
                      : () => setState(_selectedGameIds.clear),
                  child: const Text('Secimi temizle'),
                ),
                Button(
                  onPressed: selectedFilteredCount == 0 ||
                          widget.analysisState.isAnalyzing
                      ? null
                      : () async {
                          final selected = filteredGames
                              .where((game) => _selectedGameIds.contains(
                                    _gameSelectionKey(game),
                                  ))
                              .toList();
                          if (selected.isEmpty) {
                            return;
                          }
                          await _runBatchAnalysis(selected);
                        },
                  child: const Text('Secili oyunlari analiz et'),
                ),
                Button(
                  onPressed: selectedFilteredCount == 0 ||
                          widget.analysisState.isAnalyzing
                      ? null
                      : () async {
                          final selected = filteredGames
                              .where((game) => _selectedGameIds.contains(
                                    _gameSelectionKey(game),
                                  ))
                              .toList();
                          if (selected.isEmpty) {
                            return;
                          }
                          await widget.onOpenGame(selected.first);
                        },
                  child: const Text('Secili ilk oyunu ac'),
                ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Expanded(
              child: filteredGames.isEmpty
                  ? Center(
                      child: Text(
                        searchQuery.isNotEmpty ||
                                fromDate != null ||
                                toDate != null
                            ? 'Arama sonucu bulunamadi. Farkli bir oyuncu, acilis veya tarih araligi deneyin.'
                            : emptyText,
                      ),
                    )
                  : Container(
                      decoration: BoxDecoration(
                        color: FluentTheme.of(context).brightness ==
                                Brightness.dark
                            ? Colors.white.withValues(alpha: 0.02)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color:
                              FluentTheme.of(context).brightness == Brightness.dark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : const Color(0xFFD6DAE1),
                        ),
                      ),
                      child: Column(
                        children: [
                          _GameTableHeader(showSourceDetails: showSourceDetails),
                          Expanded(
                            child: ListView.separated(
                              physics: const ClampingScrollPhysics(),
                              itemCount: visibleGames.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox.shrink(),
                              itemBuilder: (context, index) {
                                final game = visibleGames[index];
                                return _GameTableRow(
                                  game: game,
                                  rowIndex: index,
                                  selected: _selectedGameIds.contains(
                                    _gameSelectionKey(game),
                                  ),
                                  showSourceDetails: showSourceDetails,
                                  onSelected: (value) => setState(
                                    () => _toggleSelection(game, value),
                                  ),
                                  onOpen: () => widget.onOpenGame(game),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Button(
                  onPressed: pageIndex <= 0
                      ? null
                      : () => setState(
                            () => _setPageIndexForTab(tabIndex, pageIndex - 1),
                          ),
                  child: const Text('Onceki'),
                ),
                const SizedBox(width: 8),
                Button(
                  onPressed: pageIndex >= totalPages - 1
                      ? null
                      : () => setState(
                            () => _setPageIndexForTab(tabIndex, pageIndex + 1),
                          ),
                  child: const Text('Sonraki'),
                ),
              ],
            ),
          ],
        );
      },
      error: (error, _) => Center(child: Text(error.toString())),
      loading: () => const Center(child: ProgressRing()),
    );
  }

  int _pageIndexForTab(int tabIndex) {
    return switch (tabIndex) {
      0 => _localPageIndex,
      1 => _lichessPageIndex,
      2 => _chessComPageIndex,
      _ => 0,
    };
  }

  void _setPageIndexForTab(int tabIndex, int value) {
    switch (tabIndex) {
      case 0:
        _localPageIndex = value;
        return;
      case 1:
        _lichessPageIndex = value;
        return;
      case 2:
        _chessComPageIndex = value;
        return;
      default:
        return;
    }
  }

  int _gameSelectionKey(StoredGame game) =>
      game.id ?? Object.hash(game.title, game.createdAt?.toIso8601String());

  DateTime? _parseGameFilterDate(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final normalized = trimmed.replaceAll('/', '.').replaceAll('-', '.');
    final parts = normalized.split('.');
    if (parts.length != 3) {
      return null;
    }
    final first = int.tryParse(parts[0]);
    final second = int.tryParse(parts[1]);
    final third = int.tryParse(parts[2]);
    if (first == null || second == null || third == null) {
      return null;
    }
    if (parts[0].length == 4) {
      return DateTime(first, second, third);
    }
    return DateTime(third, second, first);
  }

  bool _matchesGameSearch(
    StoredGame game, {
    required String query,
    required _DesktopGameSearchField field,
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    final dateLabel = game.createdAt == null
        ? ''
        : '${game.createdAt!.day.toString().padLeft(2, '0')}.${game.createdAt!.month.toString().padLeft(2, '0')}.${game.createdAt!.year}';
    if (fromDate != null &&
        (game.createdAt == null ||
            game.createdAt!.isBefore(
              DateTime(fromDate.year, fromDate.month, fromDate.day),
            ))) {
      return false;
    }
    if (toDate != null &&
        (game.createdAt == null ||
            game.createdAt!.isAfter(
              DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59),
            ))) {
      return false;
    }
    if (query.isEmpty) {
      return true;
    }
    final haystack = switch (field) {
      _DesktopGameSearchField.all => <String>[
          game.localizedTitle,
          game.whitePlayer,
          game.blackPlayer,
          game.result ?? '',
          game.headers['Event'] ?? '',
          game.headers['Site'] ?? '',
          game.opening?.localizedDisplayName ?? '',
          game.opening?.eco ?? '',
          game.isLichessGame ? 'lichess' : '',
          game.isChessComGame ? 'chess.com chesscom' : '',
          dateLabel,
        ].join(' '),
      _DesktopGameSearchField.white => game.whitePlayer,
      _DesktopGameSearchField.black => game.blackPlayer,
      _DesktopGameSearchField.opening => game.opening?.localizedDisplayName ?? '',
      _DesktopGameSearchField.eco => game.opening?.eco ?? '',
      _DesktopGameSearchField.tournament => game.headers['Event'] ?? '',
    }.toLowerCase();
    return haystack.contains(query);
  }

  String _formatFilterDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day.$month.${date.year}';
  }

  void _applyQuickDateFilter(_DesktopQuickDateFilter filter, int tabIndex) {
    final now = DateTime.now();
    switch (filter) {
      case _DesktopQuickDateFilter.last7Days:
        _gamesFromDateController.text =
            _formatFilterDate(now.subtract(const Duration(days: 7)));
        _gamesToDateController.text = _formatFilterDate(now);
        break;
      case _DesktopQuickDateFilter.last30Days:
        _gamesFromDateController.text =
            _formatFilterDate(now.subtract(const Duration(days: 30)));
        _gamesToDateController.text = _formatFilterDate(now);
        break;
      case _DesktopQuickDateFilter.thisMonth:
        _gamesFromDateController.text =
            _formatFilterDate(DateTime(now.year, now.month, 1));
        _gamesToDateController.text = _formatFilterDate(now);
        break;
      case _DesktopQuickDateFilter.clear:
        _gamesFromDateController.clear();
        _gamesToDateController.clear();
        break;
    }
    _setPageIndexForTab(tabIndex, 0);
  }

  void _toggleSelection(StoredGame game, bool selected) {
    final key = _gameSelectionKey(game);
    if (selected) {
      _selectedGameIds.add(key);
    } else {
      _selectedGameIds.remove(key);
    }
  }

  void _selectVisibleGames(List<StoredGame> games, bool selected) {
    for (final game in games) {
      _toggleSelection(game, selected);
    }
  }

  void _selectAllGames(List<StoredGame> games, bool selected) {
    for (final game in games) {
      _toggleSelection(game, selected);
    }
  }
}

class _ArchiveTableHeader extends StatelessWidget {
  const _ArchiveTableHeader({
    this.showStatus = false,
  });

  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final textStyle = FluentTheme.of(context).typography.caption?.copyWith(
          color: isDark ? const Color(0xFF9F9F9F) : const Color(0xFF667085),
          fontWeight: FontWeight.w700,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          const Expanded(flex: 4, child: Text('Oyun')),
          const SizedBox(width: 12),
          const Expanded(flex: 3, child: Text('Acilis')),
          const SizedBox(width: 12),
          if (showStatus) ...[
            const Expanded(flex: 2, child: Text('Durum')),
            const SizedBox(width: 12),
          ],
          const Expanded(flex: 2, child: Text('Tarih')),
          const SizedBox(width: 12),
          const SizedBox(width: 70, child: Text('Islem')),
        ].map((widget) {
          if (widget is Text) {
            return DefaultTextStyle(
              style: textStyle ?? const TextStyle(),
              child: widget,
            );
          }
          return widget;
        }).toList(),
      ),
    );
  }
}

class _SpeedFilterButton extends StatelessWidget {
  const _SpeedFilterButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Button(
      style: ButtonStyle(
        backgroundColor: WidgetStatePropertyAll(
          selected ? const Color(0xFF213836) : const Color(0xFF2A2A2A),
        ),
        foregroundColor: WidgetStatePropertyAll(
          selected ? const Color(0xFFB7F0EA) : const Color(0xFFE8E8E8),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

class _ArchiveFilterChip extends StatelessWidget {
  const _ArchiveFilterChip({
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
              : (isDark ? const Color(0xFF343434) : const Color(0xFFF8FAFC)),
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
                  ? (isDark ? const Color(0xFF3FC9BC) : const Color(0xFF0F766E))
                  : (isDark ? null : const Color(0xFF475467)),
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
      ),
    );
  }
}

class _ArchiveGameRow extends StatelessWidget {
  const _ArchiveGameRow({
    required this.game,
    required this.isCurrent,
    required this.statusLabel,
    required this.onOpen,
    required this.actionLabel,
  });

  final StoredGame game;
  final bool isCurrent;
  final String statusLabel;
  final VoidCallback onOpen;
  final String actionLabel;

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
            : (isDark ? const Color(0xFF343434) : const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isCurrent
              ? const Color(0xFF3FC9BC)
              : (isDark ? const Color(0xFF3A3A3A) : const Color(0xFFD6DAE1)),
        ),
      ),
      child: Row(
        children: [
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
              statusLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FluentTheme.of(context).typography.caption?.copyWith(
                    color: isCurrent
                        ? (isDark
                            ? const Color(0xFF3FC9BC)
                            : const Color(0xFF0F766E))
                        : (isDark
                            ? const Color(0xFFD2D2D2)
                            : const Color(0xFF667085)),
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
            width: 70,
            child: Button(
              onPressed: onOpen,
              child: Text(actionLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class _GameTableHeader extends StatelessWidget {
  const _GameTableHeader({required this.showSourceDetails});

  final bool showSourceDetails;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final textStyle = FluentTheme.of(context).typography.caption?.copyWith(
          color: isDark ? const Color(0xFFD0D5DD) : const Color(0xFF475467),
          fontWeight: FontWeight.w700,
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF313131) : const Color(0xFFF2F4F7),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
        border: Border.all(
          color: isDark ? const Color(0xFF404040) : const Color(0xFFD6DAE1),
        ),
      ),
      child: Row(
        children: [
          _GameGridCell(
            width: 46,
            text: 'Sec',
            header: true,
            isFirst: true,
            textStyle: textStyle,
          ),
          _GameGridCell(
            flex: 4,
            text: 'Oyun',
            header: true,
            textStyle: textStyle,
          ),
          _GameGridCell(
            flex: 2,
            text: showSourceDetails ? 'Oyuncular' : 'Acilis',
            header: true,
            textStyle: textStyle,
          ),
          _GameGridCell(
            width: 64,
            text: 'Sonuc',
            header: true,
            textStyle: textStyle,
          ),
          _GameGridCell(
            width: 84,
            text: 'Tarih',
            header: true,
            textStyle: textStyle,
          ),
          _GameGridCell(
            width: 68,
            text: 'Ac',
            header: true,
            isLast: true,
            textStyle: textStyle,
          ),
        ],
      ),
    );
  }
}

class _GameTableRow extends StatelessWidget {
  const _GameTableRow({
    required this.game,
    required this.rowIndex,
    required this.selected,
    required this.showSourceDetails,
    required this.onSelected,
    required this.onOpen,
  });

  final StoredGame game;
  final int rowIndex;
  final bool selected;
  final bool showSourceDetails;
  final ValueChanged<bool> onSelected;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final isEvenRow = rowIndex.isEven;
    final dateLabel = game.createdAt == null
        ? '-'
        : '${game.createdAt!.day.toString().padLeft(2, '0')}.${game.createdAt!.month.toString().padLeft(2, '0')}.${game.createdAt!.year}';
    final secondaryText = showSourceDetails
        ? '${game.whitePlayer} - ${game.blackPlayer}'
        : game.opening?.localizedDisplayName ?? 'Acilis bilinmiyor';

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 0),
      decoration: BoxDecoration(
        color: selected
            ? (isDark ? const Color(0xFF213836) : const Color(0xFFD9F5F1))
            : (isDark
                ? (isEvenRow
                    ? const Color(0xFF2F2F2F)
                    : const Color(0xFF343434))
                : (isEvenRow
                    ? const Color(0xFFFFFFFF)
                    : const Color(0xFFF7F9FC))),
        border: Border(
          left: BorderSide(
            color: isDark ? const Color(0xFF404040) : const Color(0xFFD6DAE1),
          ),
          right: BorderSide(
            color: isDark ? const Color(0xFF404040) : const Color(0xFFD6DAE1),
          ),
          bottom: BorderSide(
            color: isDark ? const Color(0xFF404040) : const Color(0xFFD6DAE1),
          ),
        ),
      ),
      child: Row(
        children: [
          _GameGridCell(
            width: 46,
            isFirst: true,
            alignment: Alignment.center,
            child: Checkbox(
              checked: selected,
              onChanged: (value) => onSelected(value ?? false),
            ),
          ),
          _GameGridCell(
            flex: 4,
            child: Text(
              game.localizedTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _GameGridCell(
            flex: 2,
            child: Text(
              secondaryText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _GameGridCell(
            width: 64,
            child: Text(game.result ?? '-', maxLines: 1),
          ),
          _GameGridCell(
            width: 84,
            child: Text(dateLabel, maxLines: 1),
          ),
          _GameGridCell(
            width: 68,
            isLast: true,
            alignment: Alignment.center,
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

class _GameGridCell extends StatelessWidget {
  const _GameGridCell({
    this.text,
    this.child,
    this.width,
    this.flex,
    this.header = false,
    this.isFirst = false,
    this.isLast = false,
    this.alignment = Alignment.centerLeft,
    this.textStyle,
  }) : assert(text != null || child != null);

  final String? text;
  final Widget? child;
  final double? width;
  final int? flex;
  final bool header;
  final bool isFirst;
  final bool isLast;
  final Alignment alignment;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    final cell = Container(
      height: header ? 36 : 42,
      alignment: alignment,
      padding: EdgeInsets.symmetric(
        horizontal: header ? 8 : 8,
        vertical: header ? 6 : 6,
      ),
      decoration: BoxDecoration(
        border: Border(
          right: isLast
              ? BorderSide.none
              : BorderSide(
                  color: isDark
                      ? const Color(0xFF404040)
                      : const Color(0xFFD6DAE1),
                ),
        ),
      ),
      child: child ??
          Text(
            text!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textStyle,
          ),
    );

    if (width != null) {
      return SizedBox(width: width, child: cell);
    }
    return Expanded(flex: flex ?? 1, child: cell);
  }
}

class _ProfileWorkspace extends ConsumerStatefulWidget {
  const _ProfileWorkspace({
    super.key,
    required this.profile,
  });

  final AppProfile? profile;

  @override
  ConsumerState<_ProfileWorkspace> createState() => _ProfileWorkspaceState();
}

class _ProfileWorkspaceState extends ConsumerState<_ProfileWorkspace> {
  late final TextEditingController _displayNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  String? _successMessage;
  String? _errorMessage;
  bool _isRefreshingTrainingData = false;

  @override
  void initState() {
    super.initState();
    _displayNameController = TextEditingController();
    _usernameController = TextEditingController();
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
    _syncControllers();
  }

  @override
  void didUpdateWidget(covariant _ProfileWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile?.id != widget.profile?.id ||
        oldWidget.profile?.displayName != widget.profile?.displayName ||
        oldWidget.profile?.username != widget.profile?.username ||
        oldWidget.profile?.email != widget.profile?.email) {
      _syncControllers();
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _syncControllers() {
    _displayNameController.text = widget.profile?.displayName ?? '';
    _usernameController.text = widget.profile?.username ?? '';
    _emailController.text = widget.profile?.email ?? '';
    _passwordController.clear();
  }

  Future<void> _refreshTrainingDataIndex() async {
    if (_isRefreshingTrainingData) {
      return;
    }
    setState(() => _isRefreshingTrainingData = true);
    try {
      ref.invalidate(trainingDataIndexSnapshotProvider);
      await ref.read(trainingDataIndexSnapshotProvider.future);
      if (!mounted) {
        return;
      }
      setState(() {
        _successMessage = 'Egitim verisi yeniden indexlendi.';
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'Egitim verisi yenilenemedi: $error';
        _successMessage = null;
      });
    } finally {
      if (mounted) {
        setState(() => _isRefreshingTrainingData = false);
      }
    }
  }

  String _formatTimestamp(DateTime value) {
    final twoDigitMonth = value.month.toString().padLeft(2, '0');
    final twoDigitDay = value.day.toString().padLeft(2, '0');
    final twoDigitHour = value.hour.toString().padLeft(2, '0');
    final twoDigitMinute = value.minute.toString().padLeft(2, '0');
    return '$twoDigitDay.$twoDigitMonth.${value.year} $twoDigitHour:$twoDigitMinute';
  }

  Future<void> _editSyncEndpoint(DeviceSyncState syncState) async {
    final controller = TextEditingController(text: syncState.savedEndpoint);
    final saved = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return ContentDialog(
          title: const Text('Senkron adresi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Mobil cihazin baglanacagi masaustu adresini burada tutabilirsiniz.',
              ),
              const SizedBox(height: 12),
              TextBox(
                controller: controller,
                placeholder: 'Ornek: http://192.168.1.50:8787/profile-sync',
              ),
            ],
          ),
          actions: <Widget>[
            Button(
              child: const Text('Iptal'),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            FilledButton(
              child: const Text('Kaydet'),
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            ),
          ],
        );
      },
    );
    if (!mounted || saved == null) {
      return;
    }
    await ref.read(deviceSyncControllerProvider.notifier).saveEndpoint(saved);
  }

  Future<void> _syncNow() async {
    try {
      await ref.read(deviceSyncControllerProvider.notifier).syncNow();
      if (!mounted) {
        return;
      }
      setState(() {
        _successMessage = 'Cihaz verileri esitlenmistir.';
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.toString().replaceFirst('Bad state: ', '');
        _successMessage = null;
      });
    }
  }

  Widget _buildDeviceSyncCard(BuildContext context, DeviceSyncState syncState) {
    final hostStatus = syncState.hostStatus;
    final cloudState = ref.watch(cloudBackupControllerProvider);
    final statusText = hostStatus.running ? 'Hazir' : 'Bekliyor';
    final lastSyncText = syncState.lastSyncAt == null
        ? '-'
        : _formatTimestamp(syncState.lastSyncAt!);
    final message = (syncState.message ?? '').trim();
    final cloudMessage = (cloudState.lastMessage ?? '').trim();

    return _PanelCard(
      title: 'Cihaz senkronu',
      child: ListView(
        physics: const ClampingScrollPhysics(),
        children: <Widget>[
          _SummaryLine(
            label: 'Host durumu',
            value: statusText,
          ),
          _SummaryLine(
            label: 'Masaustu adresi',
            value: hostStatus.localUrl,
          ),
          _SummaryLine(
            label: 'Emulator adresi',
            value: hostStatus.emulatorUrl,
          ),
          _SummaryLine(
            label: 'Kayitli adres',
            value:
                syncState.savedEndpoint ?? 'http://10.0.2.2:8787/profile-sync',
          ),
          _SummaryLine(
            label: 'Son esitleme',
            value: lastSyncText,
          ),
          _SummaryLine(
            label: 'Bulut yedegi',
            value: cloudState.lastSyncedAt == null
                ? '-'
                : _formatTimestamp(cloudState.lastSyncedAt!),
          ),
          if (hostStatus.error != null && hostStatus.error!.trim().isNotEmpty)
            _SummaryLine(
              label: 'Host notu',
              value: hostStatus.error!,
            ),
          if (message.isNotEmpty)
            _SummaryLine(
              label: 'Durum',
              value: message,
            ),
          if (cloudMessage.isNotEmpty)
            _SummaryLine(
              label: 'Bulut notu',
              value: cloudMessage,
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              FilledButton(
                onPressed: syncState.isSyncing ? null : _syncNow,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (syncState.isSyncing)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: ProgressRing(strokeWidth: 2),
                      )
                    else
                      const Icon(FluentIcons.sync, size: 14),
                    const SizedBox(width: 8),
                    Text(syncState.isSyncing ? 'Esitleniyor' : 'Simdi esitle'),
                  ],
                ),
              ),
              Button(
                onPressed: () => _editSyncEndpoint(syncState),
                child: const Text('Adres'),
              ),
              Button(
                onPressed: cloudState.isWorking
                    ? null
                    : () async {
                        final message = await ref
                            .read(cloudBackupControllerProvider.notifier)
                            .backupNow();
                        if (!context.mounted) {
                          return;
                        }
                        await showDialog<void>(
                          context: context,
                          builder: (dialogContext) {
                            return ContentDialog(
                              title: const Text('Bulut yedegi'),
                              content: Text(message),
                              actions: <Widget>[
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(),
                                  child: const Text('Tamam'),
                                ),
                              ],
                            );
                          },
                        );
                      },
                child: Text(
                  cloudState.isWorking ? 'Yedekleniyor' : 'Buluta yedekle',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Mobilde masaustu ile veri esitlemek icin burada gorunen adresi telefondaki Ayar > Cihaz senkronu alanina girmeniz yeterli.',
            style: FluentTheme.of(context).typography.caption,
          ),
        ],
      ),
    );
  }

  Widget _buildTrainingDataCard(
    BuildContext context,
    TrainingDataIndexSnapshot snapshot,
  ) {
    Widget bucketSection({
      required String title,
      required String subtitle,
      required int totalFiles,
      required String path,
      required List<TrainingDataBucketSummary> buckets,
    }) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: const Color(0xFFF8FAFC),
          border: Border.all(color: const Color(0xFFE3E8EF)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: FluentTheme.of(context).typography.bodyStrong,
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: FluentTheme.of(context).typography.caption,
            ),
            const SizedBox(height: 6),
            Text(
              '$totalFiles dosya',
              style: FluentTheme.of(context).typography.caption,
            ),
            const SizedBox(height: 4),
            Text(
              path,
              style: FluentTheme.of(context).typography.caption,
            ),
            const SizedBox(height: 10),
            ...buckets.map((bucket) {
              final formatText = bucket.formats.isEmpty
                  ? 'henuz bos'
                  : bucket.formats.join(' ');
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        bucket.label,
                        style: FluentTheme.of(context).typography.caption,
                      ),
                    ),
                    Text(
                      '${bucket.fileCount} dosya',
                      style: FluentTheme.of(context).typography.caption,
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 90,
                      child: Text(
                        formatText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: FluentTheme.of(context).typography.caption,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6DAE1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Egitim veri kutuphanesi',
                  style: FluentTheme.of(context).typography.bodyStrong,
                ),
              ),
              Button(
                onPressed: _isRefreshingTrainingData
                    ? null
                    : _refreshTrainingDataIndex,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isRefreshingTrainingData)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: ProgressRing(strokeWidth: 2),
                      )
                    else
                      const Icon(FluentIcons.refresh, size: 14),
                    const SizedBox(width: 8),
                    const Text('Egitim verisini yenile'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${snapshot.totalFiles} kaynak bulundu. Ortak antrenor bilgisi baska cihazlara tasinabilir, kisisel veri kullaniciya ozeldir.',
            style: FluentTheme.of(context).typography.caption,
          ),
          const SizedBox(height: 8),
          Text(
            snapshot.rootPath,
            style: FluentTheme.of(context).typography.caption,
          ),
          const SizedBox(height: 6),
          Text(
            'Manifest: ${snapshot.manifestPath}',
            style: FluentTheme.of(context).typography.caption,
          ),
          const SizedBox(height: 4),
          Text(
            'Son indexleme: ${snapshot.generatedAt.day.toString().padLeft(2, '0')}.${snapshot.generatedAt.month.toString().padLeft(2, '0')}.${snapshot.generatedAt.year} ${snapshot.generatedAt.hour.toString().padLeft(2, '0')}:${snapshot.generatedAt.minute.toString().padLeft(2, '0')}',
            style: FluentTheme.of(context).typography.caption,
          ),
          const SizedBox(height: 12),
          bucketSection(
            title: 'Ortak antrenor bilgisi',
            subtitle:
                'Repo ile tasinabilen, herkesin kullanacagi PDF/PGN/not havuzu.',
            totalFiles: snapshot.sharedFiles,
            path: snapshot.rootPath,
            buckets: snapshot.sharedBuckets,
          ),
          const SizedBox(height: 10),
          bucketSection(
            title: 'Kisisel oyuncu verisi',
            subtitle:
                'Bu kullaniciya ozel profil, aciklamali oyun ve rapor verisi.',
            totalFiles: snapshot.profileFiles,
            path: snapshot.rootPath,
            buckets: snapshot.profileBuckets,
          ),
          if (snapshot.topTags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'En cok gecen etiketler',
              style: FluentTheme.of(context).typography.bodyStrong,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: snapshot.topTags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: const Color(0xFFF8FAFC),
                        border: Border.all(color: const Color(0xFFE3E8EF)),
                      ),
                      child: Text(
                        '${tag.tag} (${tag.hits})',
                        style: FluentTheme.of(context).typography.caption,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (snapshot.documents.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Son eklenen veya guncellenen kaynaklar',
              style: FluentTheme.of(context).typography.bodyStrong,
            ),
            const SizedBox(height: 8),
            ...snapshot.documents.take(5).map(
                  (document) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: const Color(0xFFF8FAFC),
                        border: Border.all(color: const Color(0xFFE3E8EF)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            document.title,
                            style:
                                FluentTheme.of(context).typography.bodyStrong,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${document.scope == 'shared' ? 'Ortak' : 'Kisisel'} • ${document.bucketLabel} • ${document.extension}',
                            style: FluentTheme.of(context).typography.caption,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            document.relativePath,
                            style: FluentTheme.of(context).typography.caption,
                          ),
                          if (document.preview.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              document.preview,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: FluentTheme.of(context).typography.caption,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final trainingDataIndex = ref.watch(trainingDataIndexSnapshotProvider);
    final syncState = ref.watch(deviceSyncControllerProvider);
    if (profile == null) {
      return const _PanelCard(
        child: Center(
          child: Text('Profil oturumu bulunamadi. Lutfen tekrar giris yapin.'),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _WorkspaceHeader(
          title: 'Profil',
          subtitle:
              'Kullanici adi, gorunen ad, e-posta ve sifre ayarlarini yonetin.',
        ),
        const SizedBox(height: 14),
        if (_successMessage != null) ...[
          InfoBar(
            title: Text(_successMessage!),
            severity: InfoBarSeverity.success,
          ),
          const SizedBox(height: 12),
        ],
        if (_errorMessage != null) ...[
          InfoBar(
            title: Text(_errorMessage!),
            severity: InfoBarSeverity.error,
          ),
          const SizedBox(height: 12),
        ],
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final accountCard = _PanelCard(
                title: 'Hesap bilgileri',
                child: ListView(
                  physics: const ClampingScrollPhysics(),
                  children: <Widget>[
                    _SummaryLine(
                      label: 'Giris yontemi',
                      value: profile.isGoogleProfile ? 'Google' : 'Yerel',
                    ),
                    if (profile.googleEmail != null &&
                        profile.googleEmail!.trim().isNotEmpty)
                      _SummaryLine(
                        label: 'Bagli Google',
                        value: profile.googleEmail!,
                      ),
                    _SummaryLine(
                      label: 'Uygulama sifresi',
                      value: profile.hasPassword ? 'Ayarlanmis' : 'Henuz yok',
                    ),
                    _SummaryLine(
                      label: 'Puzzle puani',
                      value: profile.puzzleScore.toString(),
                    ),
                    const SizedBox(height: 16),
                    TextBox(
                      controller: _displayNameController,
                      placeholder: 'Gorunen ad',
                    ),
                    const SizedBox(height: 10),
                    TextBox(
                      controller: _usernameController,
                      placeholder: 'Kullanici adi',
                    ),
                    const SizedBox(height: 10),
                    TextBox(
                      controller: _emailController,
                      placeholder: 'E-posta',
                    ),
                    const SizedBox(height: 10),
                    TextBox(
                      controller: _passwordController,
                      placeholder: profile.isGoogleProfile
                          ? 'Yeni uygulama sifresi belirle'
                          : 'Yeni sifre (degistirmek icin)',
                      obscureText: true,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: <Widget>[
                        FilledButton(
                          onPressed: () async {
                            setState(() {
                              _successMessage = null;
                              _errorMessage = null;
                            });
                            try {
                              await ref
                                  .read(authProvider.notifier)
                                  .updateProfile(
                                    username: _usernameController.text,
                                    displayName: _displayNameController.text,
                                    email: _emailController.text,
                                    password: _passwordController.text,
                                  );
                              if (!mounted) {
                                return;
                              }
                              setState(() {
                                _passwordController.clear();
                                _successMessage =
                                    'Profil bilgileri kaydedildi.';
                              });
                            } catch (error) {
                              if (!mounted) {
                                return;
                              }
                              setState(() {
                                _errorMessage = error.toString().replaceFirst(
                                      'Bad state: ',
                                      '',
                                    );
                              });
                            }
                          },
                          child: const Text('Profili kaydet'),
                        ),
                        Button(
                          onPressed: () async {
                            await ref.read(authProvider.notifier).logout();
                          },
                          child: const Text('Cikis yap'),
                        ),
                      ],
                    ),
                  ],
                ),
              );

              final noteCard = _PanelCard(
                title: 'Profil notlari',
                child: ListView(
                  physics: const ClampingScrollPhysics(),
                  children: <Widget>[
                    Text(
                      profile.isGoogleProfile
                          ? 'Google ile giris yapan hesaplarda burada belirlenen sifre, uygulama icinde kullanici adi ve sifre ile giris icin eklenir. Google baglantiniz korunur.'
                          : 'Yerel hesaplarda kullanici adinizi, gorunen adinizi ve e-postanizi bu ekrandan guncelleyebilirsiniz.',
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'E-posta alani iletisime yonelik profil bilgisidir. Google bagli e-posta ayri olarak korunur.',
                      style: FluentTheme.of(context).typography.caption,
                    ),
                    const SizedBox(height: 18),
                    trainingDataIndex.when(
                      data: (snapshot) => _buildTrainingDataCard(
                        context,
                        snapshot,
                      ),
                      loading: () => const ProgressRing(),
                      error: (error, _) => Text(error.toString()),
                    ),
                  ],
                ),
              );

              final syncCard = _buildDeviceSyncCard(context, syncState);

              if (constraints.maxWidth < 900) {
                return ListView(
                  physics: const ClampingScrollPhysics(),
                  children: <Widget>[
                    SizedBox(height: 430, child: accountCard),
                    const SizedBox(height: 12),
                    SizedBox(height: 300, child: syncCard),
                    const SizedBox(height: 12),
                    SizedBox(height: 180, child: noteCard),
                  ],
                );
              }

              return Row(
                children: <Widget>[
                  Expanded(flex: 5, child: accountCard),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: Column(
                      children: <Widget>[
                        Expanded(flex: 4, child: syncCard),
                        const SizedBox(height: 12),
                        Expanded(flex: 5, child: noteCard),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SettingsWorkspace extends StatefulWidget {
  const _SettingsWorkspace({
    super.key,
    required this.stockfishLocation,
    required this.themeMode,
    required this.loadCloudEvalToken,
    required this.saveCloudEvalToken,
    required this.onEngineUpdated,
    required this.onThemeChanged,
  });

  final StockfishLocation stockfishLocation;
  final ThemeMode themeMode;
  final Future<String?> Function() loadCloudEvalToken;
  final Future<void> Function(String? token) saveCloudEvalToken;
  final VoidCallback onEngineUpdated;
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  State<_SettingsWorkspace> createState() => _SettingsWorkspaceState();
}

class _SettingsWorkspaceState extends State<_SettingsWorkspace> {
  String? _engineMessage;
  final TextEditingController _cloudEvalTokenController =
      TextEditingController();
  bool _cloudEvalTokenLoaded = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_loadCloudEvalToken);
  }

  @override
  void dispose() {
    _cloudEvalTokenController.dispose();
    super.dispose();
  }

  Future<void> _loadCloudEvalToken() async {
    final token = await widget.loadCloudEvalToken();
    if (!mounted) {
      return;
    }
    setState(() {
      _cloudEvalTokenController.text = token ?? '';
      _cloudEvalTokenLoaded = true;
    });
  }

  Future<void> _saveCloudEvalToken() async {
    await widget.saveCloudEvalToken(_cloudEvalTokenController.text);
    if (!mounted) {
      return;
    }
    setState(() {
      _engineMessage = 'Cloud Eval token kaydedildi.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _WorkspaceHeader(
          title: 'Ayarlar',
          subtitle: 'Motor yolu ve masaustu arayuz notlari.',
        ),
        const SizedBox(height: 14),
        if (_engineMessage != null) ...[
          InfoBar(
            title: Text(_engineMessage!),
            severity: InfoBarSeverity.success,
          ),
          const SizedBox(height: 12),
        ],
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cards = <Widget>[
                Expanded(
                  child: _PanelCard(
                    title: 'Motor konumu',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _SummaryLine(
                          label: 'Durum',
                          value: widget.stockfishLocation.exists
                              ? 'Hazir'
                              : 'Eksik',
                        ),
                        _SummaryLine(
                          label: 'Beklenen yol',
                          value: widget.stockfishLocation.expectedRelativePath,
                        ),
                        _SummaryLine(
                          label: 'Bulunan yol',
                          value: widget.stockfishLocation.resolvedPath ?? '-',
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () async {
                            final result = await FilePicker.platform.pickFiles(
                              dialogTitle:
                                  'Stockfish motorunu secin (.exe veya binary)',
                            );
                            if (result != null &&
                                result.files.single.path != null) {
                              final path = result.files.single.path!;
                              final file = File(path);
                              if (file.existsSync()) {
                                final pathString = [
                                  Directory.current.absolute.path,
                                  'engine_path.txt'
                                ].join(Platform.pathSeparator);
                                final envFile = File(pathString);
                                envFile.writeAsStringSync(path);
                                widget.onEngineUpdated();
                                if (!mounted) {
                                  return;
                                }
                                setState(() {
                                  _engineMessage =
                                      'Motor kaydedildi: ${file.path}';
                                });
                              }
                            }
                          },
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(FluentIcons.open_folder_horizontal),
                              SizedBox(width: 8),
                              Text('Motor Dosyasi Sec'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: _PanelCard(
                    title: 'Gorunum ve Cloud Eval',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _SummaryLine(
                          label: 'Tema',
                          value: widget.themeMode == ThemeMode.dark
                              ? 'Koyu'
                              : 'Acik',
                        ),
                        const SizedBox(height: 14),
                        ComboBox<ThemeMode>(
                          value: widget.themeMode,
                          isExpanded: true,
                          items: const [
                            ComboBoxItem(
                              value: ThemeMode.dark,
                              child: Text('Koyu tema'),
                            ),
                            ComboBoxItem(
                              value: ThemeMode.light,
                              child: Text('Acik tema'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              widget.onThemeChanged(value);
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Tema secimi tum uygulama kabugunu, kartlari ve Fluent kontrol renklerini aninda gunceller.',
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Lichess Cloud Eval token (opsiyonel)',
                        ),
                        const SizedBox(height: 8),
                        TextBox(
                          controller: _cloudEvalTokenController,
                          placeholder: _cloudEvalTokenLoaded
                              ? 'Token girin'
                              : 'Yukleniyor...',
                        ),
                        const SizedBox(height: 10),
                        Button(
                          onPressed: _saveCloudEvalToken,
                          child: const Text('Token kaydet'),
                        ),
                      ],
                    ),
                  ),
                ),
              ];

              if (constraints.maxWidth < 900) {
                return ListView(
                  physics: const ClampingScrollPhysics(),
                  children: [
                    SizedBox(height: 280, child: cards[0]),
                    const SizedBox(height: 12),
                    SizedBox(height: 180, child: cards[1]),
                  ],
                );
              }

              return Row(
                children: <Widget>[
                  cards[0],
                  const SizedBox(width: 12),
                  cards[1],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WorkspaceHeader extends StatelessWidget {
  const _WorkspaceHeader({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 720;
        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 16,
            vertical: compact ? 4 : 8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: FluentTheme.of(context).typography.title,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: FluentTheme.of(context).typography.caption,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PanelCard extends StatelessWidget {
  const _PanelCard({
    this.title,
    required this.child,
  });

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = FluentTheme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.98, end: 1),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (context, value, builtChild) {
            return Opacity(
              opacity: value,
              child: Transform.translate(
                offset: Offset(0, (1 - value) * 10),
                child: builtChild,
              ),
            );
          },
          child: Container(
            padding: EdgeInsets.all(compact ? 12 : 16),
            decoration: BoxDecoration(
              color: FluentTheme.of(context).cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color:
                    isDark ? const Color(0xFF3A3A3A) : const Color(0xFFD6DAE1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (title != null) ...<Widget>[
                  Text(
                    title!,
                    style: FluentTheme.of(context).typography.bodyStrong,
                  ),
                  SizedBox(height: compact ? 10 : 12),
                ],
                Expanded(child: child),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 320;
        if (stacked) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: FluentTheme.of(context).typography.caption,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FluentTheme.of(context).typography.bodyStrong,
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 120,
                child: Text(
                  label,
                  style: FluentTheme.of(context).typography.caption,
                ),
              ),
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FluentTheme.of(context).typography.bodyStrong,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: FluentTheme.of(context).typography.bodyStrong,
          ),
          const SizedBox(height: 2),
          Text(
            body,
            style: FluentTheme.of(context).typography.caption,
          ),
        ],
      ),
    );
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
