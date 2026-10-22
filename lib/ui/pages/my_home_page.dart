import 'dart:io';

import 'package:dartchess/dartchess.dart' show Setup;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:url_launcher/url_launcher.dart';

import 'package:chesscoach/application/controllers/analysis_controller.dart';
import 'package:chesscoach/application/controllers/cloud_backup_controller.dart';
import 'package:chesscoach/application/controllers/device_sync_controller.dart';
import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/engine/engine_factory.dart';
import 'package:chesscoach/engine/stockfish_locator.dart';
import 'package:chesscoach/ui/cbh/cbh_browser_outcome.dart';
import 'package:chesscoach/ui/cbh/show_cbh_browser.dart';
import 'package:chesscoach/ui/pages/mobile_analysis_page.dart';
import 'package:chesscoach/ui/pages/mobile_broadcast_page.dart';
import 'package:chesscoach/ui/pages/mobile_puzzle_page.dart';
import 'package:chesscoach/ui/platform/platform_utils.dart';

enum _RecentFilter { all, analyzed, pending }

enum _MobileShellSection { desk, batch, coach, games, puzzle, settings }

enum _MobilePuzzleSource { personal, gm, online }

enum _MobileGamesSource { local, lichess, chessCom }
enum _MobileGameSearchField { all, white, black, opening, eco, tournament }
enum _QuickDateFilter { last7Days, last30Days, thisMonth, clear }

enum _MobileDashboardTab { progress, opening, plan, report, games }

enum _MobileBatchPreset { quick, balanced, deep }

enum _CloudImportSpeed { blitz, rapid, classical }

class _CloudImportRequest {
  const _CloudImportRequest({
    required this.username,
    required this.maxGames,
    required this.fromDate,
    required this.toDate,
    required this.ratedOnly,
    required this.timeClasses,
  });

  final String username;
  final int maxGames;
  final DateTime? fromDate;
  final DateTime? toDate;
  final bool ratedOnly;
  final Set<String> timeClasses;
}

typedef _AnalysisControllerReader = AnalysisController Function();

class _SmartCloudImportRequest {
  const _SmartCloudImportRequest({
    required this.lichessUsername,
    required this.chessComUsername,
    required this.maxGames,
  });

  final String lichessUsername;
  final String chessComUsername;
  final int maxGames;
}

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

class _LiveEventCardItem {
  const _LiveEventCardItem({
    required this.title,
    required this.subtitle,
    required this.url,
    required this.tag,
    required this.icon,
    required this.brandBgColor,
    required this.brandFgColor,
    this.openInAppBroadcastViewer = false,
  });

  final String title;
  final String subtitle;
  final String url;
  final String tag;
  final IconData icon;
  final Color brandBgColor;
  final Color brandFgColor;
  final bool openInAppBroadcastViewer;
}

const String _kBlackToMoveStartFen =
    'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 1';

class MyHomePage extends ConsumerStatefulWidget {
  const MyHomePage({super.key});

  @override
  ConsumerState<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends ConsumerState<MyHomePage> {
  ColorScheme get scheme => Theme.of(context).colorScheme;
  static const int _mobileGamesPageSize = 12;

  _RecentFilter _recentFilter = _RecentFilter.all;
  _MobileShellSection _mobileSection = _MobileShellSection.desk;
  _MobilePuzzleSource _mobilePuzzleSource = _MobilePuzzleSource.personal;
  _MobileGamesSource _mobileGamesSource = _MobileGamesSource.local;
  _MobileDashboardTab _mobileTab = _MobileDashboardTab.progress;
  _MobileBatchPreset _mobileBatchPreset = _MobileBatchPreset.balanced;
  bool _mobileOnlyUnanalyzed = false;
  bool _mobileProtectSystem = true;
  bool _showTrainingDataDetails = false;
  bool _showSyncDetails = false;
  bool _showCoachDetails = false;
  bool _showBatchQueueDetails = false;
  bool _showMobileGameFilters = false;
  bool _showMobileGameBatchTools = false;
  bool _isRefreshingTrainingData = false;
  final TextEditingController _mobileGamesSearchController =
      TextEditingController();
  final TextEditingController _mobileGamesFromDateController =
      TextEditingController();
  final TextEditingController _mobileGamesToDateController =
      TextEditingController();
  _MobileGameSearchField _mobileGameSearchField = _MobileGameSearchField.all;
  final Set<String> _mobileSelectedGameKeys = <String>{};
  int _mobileLocalGamesPageIndex = 0;
  int _mobileLichessGamesPageIndex = 0;
  int _mobileChessComGamesPageIndex = 0;
  static const List<_LiveEventCardItem> _liveEventCards = <_LiveEventCardItem>[
    _LiveEventCardItem(
      title: 'Chess.com Watch',
      subtitle: 'Canli turnuvalar ve ust duzey masalar.',
      url: 'https://www.chess.com/watch',
      tag: 'Canli',
      icon: Icons.live_tv_rounded,
      brandBgColor: Color(0xFF7FA650),
      brandFgColor: Color(0xFFFFFFFF),
    ),
    _LiveEventCardItem(
      title: 'Lichess Broadcast',
      subtitle: 'Resmi etkinlik yayinlari ve canli hamleler.',
      url: 'https://lichess.org/broadcast',
      tag: 'Etkinlik',
      icon: Icons.cast_connected_rounded,
      brandBgColor: Color(0xFF3A3A3A),
      brandFgColor: Color(0xFFF5F5F5),
      openInAppBroadcastViewer: true,
    ),
    _LiveEventCardItem(
      title: 'Lichess TV',
      subtitle: 'Anlik oynanan ust seviye oyunlar.',
      url: 'https://lichess.org/tv',
      tag: 'Canli masa',
      icon: Icons.tv_rounded,
      brandBgColor: Color(0xFFC28A2E),
      brandFgColor: Color(0xFFFFFFFF),
    ),
  ];

  @override
  void dispose() {
    _mobileGamesSearchController.dispose();
    _mobileGamesFromDateController.dispose();
    _mobileGamesToDateController.dispose();
    super.dispose();
  }

  Future<_ManualGameStartRequest?> _showManualGameStartDialog(
    BuildContext context,
  ) async {
    final whiteController = TextEditingController(text: 'Beyaz');
    final blackController = TextEditingController(text: 'Siyah');
    final fenController = TextEditingController();
    final result = await showDialog<_ManualGameStartRequest>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Tahtada oyna'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      label: const Text('Beyaz oynar'),
                      onPressed: () => fenController.text = kStartFen,
                    ),
                    ActionChip(
                      label: const Text('Siyah oynar'),
                      onPressed: () =>
                          fenController.text = _kBlackToMoveStartFen,
                    ),
                    ActionChip(
                      label: const Text('FEN temizle'),
                      onPressed: () => fenController.clear(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: whiteController,
                  decoration: const InputDecoration(labelText: 'Beyaz'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: blackController,
                  decoration: const InputDecoration(labelText: 'Siyah'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: fenController,
                  decoration: const InputDecoration(
                    labelText: 'Baslangic FEN',
                    hintText: 'Bos ise normal dizilis',
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Iptal'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(
                  _ManualGameStartRequest(
                    whitePlayer: whiteController.text.trim().isEmpty
                        ? 'Beyaz'
                        : whiteController.text.trim(),
                    blackPlayer: blackController.text.trim().isEmpty
                        ? 'Siyah'
                        : blackController.text.trim(),
                    initialFen: _normalizeManualFenOrDefault(
                      fenController.text,
                    ),
                  ),
                );
              },
              child: const Text('Baslat'),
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

  Future<void> _applyThemeMode(fluent.ThemeMode mode) async {
    ref.read(themeModeProvider.notifier).state = mode;
    await ref.read(appDatabaseProvider).setThemeModePreference(mode.name);
  }

  Future<void> _syncNowAndFocusLocalGames() async {
    await ref.read(deviceSyncControllerProvider.notifier).syncNow();
    if (!mounted) {
      return;
    }
    setState(() {
      _mobileGamesSource = _MobileGamesSource.local;
      _recentFilter = _RecentFilter.all;
    });
  }

  @override
  Widget build(BuildContext context) {
    AsyncValue<T> watchAsyncIfNeeded<T>(
      bool enabled,
      ProviderListenable<AsyncValue<T>> provider,
    ) {
      return enabled ? ref.watch(provider) : AsyncLoading<T>();
    }

    AnalysisController readAnalysisController() =>
        ref.read(analysisProvider.notifier);
    final controller = isMobilePlatform ? null : ref.read(analysisProvider.notifier);
    final analysisState = !isMobilePlatform
        ? ref.watch(analysisProvider)
        : const AnalysisState();
    final currentProfile = ref.watch(authProvider).valueOrNull;
    final themeMode = ref.watch(themeModeProvider);
    final needsRecentGames = switch (_mobileSection) {
      _MobileShellSection.desk ||
      _MobileShellSection.batch ||
      _MobileShellSection.coach ||
      _MobileShellSection.games => true,
      _MobileShellSection.puzzle || _MobileShellSection.settings => false,
    };
    final needsProgressData = switch (_mobileSection) {
      _MobileShellSection.desk || _MobileShellSection.coach => true,
      _MobileShellSection.batch ||
      _MobileShellSection.games ||
      _MobileShellSection.puzzle ||
      _MobileShellSection.settings => false,
    };
    final needsPuzzleData = switch (_mobileSection) {
      _MobileShellSection.coach || _MobileShellSection.puzzle => true,
      _MobileShellSection.desk ||
      _MobileShellSection.batch ||
      _MobileShellSection.games ||
      _MobileShellSection.settings => false,
    };
    final needsCloudGameSources = _mobileSection == _MobileShellSection.games;
    final needsSettingsData = _mobileSection == _MobileShellSection.settings;

    final recentGames = watchAsyncIfNeeded(needsRecentGames, recentGamesProvider);
    final selectedPeriod = needsProgressData
        ? ref.watch(selectedProgressPeriodProvider)
        : ProgressPeriod.allTime;
    final progressSnapshot = watchAsyncIfNeeded(
      needsProgressData,
      progressSnapshotProvider,
    );
    final openingSnapshot = watchAsyncIfNeeded(
      needsProgressData,
      openingProfileSnapshotProvider,
    );
    final weeklyPlan = watchAsyncIfNeeded(
      needsPuzzleData || _mobileSection == _MobileShellSection.coach,
      weeklyTrainingPlanProvider,
    );
    final weeklyReport = watchAsyncIfNeeded(
      _mobileSection == _MobileShellSection.coach,
      weeklyReportSnapshotProvider,
    );
    final puzzleFocusSnapshot = watchAsyncIfNeeded(
      needsPuzzleData,
      puzzleFocusSnapshotProvider,
    );
    final profileCoachSnapshot = watchAsyncIfNeeded(
      _mobileSection == _MobileShellSection.coach,
      profileCoachSnapshotProvider,
    );
    final gmPuzzleWorkspaceSnapshot = watchAsyncIfNeeded(
      needsPuzzleData,
      gmPuzzleWorkspaceSnapshotProvider,
    );
    final recentLichessGames = watchAsyncIfNeeded(
      needsCloudGameSources,
      recentLichessGamesProvider,
    );
    final recentChessComGames = watchAsyncIfNeeded(
      needsCloudGameSources,
      recentChessComGamesProvider,
    );
    final AsyncValue<TrainingDataIndexSnapshot> trainingDataIndexSnapshot =
        watchAsyncIfNeeded(
      needsSettingsData,
      trainingDataIndexSnapshotProvider,
    );
    final syncState = needsSettingsData
        ? ref.watch(deviceSyncControllerProvider)
        : const DeviceSyncState();
    final cloudBackupState = needsSettingsData
        ? ref.watch(cloudBackupControllerProvider)
        : const CloudBackupState();
    final mobileAnalysisState = _mobileSection == _MobileShellSection.batch
        ? ref.watch(analysisProvider)
        : const AnalysisState();
    final stockfishLocation = isMobilePlatform
        ? const StockfishLocation(
            expectedRelativePath: 'embedded-mobile-engine',
            candidates: <String>[],
            resolvedPath: 'embedded-mobile-engine',
          )
        : StockfishLocator.locate();
    final isEngineReady = isMobilePlatform || stockfishLocation.exists;

    if (isMobilePlatform) {
      return _buildMobileShell(
        context,
        controller: readAnalysisController,
        analysisState: mobileAnalysisState,
        currentProfile: currentProfile,
        recentGames: recentGames,
        selectedPeriod: selectedPeriod,
        progressSnapshot: progressSnapshot,
        openingSnapshot: openingSnapshot,
        weeklyPlan: weeklyPlan,
        weeklyReport: weeklyReport,
        puzzleFocusSnapshot: puzzleFocusSnapshot,
        profileCoachSnapshot: profileCoachSnapshot,
        gmPuzzleWorkspaceSnapshot: gmPuzzleWorkspaceSnapshot,
        recentLichessGames: recentLichessGames,
        recentChessComGames: recentChessComGames,
        trainingDataIndexSnapshot: trainingDataIndexSnapshot,
        syncState: syncState,
        cloudBackupState: cloudBackupState,
        themeMode: themeMode,
        stockfishLocation: stockfishLocation,
        isEngineReady: isEngineReady,
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(24),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(36),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            color: const Color(0xFF0F172A), // Deep Slate
                            boxShadow: const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x260F172A),
                                blurRadius: 40,
                                offset: Offset(0, 16),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  const _HeroEyebrow(label: 'Analiz atolyesi'),
                                  _HeroBadge(
                                    label: isEngineReady
                                        ? 'Motor hazir'
                                        : 'Motor baglantisi kontrol edilmeli',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),
                              Text(
                                'Oyunlarini sadece analiz etme. Bir satranc sistemi kur.',
                                style: Theme.of(context)
                                    .textTheme
                                    .displayMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w900,
                                      color: const Color(0xFFF9F3E7),
                                      letterSpacing: -1.7,
                                      height: 1.02,
                                    ),
                              ),
                              const SizedBox(height: 14),
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 760),
                                child: Text(
                                  'ChessCoach, PGN importu, motor analizi ve antrenor katmanini tek bir masa etrafinda birlestirir. Hedef, her oyundan sonra net kararlar, temiz raporlar ve tekrar edilebilir bir gelisim rutini olusturmak.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        height: 1.55,
                                        color: const Color(0xFFD9D3C6),
                                      ),
                                ),
                              ),
                              const SizedBox(height: 24),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: const <Widget>[
                                  _HeroMetric(
                                    label: 'Calisma modu',
                                    value: 'Yerel oncelikli',
                                  ),
                                  _HeroMetric(
                                    label: 'Analiz omurgasi',
                                    value: 'Stockfish + coklu inceleme',
                                  ),
                                  _HeroMetric(
                                    label: 'Urun cikisi',
                                    value: 'Kontrol paneli + antrenor ozeti',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: <Widget>[
                            _ActionCard(
                              title: 'Yeni analiz',
                              subtitle:
                                  'PGN veya ChessBase dosyasi sec ve oyunu analiz ekranina tasi.',
                              actionLabel: 'Dosya sec',
                              icon: Icons.upload_file_rounded,
                              accent: Theme.of(context).colorScheme.primary,
                              onPressed: () async {
                                await importChessFile(context, controller!);
                                if (context.mounted &&
                                    ref.read(analysisProvider).game != null) {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const MobileAnalysisPage(),
                                    ),
                                  );
                                }
                              },
                            ),
                            _ActionCard(
                              title: 'Motor testi',
                              subtitle:
                                  'Baslangic pozisyonunda hizli bir analiz calistir.',
                              actionLabel: 'Test et',
                              icon: Icons.memory_rounded,
                              accent: Theme.of(context).colorScheme.secondary,
                              enabled: isEngineReady,
                              onPressed: () async {
                                await _runMobileMotorTest(
                                  context,
                                  controller!,
                                  openAnalysisOnSuccess: true,
                                );
                              },
                            ),
                            _ActionCard(
                              title: 'Ornek oyun',
                              subtitle:
                                  'Hazir bir PGN yukle ve analiz akisini dosya secmeden dene.',
                              actionLabel: 'Ornek oyunu ac',
                              icon: Icons.sports_esports_rounded,
                              accent: Theme.of(context).colorScheme.tertiary,
                              onPressed: () async {
                                await controller!.loadDemoGame();
                                if (context.mounted &&
                                    ref.read(analysisProvider).game != null) {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const MobileAnalysisPage(),
                                    ),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                        if (analysisState.error != null) ...<Widget>[
                          const SizedBox(height: 16),
                          Card(
                            color: Theme.of(context)
                                .colorScheme
                                .errorContainer
                                .withValues(alpha: 0.1),
                            child: ListTile(
                              leading: Icon(
                                Icons.error_outline_rounded,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              title: const Text('Son islem tamamlanamadi'),
                              subtitle: Text(analysisState.error!),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Card(
                          child: ListTile(
                            leading: Icon(
                              isEngineReady
                                  ? Icons.memory_rounded
                                  : Icons.warning_amber_rounded,
                              color: isEngineReady
                                  ? Theme.of(context).colorScheme.tertiary
                                  : Theme.of(context).colorScheme.error,
                            ),
                            title: Text(
                              isMobilePlatform
                                  ? 'Mobil Stockfish hazir'
                                  : stockfishLocation.exists
                                      ? 'Stockfish dosyasi bulundu'
                                      : 'Stockfish dosyasi eksik',
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isMobilePlatform
                                      ? 'Mobil uygulama yerlesik Stockfish motoru kullanir.'
                                      : stockfishLocation.exists
                                          ? 'Bulunan yol: ${stockfishLocation.resolvedPath}'
                                          : 'Aranan goreli yol: ${stockfishLocation.expectedRelativePath}',
                                ),
                                if (!isMobilePlatform &&
                                    !stockfishLocation.exists)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 4),
                                    child: Text(
                                      'Binary dosyasini bu adla koyup uygulamayi yeniden acin.',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Hizli baslangic',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  '1. `Ornek oyun` ile akisi hemen test et.',
                                ),
                                const Text(
                                  '2. Kendi PGN dosyanizi yukleyip analizi baslatin.',
                                ),
                                const Text(
                                  '3. Kritik anlar ve antrenor kartlarindan calisma plani çıkarın.',
                                ),
                                if (!isMobilePlatform &&
                                    !stockfishLocation.exists) ...<Widget>[
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Not: Motor testi ve tam analiz icin Stockfish dosya yolunun dogru olmasi gerekir.',
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: ProgressPeriod.values
                                  .map(
                                    (period) => _RecentFilterChip(
                                      label: period.label,
                                      selected: selectedPeriod == period,
                                      onTap: () => ref
                                          .read(
                                            selectedProgressPeriodProvider
                                                .notifier,
                                          )
                                          .state = period,
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        progressSnapshot.when(
                          data: (snapshot) {
                            if (snapshot == null) {
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(18),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'Gelisim ozeti',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                                fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        '${selectedPeriod.label} icin yeterli analizli oyun yok. Once birkac oyunu tam analizden gecirip tabloyu dolduralim.',
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'Gelisim ozeti',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${snapshot.periodLabel} • ${snapshot.dateRangeLabel}',
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(snapshot.headline),
                                    const SizedBox(height: 14),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 10,
                                      children: <Widget>[
                                        _MetricPill(
                                          label: 'Analiz',
                                          value:
                                              '${snapshot.analyzedGames} oyun',
                                          tone: const Color(0xFF1B4332),
                                        ),
                                        _MetricPill(
                                          label: 'Ort. CPL',
                                          value: snapshot.averageCentipawnLoss
                                              .toStringAsFixed(0),
                                          tone: const Color(0xFF9C6644),
                                        ),
                                        _MetricPill(
                                          label: 'Agir hata',
                                          value:
                                              '%${(snapshot.blunderRate * 100).toStringAsFixed(0)}',
                                          tone: const Color(0xFF9D0208),
                                        ),
                                        _MetricPill(
                                          label: 'Hata trendi',
                                          value: _formatTrendPercent(
                                            snapshot.blunderTrendDelta,
                                          ),
                                          tone: snapshot.blunderTrendDelta >= 0
                                              ? const Color(0xFF1B5E20)
                                              : const Color(0xFF9D0208),
                                        ),
                                        _MetricPill(
                                          label: 'Acilis',
                                          value:
                                              '${snapshot.distinctOpenings} acilis',
                                          tone: const Color(0xFF5F0F40),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF5EFE4),
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: Text(
                                        snapshot.hasTrend
                                            ? 'Son bolumde CPL ${_formatCplDelta(snapshot.trendDelta)} ve blunder hizi ${_formatTrendPercent(snapshot.blunderTrendDelta)} degisti.'
                                            : 'Trend karsilastirmasi icin biraz daha analiz birikmesi gerekiyor.',
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    _ProgressTrendChart(snapshot: snapshot),
                                    const SizedBox(height: 14),
                                    Text(
                                      'Faz dengesi',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                              fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 10,
                                      children: <Widget>[
                                        _MetricPill(
                                          label: 'Guclu',
                                          value: _phaseLabel(
                                            snapshot.strongestPhase,
                                          ),
                                          tone: const Color(0xFF1B5E20),
                                        ),
                                        _MetricPill(
                                          label: 'Kirilgan',
                                          value: _phaseLabel(
                                              snapshot.weakestPhase),
                                          tone: const Color(0xFFB26A00),
                                        ),
                                        if (snapshot.hasTrend)
                                          _MetricPill(
                                            label: 'CPL trend',
                                            value: _formatCplDelta(
                                                snapshot.trendDelta),
                                            tone: snapshot.isImproving
                                                ? const Color(0xFF1B5E20)
                                                : const Color(0xFF9D0208),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      'Bir sonraki odak',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                              fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 8),
                                    ...snapshot.recommendations.map(
                                      (item) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 6),
                                        child: Text('• $item'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                          loading: () => const Card(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Gelisim ozeti hazirlaniyor',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  SizedBox(height: 12),
                                  LinearProgressIndicator(),
                                ],
                              ),
                            ),
                          ),
                          error: (error, _) => Card(
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Gelisim ozeti yuklenemedi',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Veri okunurken bir sorun olustu. Detay: $error',
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (analysisState.isAnalyzing ||
                            analysisState.isLoading ||
                            analysisState.game != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'Aktif oturum',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      analysisState.game?.title ??
                                          'Hazirlanan analiz',
                                    ),
                                    if (analysisState.isAnalyzing) ...<Widget>[
                                      const SizedBox(height: 10),
                                      LinearProgressIndicator(
                                        value: analysisState.analysisProgress,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        analysisState.analysisStepLabel ??
                                            'Analiz suruyor',
                                      ),
                                    ] else if (analysisState
                                        .isLoading) ...<Widget>[
                                      const SizedBox(height: 10),
                                      const LinearProgressIndicator(),
                                      const SizedBox(height: 8),
                                      const Text('PGN ice aktariliyor'),
                                    ] else ...<Widget>[
                                      const SizedBox(height: 8),
                                      Text(
                                        analysisState.summary != null
                                            ? 'Analiz tamamlandi, sonuclar hazir.'
                                            : 'Oyun yuklendi, analiz baslatilmayi bekliyor.',
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    FilledButton.tonalIcon(
                                      onPressed: analysisState.game == null
                                          ? null
                                          : () async {
                                              await Navigator.of(context).push(
                                                MaterialPageRoute<void>(
                                                  builder: (_) =>
                                                      const MobileAnalysisPage(),
                                                ),
                                              );
                                            },
                                      icon:
                                          const Icon(Icons.open_in_new_rounded),
                                      label: const Text('Analize don'),
                                    ),
                                    if (analysisState.game != null &&
                                        !analysisState.isAnalyzing &&
                                        analysisState.summary ==
                                            null) ...<Widget>[
                                      const SizedBox(height: 8),
                                      FilledButton.icon(
                                        onPressed: isEngineReady
                                            ? controller!.analyzeCurrentGame
                                            : null,
                                        icon: const Icon(
                                          Icons.psychology_alt_outlined,
                                        ),
                                        label: const Text('Analizi baslat'),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 28),
                        Text(
                          'Son analizler',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        recentGames.when(
                          data: (games) {
                            final analyzedGames = games
                                .where((game) => game.summary != null)
                                .length;
                            final openingCount = games
                                .where((game) => game.opening != null)
                                .map((game) => game.opening!.eco)
                                .toSet()
                                .length;
                            final filteredGames = switch (_recentFilter) {
                              _RecentFilter.all => games,
                              _RecentFilter.analyzed => games
                                  .where((game) => game.summary != null)
                                  .toList(),
                              _RecentFilter.pending => games
                                  .where((game) => game.summary == null)
                                  .toList(),
                            };

                            if (games.isEmpty) {
                              return Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 520,
                                  ),
                                  child: Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Henuz kayitli analiz yok',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          const SizedBox(height: 10),
                                          const Text(
                                            'Ilk oyunuzu eklemek icin ornek oyun akisini deneyin veya kendi PGN dosyanizi secin.',
                                          ),
                                          const SizedBox(height: 16),
                                          Wrap(
                                            spacing: 10,
                                            runSpacing: 10,
                                            children: <Widget>[
                                              FilledButton.tonalIcon(
                                                onPressed: () async {
                                                  await controller!
                                                      .loadDemoGame();
                                                  if (context.mounted &&
                                                      ref
                                                              .read(
                                                                analysisProvider,
                                                              )
                                                              .game !=
                                                          null) {
                                                    await Navigator.of(
                                                      context,
                                                    ).push(
                                                      MaterialPageRoute<void>(
                                                        builder: (_) =>
                                                            const MobileAnalysisPage(),
                                                      ),
                                                    );
                                                  }
                                                },
                                                icon: const Icon(
                                                  Icons
                                                      .play_circle_outline_rounded,
                                                ),
                                                label: const Text(
                                                  'Ornek oyunu ac',
                                                ),
                                              ),
                                              OutlinedButton.icon(
                                                onPressed: () async {
                                                  await importChessFile(
                                                    context,
                                                    controller!,
                                                  );
                                                  if (context.mounted &&
                                                      ref
                                                              .read(
                                                                analysisProvider,
                                                              )
                                                              .game !=
                                                          null) {
                                                    await Navigator.of(
                                                      context,
                                                    ).push(
                                                      MaterialPageRoute<void>(
                                                        builder: (_) =>
                                                            const MobileAnalysisPage(),
                                                      ),
                                                    );
                                                  }
                                                },
                                                icon: const Icon(
                                                  Icons.upload_file_outlined,
                                                ),
                                                label: const Text('PGN sec'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }
                            return Column(
                              children: <Widget>[
                                Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Wrap(
                                          spacing: 10,
                                          runSpacing: 10,
                                          children: <Widget>[
                                            _MetricPill(
                                              label: 'Toplam oyun',
                                              value: '${games.length}',
                                              tone: const Color(0xFF1B4332),
                                            ),
                                            _MetricPill(
                                              label: 'Analizli',
                                              value: '$analyzedGames',
                                              tone: const Color(0xFF1B5E20),
                                            ),
                                            _MetricPill(
                                              label: 'Acilis',
                                              value: '$openingCount',
                                              tone: const Color(0xFF9C6644),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 14),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: <Widget>[
                                            _RecentFilterChip(
                                              label: 'Tumu',
                                              selected: _recentFilter ==
                                                  _RecentFilter.all,
                                              onTap: () => setState(
                                                () => _recentFilter =
                                                    _RecentFilter.all,
                                              ),
                                            ),
                                            _RecentFilterChip(
                                              label: 'Analizli',
                                              selected: _recentFilter ==
                                                  _RecentFilter.analyzed,
                                              onTap: () => setState(
                                                () => _recentFilter =
                                                    _RecentFilter.analyzed,
                                              ),
                                            ),
                                            _RecentFilterChip(
                                              label: 'Bekleyen',
                                              selected: _recentFilter ==
                                                  _RecentFilter.pending,
                                              onTap: () => setState(
                                                () => _recentFilter =
                                                    _RecentFilter.pending,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ListView.separated(
                                  itemCount: filteredGames.length,
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 12),
                                  itemBuilder: (context, index) {
                                    final game = filteredGames[index];
                                    final summary = game.summary;
                                    final analyzed = summary != null;
                                    return Card(
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(20),
                                        onTap: () async {
                                          await controller!.loadGame(game);
                                          if (context.mounted) {
                                            await Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    const MobileAnalysisPage(),
                                              ),
                                            );
                                          }
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Row(
                                                children: <Widget>[
                                                  Expanded(
                                                    child: Text(
                                                      game.localizedTitle,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .titleMedium
                                                          ?.copyWith(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                    ),
                                                  ),
                                                  _MetricPill(
                                                    label: analyzed
                                                        ? 'Durum'
                                                        : 'Bekliyor',
                                                    value: analyzed
                                                        ? 'Analiz hazir'
                                                        : 'Sadece PGN',
                                                    tone: analyzed
                                                        ? const Color(
                                                            0xFF1B5E20,
                                                          )
                                                        : const Color(
                                                            0xFFB26A00,
                                                          ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  const Icon(
                                                    Icons.arrow_forward_rounded,
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                [
                                                  if (game.opening != null)
                                                    game.opening!
                                                        .localizedDisplayName,
                                                  if (game.result != null)
                                                    'Sonuc: ${game.result}',
                                                ].join(' • '),
                                              ),
                                              if (game.createdAt !=
                                                  null) ...<Widget>[
                                                const SizedBox(height: 6),
                                                Text(
                                                  _formatTimestamp(
                                                    game.createdAt!,
                                                  ),
                                                  style: Theme.of(
                                                    context,
                                                  ).textTheme.bodySmall,
                                                ),
                                              ],
                                              if (summary != null) ...<Widget>[
                                                const SizedBox(height: 12),
                                                Wrap(
                                                  spacing: 8,
                                                  runSpacing: 8,
                                                  children: <Widget>[
                                                    _MetricPill(
                                                      label: 'Icgorü',
                                                      value:
                                                          '${summary.insights.length}',
                                                      tone: const Color(
                                                        0xFF1B4332,
                                                      ),
                                                    ),
                                                    _MetricPill(
                                                      label: 'Kural',
                                                      value:
                                                          '${summary.nextGameRules.length}',
                                                      tone: const Color(
                                                        0xFF9C6644,
                                                      ),
                                                    ),
                                                    _MetricPill(
                                                      label: 'Odak',
                                                      value:
                                                          '${summary.trainingFocus.length}',
                                                      tone: const Color(
                                                        0xFF5F0F40,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 10),
                                                Text(
                                                  summary.summary,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  summary.confidenceNote,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(
                                                    context,
                                                  ).textTheme.bodySmall,
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            );
                          },
                          error: (error, _) =>
                              Center(child: Text(error.toString())),
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileShell(
    BuildContext context, {
    required _AnalysisControllerReader controller,
    required AnalysisState analysisState,
    required AppProfile? currentProfile,
    required AsyncValue<List<StoredGame>> recentGames,
    required ProgressPeriod selectedPeriod,
    required AsyncValue<ProgressSnapshot?> progressSnapshot,
    required AsyncValue<OpeningProfileSnapshot?> openingSnapshot,
    required AsyncValue<WeeklyTrainingPlan?> weeklyPlan,
    required AsyncValue<WeeklyReportSnapshot?> weeklyReport,
    required AsyncValue<PuzzleFocusSnapshot?> puzzleFocusSnapshot,
    required AsyncValue<ProfileCoachSnapshot?> profileCoachSnapshot,
    required AsyncValue<PuzzleWorkspaceSnapshot?> gmPuzzleWorkspaceSnapshot,
    required AsyncValue<List<StoredGame>> recentLichessGames,
    required AsyncValue<List<StoredGame>> recentChessComGames,
    required AsyncValue<TrainingDataIndexSnapshot> trainingDataIndexSnapshot,
    required DeviceSyncState syncState,
    required CloudBackupState cloudBackupState,
    required fluent.ThemeMode themeMode,
    required StockfishLocation stockfishLocation,
    required bool isEngineReady,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final shellBackground = Theme.of(context).scaffoldBackgroundColor;
    final headerBackground = scheme.surfaceContainerHigh;
    final accent = scheme.primary;
    final activeGame = analysisState.game;
    final headerTitle = activeGame?.localizedTitle ?? 'Oyun secilmedi';

    return Scaffold(
      backgroundColor: shellBackground,
      appBar: AppBar(
        backgroundColor: headerBackground,
        elevation: 0,
        titleSpacing: 12,
        title: _MobileShellBrand(displayName: currentProfile?.displayName),
        actions: <Widget>[
          IconButton(
            tooltip: 'Cikis yap',
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
            },
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: scheme.surface,
        elevation: 0,
        height: 62,
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        selectedIndex: _MobileShellSection.values.indexOf(_mobileSection),
        onDestinationSelected: (index) {
          setState(() {
            _mobileSection = _MobileShellSection.values[index];
          });
        },
        destinations: const <Widget>[
          NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            label: 'Masa',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_graph_rounded),
            label: 'Analiz',
          ),
          NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            label: 'Koc',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_rounded),
            label: 'Oyunlar',
          ),
          NavigationDestination(
            icon: Icon(Icons.extension_rounded),
            label: 'Puzzle',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Ayar',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: KeyedSubtree(
                key: ValueKey<String>('mobile-section-${_mobileSection.name}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ..._buildMobileSectionContent(
                      context,
                      controller: controller,
                      analysisState: analysisState,
                      recentGames: recentGames,
                      selectedPeriod: selectedPeriod,
                      progressSnapshot: progressSnapshot,
                      openingSnapshot: openingSnapshot,
                      weeklyPlan: weeklyPlan,
                      weeklyReport: weeklyReport,
                      puzzleFocusSnapshot: puzzleFocusSnapshot,
                      profileCoachSnapshot: profileCoachSnapshot,
                      gmPuzzleWorkspaceSnapshot: gmPuzzleWorkspaceSnapshot,
                      recentLichessGames: recentLichessGames,
                      recentChessComGames: recentChessComGames,
                      trainingDataIndexSnapshot: trainingDataIndexSnapshot,
                      syncState: syncState,
                      cloudBackupState: cloudBackupState,
                      themeMode: themeMode,
                      stockfishLocation: stockfishLocation,
                      isEngineReady: isEngineReady,
                      headerTitle: headerTitle,
                      accent: accent,
                      activeGame: activeGame,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEngineSelectionDialog(BuildContext context) async {
    final currentCustomPath = EngineFactory.mobileCustomEnginePath;
    var useEmbedded = EngineFactory.useEmbeddedMobileEngine;
    final customPathController = TextEditingController(text: currentCustomPath);
    final scheme = Theme.of(context).colorScheme;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              backgroundColor: scheme.surface,
              title: Text(
                'Motor secimi',
                style: TextStyle(color: scheme.onSurface),
              ),
              content: RadioGroup<bool>(
                groupValue: useEmbedded,
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => useEmbedded = value);
                  }
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const RadioListTile<bool>(
                      value: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('Yerlesik Stockfish'),
                      subtitle: Text(
                        'Mobilde en stabil secenek. Motor testi ve analiz icin onerilir.',
                      ),
                    ),
                    RadioListTile<bool>(
                      value: false,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ozel motor yolu'),
                      subtitle: Text(
                        isMobilePlatform
                            ? 'Android tarafinda deneme amaclidir. Calisabilir bir binary yolu secmeniz gerekir.'
                            : 'Masaustunde ozel Stockfish yolu kullanir.',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: customPathController,
                      enabled: !useEmbedded,
                      decoration: const InputDecoration(
                        labelText: 'Motor yolu',
                        hintText: 'Stockfish binary yolu',
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (!useEmbedded)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final result = await FilePicker.platform.pickFiles(
                              dialogTitle:
                                  'Stockfish motorunu secin (.exe veya binary)',
                            );
                            final path = result?.files.single.path;
                            if (path == null || path.trim().isEmpty) {
                              return;
                            }
                            customPathController.text = path;
                          },
                          icon: const Icon(Icons.folder_open_rounded),
                          label: const Text('Dosya sec'),
                        ),
                      ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Iptal'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true || !context.mounted) {
      return;
    }

    final customPath = customPathController.text.trim();
    if (!useEmbedded && customPath.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ozel motor yolu bos birakilamaz.')),
      );
      return;
    }

    if (!useEmbedded) {
      final file = File(customPath);
      if (!file.existsSync()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Secilen motor dosyasi bulunamadi.')),
        );
        return;
      }
      if (!isMobilePlatform) {
        final envFile = File(
          [
            Directory.current.absolute.path,
            'engine_path.txt',
          ].join(Platform.pathSeparator),
        );
        envFile.writeAsStringSync(customPath);
      }
    }

    EngineFactory.configureMobileEngine(
      useEmbedded: useEmbedded,
      customPath: useEmbedded ? null : customPath,
    );
    await ref.read(appDatabaseProvider).setMobileEnginePreference(
          useEmbedded: useEmbedded,
          customPath: useEmbedded ? null : customPath,
        );
    if (!context.mounted) {
      return;
    }
    ref.invalidate(chessEngineProvider);
    ref.invalidate(analysisProvider);
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          useEmbedded
              ? 'Yerlesik motor secildi.'
              : 'Ozel motor kaydedildi: $customPath',
        ),
      ),
    );
  }

  Future<void> _runMobileMotorTest(
    BuildContext context,
    AnalysisController controller, {
    bool openAnalysisOnSuccess = false,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    await controller.analyzeStartPosition();
    if (!context.mounted) {
      return;
    }
    final analysisState = ref.read(analysisProvider);
    if (analysisState.error case final error?) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    if (analysisState.analyses.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Motor testi sonuc vermedi.')),
      );
      return;
    }
    messenger.showSnackBar(
      const SnackBar(content: Text('Motor testi tamamlandi.')),
    );
    if (openAnalysisOnSuccess) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const MobileAnalysisPage(),
        ),
      );
    }
  }

  Future<void> _showCloudEvalTokenDialog(BuildContext context) async {
    final current = await ref.read(appDatabaseProvider).cloudEvalToken();
    if (!context.mounted) {
      return;
    }
    final controller = TextEditingController(text: current ?? '');
    final scheme = Theme.of(context).colorScheme;
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: scheme.surface,
            title: Text(
              'Cloud Eval token',
              style: TextStyle(color: scheme.onSurface),
            ),
            content: TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Lichess API token (opsiyonel)',
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Iptal'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Kaydet'),
              ),
            ],
          );
        },
      );
      if (!context.mounted || saved != true) {
        return;
      }
      await ref
          .read(appDatabaseProvider)
          .setCloudEvalToken(controller.text.trim());
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cloud Eval token kaydedildi.')),
      );
    } finally {
      controller.dispose();
    }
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Egitim verisi yeniden indexlendi.'),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Egitim verisi yenilenemedi: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isRefreshingTrainingData = false);
      }
    }
  }

  Future<void> _showProfileEditDialog(BuildContext context) async {
    final profile = ref.read(authProvider).valueOrNull;
    if (profile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil oturumu bulunamadi.')),
      );
      return;
    }

    final displayNameController =
        TextEditingController(text: profile.displayName);
    final usernameController = TextEditingController(text: profile.username);
    final emailController = TextEditingController(text: profile.email ?? '');
    final passwordController = TextEditingController();
    final scheme = Theme.of(context).colorScheme;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: scheme.surface,
          title: Text(
            'Profili duzenle',
            style: TextStyle(color: scheme.onSurface),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: displayNameController,
                  decoration: const InputDecoration(
                    labelText: 'Gorunen ad',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: usernameController,
                  decoration: const InputDecoration(
                    labelText: 'Kullanici adi',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailController,
                  decoration: const InputDecoration(
                    labelText: 'E-posta',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: profile.isGoogleProfile
                        ? 'Yeni uygulama sifresi'
                        : 'Yeni sifre',
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Iptal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Kaydet'),
            ),
          ],
        );
      },
    );

    if (saved != true || !context.mounted) {
      return;
    }

    try {
      await ref.read(authProvider.notifier).updateProfile(
            username: usernameController.text,
            displayName: displayNameController.text,
            email: emailController.text,
            password: passwordController.text,
          );
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil bilgileri kaydedildi.')),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Bad state: ', ''),
          ),
        ),
      );
    }
  }

  Widget _buildMobileDashboardPanel(
    BuildContext context, {
    required AsyncValue<ProgressSnapshot?> progressSnapshot,
    required AsyncValue<OpeningProfileSnapshot?> openingSnapshot,
    required AsyncValue<WeeklyTrainingPlan?> weeklyPlan,
    required AsyncValue<WeeklyReportSnapshot?> weeklyReport,
    required AsyncValue<PuzzleFocusSnapshot?> puzzleFocusSnapshot,
    required AsyncValue<ProfileCoachSnapshot?> profileCoachSnapshot,
    required AsyncValue<PuzzleWorkspaceSnapshot?> gmPuzzleWorkspaceSnapshot,
    required AsyncValue<List<StoredGame>> recentGames,
    required ProgressPeriod selectedPeriod,
    _MobileDashboardTab? forcedTab,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final activeTab = forcedTab ?? _mobileTab;
    final lichessProgress = ref.watch(lichessProgressSnapshotProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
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
              _MobileDashboardTabButton(
                label: 'Gelisim',
                selected: activeTab == _MobileDashboardTab.progress,
                onTap: () => setState(
                  () => _mobileTab = _MobileDashboardTab.progress,
                ),
              ),
              _MobileDashboardTabButton(
                label: 'Acilis',
                selected: activeTab == _MobileDashboardTab.opening,
                onTap: () => setState(
                  () => _mobileTab = _MobileDashboardTab.opening,
                ),
              ),
              _MobileDashboardTabButton(
                label: 'Plan',
                selected: activeTab == _MobileDashboardTab.plan,
                onTap: () => setState(
                  () => _mobileTab = _MobileDashboardTab.plan,
                ),
              ),
              _MobileDashboardTabButton(
                label: 'Rapor',
                selected: activeTab == _MobileDashboardTab.report,
                onTap: () => setState(
                  () => _mobileTab = _MobileDashboardTab.report,
                ),
              ),
              _MobileDashboardTabButton(
                label: 'Oyunlar',
                selected: activeTab == _MobileDashboardTab.games,
                onTap: () => setState(
                  () => _mobileTab = _MobileDashboardTab.games,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (activeTab == _MobileDashboardTab.progress)
          progressSnapshot.when(
            data: (snapshot) {
              if (snapshot == null) {
                return Text(
                  '${selectedPeriod.label} icin yeterli analizli oyun yok.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Gelisim penceresi',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    snapshot.headline,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _ShellStatusChip(
                        label: 'Pencere',
                        value: snapshot.periodLabel,
                      ),
                      _ShellStatusChip(
                        label: 'Analiz',
                        value: '${snapshot.analyzedGames}',
                      ),
                      _ShellStatusChip(
                        label: 'CPL',
                        value: snapshot.averageCentipawnLoss.toStringAsFixed(0),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: <Widget>[
                      SizedBox(
                        width: 150,
                        child: _MobileInsightCard(
                          title: 'Trend',
                          body:
                              '${snapshot.isImproving ? 'Toparlaniyor' : 'Dagiliyor'} • ${_formatCplDelta(snapshot.trendDelta)}',
                        ),
                      ),
                      SizedBox(
                        width: 150,
                        child: _MobileInsightCard(
                          title: 'Tarih araligi',
                          body: snapshot.dateRangeLabel,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _MobileMetricCard(
                    title: 'Gelisim ozeti',
                    rows: <MapEntry<String, String>>[
                      MapEntry('Pencere', snapshot.periodLabel),
                      MapEntry('Analizli oyun', '${snapshot.analyzedGames}'),
                      MapEntry(
                        'Ort. CPL',
                        snapshot.averageCentipawnLoss.toStringAsFixed(0),
                      ),
                      MapEntry(
                        'Agir hata',
                        '%${(snapshot.blunderRate * 100).toStringAsFixed(1)}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  lichessProgress.when(
                    data: (remote) {
                      if (remote == null || remote.series.isEmpty) {
                        return _MobileInsightCard(
                          title: 'Lichess gelisim',
                          body:
                              'Lichess rating karsilastirmasi icin Oyunlar sekmesinden bir Lichess kullanici adi kaydedin.',
                        );
                      }
                      final dominant = remote.series.first;
                      final delta = dominant.delta30d >= 0
                          ? '+${dominant.delta30d}'
                          : '${dominant.delta30d}';
                      return _MobileInsightCard(
                        title: 'Lichess ${remote.username}',
                        body:
                            '${dominant.label}: ${dominant.latestRating}\n30 gun: $delta\nOyun: ${dominant.games}\n\n${remote.headline}',
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (error, _) => Text(
                      error.toString(),
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: ProgressPeriod.values
                        .map(
                          (period) => _ShellFilterChip(
                            label: period.label,
                            selected: selectedPeriod == period,
                            onTap: () => ref
                                .read(selectedProgressPeriodProvider.notifier)
                                .state = period,
                          ),
                        )
                        .toList(),
                  ),
                ],
              );
            },
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => Text(
              error.toString(),
              style: TextStyle(color: scheme.error),
            ),
          ),
        if (activeTab == _MobileDashboardTab.opening)
          openingSnapshot.when(
            data: (snapshot) {
              if (snapshot == null) {
                return Text(
                  'Acilis profili icin yeterli analiz yok.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Acilis penceresi',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    snapshot.headline,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _ShellStatusChip(
                        label: 'Pencere',
                        value: snapshot.period.label,
                      ),
                      _ShellStatusChip(
                        label: 'Acilis',
                        value: '${snapshot.distinctOpenings}',
                      ),
                      _ShellStatusChip(
                        label: 'Analiz',
                        value: '${snapshot.analyzedGames}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (snapshot.weakestOpening != null)
                    _MobileInsightCard(
                      title: 'Zayif halka',
                      body:
                          '${snapshot.weakestOpening!.eco} ${snapshot.weakestOpening!.openingName} • ${snapshot.weakestOpening!.gamesCount} oyun • CPL ${snapshot.weakestOpening!.averageCentipawnLoss.toStringAsFixed(0)}',
                    ),
                  if (snapshot.weakestOpening != null)
                    const SizedBox(height: 10),
                  const SizedBox(height: 14),
                  ...snapshot.topOpenings.take(3).map(
                        (entry) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _MobileListTile(
                            title: '${entry.eco} ${entry.openingName}',
                            subtitle:
                                '${entry.gamesCount} oyun • Kayip ${entry.averageCentipawnLoss.toStringAsFixed(0)}',
                            trailing:
                                '%${(entry.blunderRate * 100).toStringAsFixed(0)}',
                          ),
                        ),
                      ),
                  if (snapshot.recommendations.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    ...snapshot.recommendations.take(2).map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _MobileInsightCard(
                              title: 'Acilis tavsiyesi',
                              body: item,
                            ),
                          ),
                        ),
                  ],
                ],
              );
            },
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => Text(
              error.toString(),
              style: TextStyle(color: scheme.error),
            ),
          ),
        if (activeTab == _MobileDashboardTab.plan)
          weeklyPlan.when(
            data: (plan) {
              if (plan == null) {
                return Text(
                  'Haftalik plan icin daha fazla veri gerekiyor.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Plan penceresi',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    plan.headline,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _ShellStatusChip(
                        label: 'Odak',
                        value: plan.primaryFocus,
                      ),
                      _ShellStatusChip(
                        label: 'Sure',
                        value: '${plan.totalMinutes} dk',
                      ),
                      _ShellStatusChip(
                        label: 'Seans',
                        value: '${plan.sessions.length}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _MobileInsightCard(
                    title: 'Plan omurgasi',
                    body:
                        '${plan.primaryFocus} • ${plan.totalMinutes} dk • ${plan.sessions.length} seans',
                  ),
                  const SizedBox(height: 14),
                  ...plan.sessions.take(3).map(
                        (session) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _MobileListTile(
                            title: session.title == 'Oturum'
                                ? session.focus
                                : '${session.title} • ${session.focus}',
                            subtitle: session.drill,
                            trailing: '${session.durationMinutes} dk',
                          ),
                        ),
                      ),
                ],
              );
            },
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => Text(
              error.toString(),
              style: TextStyle(color: scheme.error),
            ),
          ),
        if (activeTab == _MobileDashboardTab.report)
          weeklyReport.when(
            data: (report) {
              if (report == null) {
                return Text(
                  'Haftalik rapor icin yeterli veri yok.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Rapor penceresi',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    report.headline,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _ShellStatusChip(
                        label: 'Baslik',
                        value: report.title,
                      ),
                      if (report.focusAreas.isNotEmpty)
                        _ShellStatusChip(
                          label: 'Odak',
                          value: '${report.focusAreas.length}',
                        ),
                      _ShellStatusChip(
                        label: 'Ozet',
                        value: '${report.summaryPoints.length}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _MobileInsightCard(
                    title: 'Sonraki adim',
                    body: report.nextStep,
                  ),
                  const SizedBox(height: 14),
                  ...report.summaryPoints.take(3).map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _MobileInsightCard(
                            title: 'Haftalik not',
                            body: item,
                          ),
                        ),
                      ),
                  if (report.focusAreas.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    _MobileInsightCard(
                      title: 'Odak alanlari',
                      body: report.focusAreas.take(3).join(' • '),
                    ),
                  ],
                ],
              );
            },
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => Text(
              error.toString(),
              style: TextStyle(color: scheme.error),
            ),
          ),
        if (activeTab == _MobileDashboardTab.games)
          recentGames.when(
            data: (games) {
              if (games.isEmpty) {
                return Text(
                  'Gosterilecek oyun yok.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _ShellStatusChip(
                        label: 'Toplam',
                        value: '${games.length}',
                      ),
                      _ShellStatusChip(
                        label: 'Analizli',
                        value:
                            '${games.where((game) => game.summary != null).length}',
                      ),
                      _ShellStatusChip(
                        label: 'Son acilis',
                        value: games.first.opening?.eco ?? '-',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ...games.take(4).map((game) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MobileListTile(
                        title: game.localizedTitle,
                        subtitle: [
                          game.opening?.localizedDisplayName ??
                              'Acilis tespit edilmedi',
                          _formatTimestamp(game.createdAt ?? DateTime.now())
                              .split(' • ')
                              .first,
                        ].join(' • '),
                        trailing: game.summary == null ? 'Bekliyor' : 'Hazir',
                      ),
                    );
                  }),
                ],
              );
            },
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => Text(
              error.toString(),
              style: TextStyle(color: scheme.error),
            ),
          ),
      ],
    );
  }

  List<Widget> _buildMobileSectionContent(
    BuildContext context, {
    required _AnalysisControllerReader controller,
    required AnalysisState analysisState,
    required AsyncValue<List<StoredGame>> recentGames,
    required ProgressPeriod selectedPeriod,
    required AsyncValue<ProgressSnapshot?> progressSnapshot,
    required AsyncValue<OpeningProfileSnapshot?> openingSnapshot,
    required AsyncValue<WeeklyTrainingPlan?> weeklyPlan,
    required AsyncValue<WeeklyReportSnapshot?> weeklyReport,
    required AsyncValue<PuzzleFocusSnapshot?> puzzleFocusSnapshot,
    required AsyncValue<ProfileCoachSnapshot?> profileCoachSnapshot,
    required AsyncValue<PuzzleWorkspaceSnapshot?> gmPuzzleWorkspaceSnapshot,
    required AsyncValue<List<StoredGame>> recentLichessGames,
    required AsyncValue<List<StoredGame>> recentChessComGames,
    required AsyncValue<TrainingDataIndexSnapshot> trainingDataIndexSnapshot,
    required DeviceSyncState syncState,
    required CloudBackupState cloudBackupState,
    required fluent.ThemeMode themeMode,
    required StockfishLocation stockfishLocation,
    required bool isEngineReady,
    required String headerTitle,
    required Color accent,
    required StoredGame? activeGame,
  }) {
    final deskPanels = <Widget>[
      _buildMobileOverviewCard(
        context,
        analysisState: analysisState,
        progressSnapshot: progressSnapshot,
        openingSnapshot: openingSnapshot,
        isEngineReady: isEngineReady,
        headerTitle: headerTitle,
        accent: accent,
        controller: controller,
        activeGame: activeGame,
      ),
      const SizedBox(height: 12),
      _buildMobileLiveEventsCard(context),
      const SizedBox(height: 12),
      _buildMobileRecentGamesCard(
        context,
        recentGames: recentGames,
        controller: controller,
        accent: accent,
      ),
    ];

    switch (_mobileSection) {
      case _MobileShellSection.desk:
        return deskPanels;
      case _MobileShellSection.batch:
        return <Widget>[
          _buildMobileBatchWorkspace(
            context,
            controller: controller,
            analysisState: analysisState,
            recentGames: recentGames,
            isEngineReady: isEngineReady,
            activeGame: activeGame,
          ),
          const SizedBox(height: 12),
          _buildMobileRecentGamesCard(
            context,
            recentGames: recentGames,
            controller: controller,
            accent: accent,
          ),
        ];
      case _MobileShellSection.coach:
        return <Widget>[
          _MobilePanelCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                profileCoachSnapshot.when(
                  data: (snapshot) {
                    if (snapshot == null) {
                      return const _MobileInsightCard(
                        title: 'Antrenor bekleniyor',
                        body:
                            'Yeterli analiz geldikce oyuncu profili, tekrar eden hatalar ve antrenman mavisi burada gorunecek.',
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          snapshot.headline,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            _ShellStatusChip(
                              label: 'Analiz',
                              value: '${snapshot.analyzedGames}',
                            ),
                            _ShellStatusChip(
                              label: 'Hamle',
                              value: '${snapshot.totalAnnotatedMoves}',
                            ),
                            _ShellStatusChip(
                              label: 'Acilis',
                              value: '${snapshot.openingAdvice.length}',
                            ),
                            _ShellStatusChip(
                              label: 'Plan',
                              value: '${snapshot.trainingBlueprint.length}',
                            ),
                          ],
                        ),
                        _MobileInsightCard(
                          title: 'Guven notu',
                          body: snapshot.confidenceNote,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Text(
                              'Koc detaylari',
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () => setState(
                                () => _showCoachDetails = !_showCoachDetails,
                              ),
                              icon: Icon(
                                _showCoachDetails
                                    ? Icons.expand_less_rounded
                                    : Icons.expand_more_rounded,
                                size: 16,
                              ),
                              label:
                                  Text(_showCoachDetails ? 'Gizle' : 'Goster'),
                            ),
                          ],
                        ),
                        if (_showCoachDetails) ...<Widget>[
                          const SizedBox(height: 8),
                          _MobileInsightCard(
                            title: 'Oyuncu profili',
                            body: snapshot.playerProfile,
                          ),
                          const SizedBox(height: 8),
                          _MobileInsightCard(
                            title: 'Genel degerlendirme',
                            body: snapshot.overallAssessment,
                          ),
                          const SizedBox(height: 8),
                          if (snapshot.recurringMistakes.isNotEmpty)
                            _MobileInsightCard(
                              title: 'Tekrarlayan hata',
                              body: snapshot.recurringMistakes.first,
                            ),
                          if (snapshot.openingAdvice.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 8),
                            _MobileInsightCard(
                              title: 'Acilis tavsiyesi',
                              body: snapshot.openingAdvice.take(2).join(' • '),
                            ),
                          ],
                          if (snapshot.gameAdvice.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 8),
                            _MobileInsightCard(
                              title: 'Oyun ici tavsiye',
                              body: snapshot.gameAdvice.take(2).join(' • '),
                            ),
                          ],
                          if (snapshot
                              .trainingBlueprint.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 8),
                            _MobileInsightCard(
                              title: 'Antrenman plani',
                              body: snapshot.trainingBlueprint
                                  .take(3)
                                  .join(' • '),
                            ),
                          ],
                        ],
                      ],
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (error, _) => Text(
                    error.toString(),
                    style: TextStyle(color: scheme.error),
                  ),
                ),
                const SizedBox(height: 12),
                _buildMobileDashboardPanel(
                  context,
                  progressSnapshot: progressSnapshot,
                  openingSnapshot: openingSnapshot,
                  weeklyPlan: weeklyPlan,
                  weeklyReport: weeklyReport,
                  puzzleFocusSnapshot: puzzleFocusSnapshot,
                  profileCoachSnapshot: profileCoachSnapshot,
                  gmPuzzleWorkspaceSnapshot: gmPuzzleWorkspaceSnapshot,
                  recentGames: recentGames,
                  selectedPeriod: selectedPeriod,
                  forcedTab: _MobileDashboardTab.plan,
                ),
              ],
            ),
          ),
        ];
      case _MobileShellSection.games:
        return <Widget>[
          _MobilePanelCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Oyun kutuphanesi',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tek ekrandan oyun ekle, kaynagi sec ve arsivi ac.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _MobileActionPill(
                      label: 'Tahtada oyna',
                      icon: Icons.edit_note_rounded,
                      onTap: () async {
                        final request =
                            await _showManualGameStartDialog(context);
                        if (request == null) {
                          return;
                        }
                        await controller().startManualGame(
                          whitePlayer: request.whitePlayer,
                          blackPlayer: request.blackPlayer,
                          initialFen: request.initialFen,
                        );
                        if (!context.mounted) {
                          return;
                        }
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const MobileAnalysisPage(),
                          ),
                        );
                      },
                    ),
                    _MobileActionPill(
                      label: 'PGN/CBH al',
                      icon: Icons.upload_file_rounded,
                      onTap: () async {
                        final outcome = await importChessFile(
                          context,
                          controller(),
                        );
                        if (!context.mounted) {
                          return;
                        }
                        if (outcome == CbhBrowserOutcome.opened) {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const MobileAnalysisPage(),
                            ),
                          );
                          return;
                        }
                        setState(
                          () => _mobileGamesSource = _MobileGamesSource.local,
                        );
                      },
                    ),
                    _MobileActionPill(
                      label: 'Bulut senkron',
                      icon: Icons.sync_alt_rounded,
                      filled: true,
                      onTap: () async {
                        await _showSmartCloudSyncDialog(
                          context,
                          controller: controller,
                        );
                      },
                    ),
                    _MobileActionPill(
                      label: 'Tekrar cek',
                      icon: Icons.history_toggle_off_rounded,
                      onTap: () async {
                        await _runSmartCloudSyncFromSaved(
                          context,
                          controller: controller,
                        );
                      },
                    ),
                    _MobileActionPill(
                      label: 'Lichess ice aktar',
                      icon: Icons.cloud_download_rounded,
                      onTap: () async {
                        setState(
                          () => _mobileGamesSource = _MobileGamesSource.lichess,
                        );
                        await _showCloudImportDialog(
                          context,
                          title: 'Lichess ice aktar',
                          hintText: 'Lichess kullanici adi',
                          onImport: (request) => controller().importLichessGames(
                            username: request.username,
                            maxGames: request.maxGames,
                            fromDate: request.fromDate,
                            toDate: request.toDate,
                            ratedOnly: request.ratedOnly,
                            timeClasses: request.timeClasses,
                          ),
                        );
                      },
                    ),
                    _MobileActionPill(
                      label: 'Chess.com ice aktar',
                      icon: Icons.cloud_sync_outlined,
                      onTap: () async {
                        setState(
                          () =>
                              _mobileGamesSource = _MobileGamesSource.chessCom,
                        );
                        await _showCloudImportDialog(
                          context,
                          title: 'Chess.com ice aktar',
                          hintText: 'Chess.com kullanici adi',
                          onImport: (request) => controller().importChessComGames(
                            username: request.username,
                            maxGames: request.maxGames,
                            fromDate: request.fromDate,
                            toDate: request.toDate,
                            ratedOnly: request.ratedOnly,
                            timeClasses: request.timeClasses,
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                recentGames.when(
                  data: (games) {
                    final analyzed =
                        games.where((game) => game.summary != null).length;
                    final lichessCount =
                        recentLichessGames.valueOrNull?.length ?? 0;
                    final chessComCount =
                        recentChessComGames.valueOrNull?.length ?? 0;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            _ShellStatusChip(
                              label: 'Toplam',
                              value: '${games.length}',
                            ),
                            _ShellStatusChip(
                              label: 'Analizli',
                              value: '$analyzed',
                            ),
                            _ShellStatusChip(
                              label: 'Bekleyen',
                              value: '${games.length - analyzed}',
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _MobileInsightCard(
                          title: 'Kutuphane ozeti',
                          body: games.isEmpty
                              ? 'Kutuphane bos. Ilk oyunu ekledigimizde son durum burada gorunecek.'
                              : 'Son oyun: ${games.first.localizedTitle}\nYerel: ${games.length} • Lichess: $lichessCount • Chess.com: $chessComCount\nAnaliz durumu: $analyzed/${games.length}',
                        ),
                      ],
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (error, _) => Text(
                    error.toString(),
                    style: TextStyle(color: scheme.error),
                  ),
                ),
                const SizedBox(height: 12),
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
                      _MobileDashboardTabButton(
                        label: 'Yerel',
                        selected:
                            _mobileGamesSource == _MobileGamesSource.local,
                        onTap: () => setState(
                          () => _mobileGamesSource = _MobileGamesSource.local,
                        ),
                      ),
                      _MobileDashboardTabButton(
                        label: 'Lichess',
                        selected:
                            _mobileGamesSource == _MobileGamesSource.lichess,
                        onTap: () => setState(
                          () => _mobileGamesSource = _MobileGamesSource.lichess,
                        ),
                      ),
                      _MobileDashboardTabButton(
                        label: 'Chess.com',
                        selected:
                            _mobileGamesSource == _MobileGamesSource.chessCom,
                        onTap: () => setState(
                          () =>
                              _mobileGamesSource = _MobileGamesSource.chessCom,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_mobileGamesSource != _MobileGamesSource.local) ...<Widget>[
                  const SizedBox(height: 10),
                  _buildMobileImportSourcesCard(
                    context,
                    controller: controller,
                    recentLichessGames: recentLichessGames,
                    recentChessComGames: recentChessComGames,
                  ),
                ],
              ],
            ),
          ),
          _buildMobileSourceGamesCard(
            context,
            controller: controller,
            accent: accent,
            localGames: recentGames,
            lichessGames: recentLichessGames,
            chessComGames: recentChessComGames,
          ),
          const SizedBox(height: 12),
          _MobileInsightCard(
            title: 'Hizli ipucu',
            body:
                'Kaynak seciminden sonra listedeki oyunu acip analiz veya varyant moduna gecebilirsiniz.',
          ),
        ];
      case _MobileShellSection.puzzle:
        return <Widget>[
          _MobilePanelCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _MobileInsightCard(
                  title: 'Puzzle merkezi',
                  tone: _mobilePuzzleSource == _MobilePuzzleSource.personal
                      ? scheme.secondary
                      : _mobilePuzzleSource == _MobilePuzzleSource.gm
                          ? scheme.tertiary
                          : scheme.primary,
                  body: [
                    _mobilePuzzleSource == _MobilePuzzleSource.personal
                        ? 'Kaynak: Kisisel puzzle akisi'
                        : _mobilePuzzleSource == _MobilePuzzleSource.gm
                            ? 'Kaynak: GM puzzle havuzu'
                            : 'Kaynak: Online puzzle havuzu',
                    'Puzzle puani: ${ref.watch(authProvider).valueOrNull?.puzzleScore ?? 1200}',
                    'Bu alan kisa ozet + istege bagli detay mantigiyla calisir.',
                  ].join('\n'),
                ),
                const SizedBox(height: 12),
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
                      _MobileDashboardTabButton(
                        label: 'Kisisel',
                        selected:
                            _mobilePuzzleSource == _MobilePuzzleSource.personal,
                        onTap: () => setState(
                          () => _mobilePuzzleSource =
                              _MobilePuzzleSource.personal,
                        ),
                      ),
                      _MobileDashboardTabButton(
                        label: 'GM',
                        selected: _mobilePuzzleSource == _MobilePuzzleSource.gm,
                        onTap: () => setState(
                          () => _mobilePuzzleSource = _MobilePuzzleSource.gm,
                        ),
                      ),
                      _MobileDashboardTabButton(
                        label: 'Online',
                        selected:
                            _mobilePuzzleSource == _MobilePuzzleSource.online,
                        onTap: () => setState(
                          () =>
                              _mobilePuzzleSource = _MobilePuzzleSource.online,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_mobilePuzzleSource == _MobilePuzzleSource.personal)
                  puzzleFocusSnapshot.when(
                    data: (snapshot) {
                      if (snapshot == null) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Puzzle odagi',
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              weeklyPlan.valueOrNull?.headline ??
                                  'Haftalik plan olustukca puzzle ve drill odaklari burada yuzeye cikar.',
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _MobileActionPill(
                              label: 'Analizden puzzle uret',
                              icon: Icons.auto_graph_rounded,
                              filled: true,
                              onTap: () => setState(
                                () =>
                                    _mobileSection = _MobileShellSection.batch,
                              ),
                            ),
                          ],
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              _ShellStatusChip(
                                  label: 'Kaynak', value: 'Kisisel'),
                              _ShellStatusChip(
                                label: 'Adet',
                                value: '${snapshot.items.length}',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Kisisel puzzle odagi',
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            snapshot.headline,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _MobileInsightCard(
                            title: 'Kaynak durumu',
                            tone: scheme.secondary,
                            body:
                                'Kisisel puzzle odagi son analizlerden uretilir. Drill satiri dogrudan tekrar planina baglanir.',
                          ),
                          if (snapshot.items.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 12),
                            _MobileInsightCard(
                              title:
                                  '${snapshot.items.first.title} • ${snapshot.items.first.sampleMove}',
                              body: snapshot.items.first.drill,
                            ),
                          ],
                        ],
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (error, _) => Text(
                      error.toString(),
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
                if (_mobilePuzzleSource == _MobilePuzzleSource.gm)
                  gmPuzzleWorkspaceSnapshot.when(
                    data: (snapshot) {
                      if (snapshot == null || snapshot.exercises.isEmpty) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const _MobileInsightCard(
                              title: 'GM puzzle havuzu',
                              body:
                                  'GM puzzle havuzu su an doldurulamadi. Agi kontrol edip tekrar deneyin.',
                            ),
                            const SizedBox(height: 10),
                            _MobileActionPill(
                              label: 'Tekrar dene',
                              icon: Icons.refresh_rounded,
                              onTap: () => ref.invalidate(
                                gmPuzzleWorkspaceSnapshotProvider,
                              ),
                            ),
                          ],
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              _ShellStatusChip(label: 'Kaynak', value: 'GM'),
                              _ShellStatusChip(
                                label: 'Adet',
                                value: '${snapshot.exercises.length}',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            snapshot.headline,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _MobileInsightCard(
                            title: 'GM kaynak akisi',
                            tone: scheme.tertiary,
                            body:
                                'Lichess GM havuzundan toplanan konumlar burada puzzle tekrarina doner.',
                          ),
                          const SizedBox(height: 12),
                          _MobileInsightCard(
                            title:
                                '${snapshot.exercises.first.title} • ${snapshot.exercises.first.expectedMove}',
                            body: snapshot.exercises.first.prompt,
                          ),
                        ],
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (error, _) => Text(
                      error.toString(),
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
                if (_mobilePuzzleSource == _MobilePuzzleSource.online)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: const <Widget>[
                          _ShellStatusChip(label: 'Kaynak', value: 'Online'),
                          _ShellStatusChip(label: 'Tur', value: 'Lichess'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _MobileInsightCard(
                        title: 'Online puzzle akisi',
                        tone: scheme.primary,
                        body:
                            'Lichess temalariyla canli puzzle cozebilir, yanlis hamlede yerel motor onerisi gorebilirsiniz.',
                      ),
                      const SizedBox(height: 8),
                      _MobileInsightCard(
                        title: 'Kullanim',
                        tone: scheme.primary,
                        body:
                            'Seansi actiktan sonra Online sekmesinde tema grubunu secip yeni puzzle cekebilirsiniz.',
                      ),
                    ],
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _MobileActionPill(
                      label: 'Seansi ac',
                      icon: Icons.extension_rounded,
                      filled: true,
                      onTap: () async {
                        final initialSource = switch (_mobilePuzzleSource) {
                          _MobilePuzzleSource.personal =>
                            MobilePuzzleSourceTab.personal,
                          _MobilePuzzleSource.gm => MobilePuzzleSourceTab.gm,
                          _MobilePuzzleSource.online =>
                            MobilePuzzleSourceTab.online,
                        };
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                MobilePuzzlePage(initialSource: initialSource),
                          ),
                        );
                      },
                    ),
                    _MobileActionPill(
                      label: 'Antrenor',
                      icon: Icons.forum_outlined,
                      onTap: () => setState(
                        () => _mobileSection = _MobileShellSection.coach,
                      ),
                    ),
                    _MobileActionPill(
                      label: 'Oyunlar',
                      icon: Icons.menu_book_rounded,
                      onTap: () => setState(
                        () => _mobileSection = _MobileShellSection.games,
                      ),
                    ),
                    _MobileActionPill(
                      label: 'Kaynak oyun',
                      icon: Icons.open_in_new_rounded,
                      onTap: () async {
                        if (analysisState.game != null) {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const MobileAnalysisPage(),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ];
      case _MobileShellSection.settings:
        return <Widget>[
          _MobilePanelCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Profil ve sistem',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _ShellStatusChip(
                      label: 'Motor',
                      value: isEngineReady ? 'Hazir' : 'Eksik',
                    ),
                    _ShellStatusChip(
                      label: 'Profil',
                      value: ref.watch(authProvider).valueOrNull?.displayName ??
                          'Bilinmiyor',
                    ),
                    _ShellStatusChip(
                      label: 'Saglayici',
                      value:
                          ref.watch(authProvider).valueOrNull?.authProvider ??
                              '-',
                    ),
                    _ShellStatusChip(
                      label: 'Puzzle puani',
                      value:
                          '${ref.watch(authProvider).valueOrNull?.puzzleScore ?? 1200}',
                    ),
                    if (trainingDataIndexSnapshot.valueOrNull != null)
                      _ShellStatusChip(
                        label: 'Dosya',
                        value:
                            '${trainingDataIndexSnapshot.valueOrNull!.totalFiles}',
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                _MobileInsightCard(
                  title: 'Hesap',
                  body: [
                    ref.watch(authProvider).valueOrNull?.displayName ??
                        'Bilinmiyor',
                    'Kullanici adi: ${ref.watch(authProvider).valueOrNull?.username ?? '-'}',
                    ref.watch(authProvider).valueOrNull?.googleEmail ??
                        ref.watch(authProvider).valueOrNull?.email ??
                        'E-posta yok',
                    'Giris yontemi: ${ref.watch(authProvider).valueOrNull?.isGoogleProfile == true ? 'Google' : 'Yerel'}',
                    'Puzzle puani: ${ref.watch(authProvider).valueOrNull?.puzzleScore ?? 1200}',
                    'Uygulama sifresi: ${ref.watch(authProvider).valueOrNull?.hasPassword == true ? 'Ayarlanmis' : 'Henuz yok'}',
                  ].join('\n'),
                ),
                const SizedBox(height: 12),
                _MobileInsightCard(
                  title: 'Durum',
                  body: profileCoachSnapshot.valueOrNull?.headline ??
                      'Profil ozetleri geldikce bu alanda oyuncu kalibi ve tekrar eden temalar gorunecek.',
                ),
                const SizedBox(height: 12),
                _MobileInsightCard(
                  title: 'Gorunum ve senkron',
                  body: [
                    'Tema: ${themeMode == fluent.ThemeMode.dark ? 'Koyu' : 'Acik'}',
                    if (syncState.savedEndpoint case final endpoint?)
                      'Kayitli adres: $endpoint'
                    else
                      'Kayitli adres: -',
                    'Son esitleme: ${syncState.lastSyncAt == null ? '-' : _formatTimestamp(syncState.lastSyncAt!).replaceAll(' • ', ' ')}',
                    'Host: ${syncState.hostStatus.running ? 'Calisiyor' : 'Bekliyor'}',
                  ].join('\n'),
                ),
                const SizedBox(height: 12),
                _MobileInsightCard(
                  title: 'Motor secimi',
                  body: isEngineReady
                      ? (isMobilePlatform
                          ? (EngineFactory.useEmbeddedMobileEngine
                              ? 'Mobilde yerlesik Stockfish motoru aktif. Analiz, batch ve puzzle ekranlari ayni motor omurgasini kullanir.'
                              : 'Mobilde ozel motor secildi.\nYol: ${EngineFactory.mobileCustomEnginePath ?? '-'}')
                          : 'Motor hazir. Bulunan yol: ${stockfishLocation.resolvedPath ?? '-'}')
                      : 'Motor hazir degil. Masaustu build icin Stockfish konumu kontrol edilmeli.',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _MobileActionPill(
                      label: 'Profili duzenle',
                      icon: Icons.person_outline_rounded,
                      onTap: () async {
                        await _showProfileEditDialog(context);
                      },
                    ),
                    _MobileActionPill(
                      label: 'Motor testi',
                      icon: Icons.memory_rounded,
                      onTap: () async =>
                          _runMobileMotorTest(context, controller()),
                    ),
                    _MobileActionPill(
                      label: 'Ana sayfa',
                      icon: Icons.home_rounded,
                      onTap: () => setState(
                        () => _mobileSection = _MobileShellSection.desk,
                      ),
                    ),
                    _MobileActionPill(
                      label: 'Senkron',
                      icon: Icons.sync_rounded,
                      onTap: () async {
                        await _syncNowAndFocusLocalGames();
                      },
                    ),
                    _MobileActionPill(
                      label: 'Motor sec',
                      icon: Icons.memory_rounded,
                      onTap: () async {
                        await _showEngineSelectionDialog(context);
                      },
                    ),
                    _MobileActionPill(
                      label: 'Cloud token',
                      icon: Icons.key_rounded,
                      onTap: () async {
                        await _showCloudEvalTokenDialog(context);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Gorunum',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<fluent.ThemeMode>(
                  segments: const <ButtonSegment<fluent.ThemeMode>>[
                    ButtonSegment<fluent.ThemeMode>(
                      value: fluent.ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_rounded),
                      label: Text('Koyu'),
                    ),
                    ButtonSegment<fluent.ThemeMode>(
                      value: fluent.ThemeMode.light,
                      icon: Icon(Icons.light_mode_rounded),
                      label: Text('Acik'),
                    ),
                  ],
                  selected: <fluent.ThemeMode>{themeMode},
                  onSelectionChanged: (selection) {
                    if (selection.isEmpty) {
                      return;
                    }
                    _applyThemeMode(selection.first);
                  },
                ),
                const SizedBox(height: 12),
                _MobileInsightCard(
                  title: 'Puzzle sistemi',
                  body:
                      'Kisisel puzzle akisi analizlerden, GM puzzle akisi ust oyuncu havuzundan, Online akis ise Lichess tema bulmacalarindan beslenir.',
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Text(
                      'Training data',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _isRefreshingTrainingData
                          ? null
                          : _refreshTrainingDataIndex,
                      icon: _isRefreshingTrainingData
                          ? SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: scheme.primary,
                              ),
                            )
                          : const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Egitim verisini yenile'),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(
                        () => _showTrainingDataDetails =
                            !_showTrainingDataDetails,
                      ),
                      icon: Icon(
                        _showTrainingDataDetails
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 16,
                      ),
                      label: Text(
                        _showTrainingDataDetails ? 'Gizle' : 'Goster',
                      ),
                    ),
                  ],
                ),
                if (_showTrainingDataDetails) ...<Widget>[
                  trainingDataIndexSnapshot.when(
                    data: (snapshot) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            _ShellStatusChip(
                              label: 'Ortak',
                              value: '${snapshot.sharedFiles}',
                            ),
                            _ShellStatusChip(
                              label: 'Kisisel',
                              value: '${snapshot.profileFiles}',
                            ),
                            _ShellStatusChip(
                              label: 'Tema',
                              value: snapshot.topTags.isEmpty
                                  ? '-'
                                  : snapshot.topTags.first.tag,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _MobileInsightCard(
                          title: 'Ortak antrenor bilgisi',
                          body: snapshot.sharedBuckets.isEmpty
                              ? 'Kok yol: ${snapshot.rootPath}\nOrtak bucket henuz yok.'
                              : snapshot.sharedBuckets
                                  .take(4)
                                  .map(
                                    (bucket) =>
                                        '${bucket.label}: ${bucket.fileCount} dosya • ${bucket.formats.isEmpty ? 'bos' : bucket.formats.join(' ')}',
                                  )
                                  .join('\n')
                                  .replaceFirst(
                                    '',
                                    'Kok yol: ${snapshot.rootPath}\n',
                                  ),
                        ),
                        const SizedBox(height: 12),
                        _MobileInsightCard(
                          title: 'Kisisel oyuncu verisi',
                          body: snapshot.profileBuckets.isEmpty
                              ? 'Kok yol: ${snapshot.rootPath}\nKisisel bucket henuz yok.'
                              : snapshot.profileBuckets
                                  .take(4)
                                  .map(
                                    (bucket) =>
                                        '${bucket.label}: ${bucket.fileCount} dosya • ${bucket.formats.isEmpty ? 'bos' : bucket.formats.join(' ')}',
                                  )
                                  .join('\n')
                                  .replaceFirst(
                                    '',
                                    'Kok yol: ${snapshot.rootPath}\n',
                                  ),
                        ),
                      ],
                    ),
                    loading: () => const LinearProgressIndicator(),
                    error: (error, _) => Text(
                      error.toString(),
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
                  const SizedBox(height: 12),
                  trainingDataIndexSnapshot.when(
                    data: (snapshot) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _MobileInsightCard(
                          title: 'Training data',
                          body:
                              'Kok yol: ${snapshot.rootPath}\n${snapshot.totalFiles} dosya • ortak ${snapshot.sharedFiles} • kisisel ${snapshot.profileFiles}\nEn aktif etiket: ${snapshot.topTags.isEmpty ? '-' : snapshot.topTags.first.tag}\nTema: ${snapshot.topTags.take(3).map((tag) => '${tag.tag} (${tag.hits})').join(' • ')}',
                        ),
                        if (snapshot.documents.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 12),
                          _MobileInsightCard(
                            title: 'Son guncellenen kaynaklar',
                            body: snapshot.documents
                                .take(3)
                                .map(
                                  (document) =>
                                      '${document.title}\n${document.scope == 'shared' ? 'Ortak' : 'Kisisel'} • ${document.bucketLabel} • ${document.extension}',
                                )
                                .join('\n\n'),
                          ),
                        ],
                      ],
                    ),
                    loading: () => const LinearProgressIndicator(),
                    error: (error, _) => Text(
                      error.toString(),
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: <Widget>[
                    Text(
                      'Senkron ayrintisi',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () =>
                          setState(() => _showSyncDetails = !_showSyncDetails),
                      icon: Icon(
                        _showSyncDetails
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 16,
                      ),
                      label: Text(_showSyncDetails ? 'Gizle' : 'Goster'),
                    ),
                  ],
                ),
                if (_showSyncDetails) ...<Widget>[
                  _MobileInsightCard(
                    title: 'Cihaz senkronu',
                    body: [
                      syncState.hostStatus.running
                          ? 'Masaustu host hazir: ${syncState.hostStatus.localUrl}'
                          : 'Mobil cihaz icin masaustunde sync host arka planda acilir.',
                      'Kayitli adres: ${syncState.savedEndpoint ?? 'http://10.0.2.2:8787/profile-sync'}',
                      'Son esitleme: ${syncState.lastSyncAt == null ? '-' : _formatTimestamp(syncState.lastSyncAt!)}',
                      if ((syncState.message ?? '').trim().isNotEmpty)
                        'Durum: ${syncState.message}',
                      'Bulut yedegi: ${cloudBackupState.lastSyncedAt == null ? '-' : _formatTimestamp(cloudBackupState.lastSyncedAt!)}',
                      if ((cloudBackupState.lastMessage ?? '').trim().isNotEmpty)
                        'Bulut notu: ${cloudBackupState.lastMessage}',
                    ].join('\n'),
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.onSurface,
                        backgroundColor: scheme.surfaceContainerHighest,
                        side: BorderSide(color: scheme.outlineVariant),
                        minimumSize: const Size(1, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () async {
                        final controller = TextEditingController(
                            text: syncState.savedEndpoint);
                        final saved = await showDialog<String>(
                          context: context,
                          builder: (dialogContext) {
                            return AlertDialog(
                              backgroundColor: scheme.surface,
                              title: Text(
                                'Senkron adresi',
                                style: TextStyle(color: scheme.onSurface),
                              ),
                              content: TextField(
                                controller: controller,
                                autofocus: true,
                                style: TextStyle(
                                  color: scheme.onSurface,
                                ),
                                decoration: const InputDecoration(
                                  hintText:
                                      'Ornek: http://192.168.1.50:8787/profile-sync',
                                ),
                              ),
                              actions: <Widget>[
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(),
                                  child: const Text('Iptal'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.of(dialogContext)
                                      .pop(controller.text),
                                  child: const Text('Kaydet'),
                                ),
                              ],
                            );
                          },
                        );
                        if (!context.mounted || saved == null) {
                          return;
                        }
                        await ref
                            .read(deviceSyncControllerProvider.notifier)
                            .saveEndpoint(saved);
                      },
                      icon: const Icon(Icons.link_rounded, size: 16),
                      label: const Text(
                        'Adres',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(1, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: syncState.isSyncing
                          ? null
                          : () async {
                              try {
                                await _syncNowAndFocusLocalGames();
                              } catch (error) {
                                if (!context.mounted) {
                                  return;
                                }
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(error.toString())),
                                );
                              }
                            },
                      icon: syncState.isSyncing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync_rounded, size: 16),
                      label: Text(
                        syncState.isSyncing ? 'Esitleniyor' : 'Simdi esitle',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.onSurface,
                        backgroundColor: scheme.surfaceContainerHighest,
                        side: BorderSide(color: scheme.outlineVariant),
                        minimumSize: const Size(1, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: cloudBackupState.isWorking
                          ? null
                          : () async {
                              final message = await ref
                                  .read(cloudBackupControllerProvider.notifier)
                                  .backupNow();
                              if (!context.mounted) {
                                return;
                              }
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(message)),
                              );
                            },
                      icon: cloudBackupState.isWorking
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cloud_upload_rounded, size: 16),
                      label: Text(
                        cloudBackupState.isWorking
                            ? 'Yedekleniyor'
                            : 'Buluta yedekle',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.onSurface,
                      backgroundColor: scheme.surfaceContainerHighest,
                      side: BorderSide(color: scheme.outlineVariant),
                      minimumSize: const Size(1, 38),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () async {
                      await ref.read(authProvider.notifier).logout();
                    },
                    child: const Text(
                      'Cikis yap',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ];
    }
  }

  Widget _buildMobileOverviewCard(
    BuildContext context, {
    required AnalysisState analysisState,
    required AsyncValue<ProgressSnapshot?> progressSnapshot,
    required AsyncValue<OpeningProfileSnapshot?> openingSnapshot,
    required bool isEngineReady,
    required String headerTitle,
    required Color accent,
    required _AnalysisControllerReader controller,
    required StoredGame? activeGame,
  }) {
    final progress = progressSnapshot.valueOrNull;
    final opening = openingSnapshot.valueOrNull;
    final activeGameMeta = <Widget>[
      if (activeGame?.opening?.eco case final eco?)
        _ShellStatusChip(label: 'ECO', value: eco),
      if (activeGame?.result case final result?)
        _ShellStatusChip(label: 'Sonuc', value: result),
      if (activeGame?.createdAt case final createdAt?)
        _ShellStatusChip(
          label: 'Tarih',
          value: _formatTimestamp(createdAt).split(' • ').first,
        ),
    ];
    return _MobilePanelCard(
      tone: Theme.of(context).colorScheme.secondary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              _ShellStatusChip(
                label: 'Motor',
                value: isEngineReady ? 'Hazir' : 'Eksik',
              ),
              _ShellStatusChip(
                label: 'Analiz',
                value: analysisState.isAnalyzing ? 'Suruyor' : 'Beklemede',
              ),
              _ShellStatusChip(
                label: 'Hamle',
                value: analysisState.currentPly <= 0
                    ? '-'
                    : _formatHamleValue(analysisState.currentPly),
              ),
            ],
          ),
          if (activeGameMeta.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: activeGameMeta,
            ),
          ],
          const SizedBox(height: 12),
          Text(
            headerTitle,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            progressSnapshot.valueOrNull?.headline ??
                'Tum zamanlar icinde oyun kalitesi toparlaniyor.',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              height: 1.35,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          _MobileInsightCard(
            title: 'Bugunluk odak',
            tone: scheme.secondary,
            body: [
              'Pencere: ${progress?.periodLabel ?? 'Tum zamanlar'}',
              'Acilis: ${opening?.weakestOpening?.eco ?? '-'}',
              progress?.recommendations.firstOrNull ??
                  opening?.recommendations.firstOrNull ??
                  'Bir model oyunu analiz et.',
            ].join('\n'),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: scheme.onPrimary,
                    minimumSize: const Size(1, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () async {
                    if (activeGame == null) {
                      await controller().loadDemoGame();
                    }
                    if (context.mounted &&
                        ref.read(analysisProvider).game != null) {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const MobileAnalysisPage(),
                        ),
                      );
                    }
                  },
                  child: Text(
                    activeGame == null
                        ? 'Ornek oyunla basla'
                        : 'Detayli analize devam et',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMobileBatchWorkspace(
    BuildContext context, {
    required _AnalysisControllerReader controller,
    required AnalysisState analysisState,
    required AsyncValue<List<StoredGame>> recentGames,
    required bool isEngineReady,
    required StoredGame? activeGame,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final selectedBatchGame = analysisState.selectedBatchGame;
    final queueScopeLabel =
        _mobileOnlyUnanalyzed ? 'Analizsizler' : 'Tum oyunlar';
    return _MobilePanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Coklu analiz',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            analysisState.isBatchAnalyzing
                ? (analysisState.analysisStepLabel ?? 'Toplu analiz suruyor')
                : 'Son oyunlar uzerinden hizli bir kuyruk olusturup tek seferde analiz baslatin.',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _ShellStatusChip(
                label: 'Motor',
                value: isEngineReady ? 'Hazir' : 'Eksik',
              ),
              _ShellStatusChip(
                label: 'Kuyruk',
                value: '${analysisState.batchGames.length}',
              ),
              _ShellStatusChip(
                label: 'Hazir',
                value: '${analysisState.completedBatchGamesCount}',
              ),
              _ShellStatusChip(
                label: 'Hata',
                value: '${analysisState.failedBatchGamesCount}',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _ShellStatusChip(
                label: 'Preset',
                value: _mobileBatchPreset.label,
              ),
              _ShellStatusChip(
                label: 'Derinlik',
                value: '${_mobileBatchPreset.depth}',
              ),
              _ShellStatusChip(
                label: 'MultiPV',
                value: '${_mobileBatchPreset.multiPv}',
              ),
              _ShellStatusChip(
                label: 'Kapsam',
                value: queueScopeLabel,
              ),
            ],
          ),
          if (analysisState.isBatchAnalyzing) ...<Widget>[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: analysisState.overallAnalysisProgress,
                minHeight: 8,
                backgroundColor: scheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _MobileBatchPreset.values.map((preset) {
              final selected = _mobileBatchPreset == preset;
              return _MobileDashboardTabButton(
                label: preset.label,
                selected: selected,
                onTap: () => setState(() => _mobileBatchPreset = preset),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          SwitchListTile.adaptive(
            value: _mobileOnlyUnanalyzed,
            contentPadding: EdgeInsets.zero,
            activeThumbColor: scheme.primary,
            title: Text(
              'Sadece analizsiz oyunlar',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            onChanged: (value) => setState(() => _mobileOnlyUnanalyzed = value),
          ),
          SwitchListTile.adaptive(
            value: _mobileProtectSystem,
            contentPadding: EdgeInsets.zero,
            activeThumbColor: scheme.primary,
            title: Text(
              'Sistemi koru',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            onChanged: (value) => setState(() => _mobileProtectSystem = value),
          ),
          const SizedBox(height: 12),
          _MobileMetricCard(
            title: 'Batch oturumu',
            rows: <MapEntry<String, String>>[
              MapEntry(
                'Secili oyun',
                selectedBatchGame?.localizedTitle ??
                    activeGame?.localizedTitle ??
                    '-',
              ),
              MapEntry(
                'Durum',
                analysisState.analysisStepLabel ??
                    (analysisState.isBatchAnalyzing ? 'Suruyor' : 'Hazir'),
              ),
              MapEntry(
                'Koruma',
                _mobileProtectSystem ? 'Oncelikli' : 'Kapali',
              ),
              MapEntry(
                'Kuyruk modu',
                queueScopeLabel,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _MobileInsightCard(
            title: 'Kuyruk notu',
            body: selectedBatchGame == null
                ? 'Hazirlanan kuyruktan bir oyunu secip once onu acabilir, sonra tum oturumu calistirabilirsiniz.'
                : '${selectedBatchGame.localizedTitle} secili. ${selectedBatchGame.summary != null ? 'Bu oyun icin analiz ozeti zaten var; yeniden hesaplama sadece karsilastirma icin anlamli.' : 'Bu oyun henuz temiz bir analiz ozetine sahip degil.'}',
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Text(
                'Kuyruk detaylari',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => setState(
                  () => _showBatchQueueDetails = !_showBatchQueueDetails,
                ),
                icon: Icon(
                  _showBatchQueueDetails
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 16,
                ),
                label: Text(_showBatchQueueDetails ? 'Gizle' : 'Goster'),
              ),
            ],
          ),
          if (_showBatchQueueDetails) const SizedBox(height: 6),
          if (_showBatchQueueDetails)
            recentGames.when(
              data: (games) {
                final queue = games.take(6).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: <Widget>[
                        SizedBox(
                          width: 180,
                          child: _MobileActionPill(
                            label: analysisState.isBatchAnalyzing
                                ? 'Analizi durdur'
                                : 'Son 6 oyunu analiz et',
                            icon: Icons.play_circle_outline_rounded,
                            filled: true,
                            onTap: analysisState.isBatchAnalyzing
                                ? () async => controller().stopActiveAnalysis()
                                : queue.isEmpty
                                    ? () {}
                                    : () async {
                                        await controller().analyzeGames(
                                          queue,
                                          depth: _mobileBatchPreset.depth,
                                          multiPv: _mobileBatchPreset.multiPv,
                                          onlyUnanalyzed: _mobileOnlyUnanalyzed,
                                          protectSystem: _mobileProtectSystem,
                                        );
                                      },
                          ),
                        ),
                        SizedBox(
                          width: 160,
                          child: _MobileActionPill(
                            label: 'Ac',
                            icon: Icons.open_in_new_rounded,
                            onTap: () async {
                              if (activeGame == null) {
                                await controller().loadDemoGame();
                              }
                              if (context.mounted &&
                                  ref.read(analysisProvider).game != null) {
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const MobileAnalysisPage(),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _ShellStatusChip(
                          label: 'Preset',
                          value: _mobileBatchPreset.label,
                        ),
                        _ShellStatusChip(
                          label: 'Derinlik',
                          value: '${_mobileBatchPreset.depth}',
                        ),
                        _ShellStatusChip(
                          label: 'MultiPV',
                          value: '${_mobileBatchPreset.multiPv}',
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (queue.isEmpty)
                      Text(
                        'Toplu analiz icin oyun bulunamadi.',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      )
                    else
                      ...queue.take(4).toList().asMap().entries.map(
                            (entry) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: GestureDetector(
                                onTap: () async {
                                  await controller().selectBatchGame(entry.key);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(
                                      color: analysisState.batchSelectedIndex ==
                                              entry.key
                                          ? scheme.primary
                                          : scheme.outlineVariant,
                                    ),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Text(
                                        '${entry.key + 1}.',
                                        style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              entry.value.localizedTitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: scheme.onSurface,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              [
                                                if (entry.value.opening?.eco
                                                    case final eco?)
                                                  eco,
                                                if (entry.value.createdAt
                                                    case final createdAt?)
                                                  _formatTimestamp(createdAt)
                                                      .split(' • ')
                                                      .first,
                                                entry.value.summary != null
                                                    ? 'Analiz hazir'
                                                    : 'Sirada',
                                              ].join(' • '),
                                              style: TextStyle(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Icon(
                                        analysisState.batchSelectedIndex ==
                                                entry.key
                                            ? Icons.radio_button_checked_rounded
                                            : Icons.radio_button_off_rounded,
                                        color:
                                            analysisState.batchSelectedIndex ==
                                                    entry.key
                                                ? scheme.primary
                                                : scheme.onSurfaceVariant,
                                        size: 18,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ],
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => Text(
                error.toString(),
                style: TextStyle(color: scheme.error),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openLiveEventCard(
    BuildContext context,
    _LiveEventCardItem event,
  ) async {
    if (event.openInAppBroadcastViewer) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const MobileBroadcastPage(),
        ),
      );
      return;
    }
    final uri = Uri.parse(event.url);
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.inAppBrowserView,
    );
    if (opened || !context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Baglanti acilamadi: ${event.url}')),
    );
  }

  Widget _buildMobileLiveEventsCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return _MobilePanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Canli etkinlikler',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Kartlardan birine dokunarak etkinligin canli tahtalarina gecis yapabilirsiniz.',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 11,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            itemCount: _liveEventCards.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 1,
              mainAxisExtent: 106,
              mainAxisSpacing: 8,
            ),
            itemBuilder: (context, index) {
              final item = _liveEventCards[index];
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _openLiveEventCard(context, item),
                child: Ink(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(
                      item.brandBgColor.withValues(alpha: isDark ? 0.16 : 0.08),
                      scheme.surfaceContainerHigh,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Color.alphaBlend(
                        item.brandBgColor
                            .withValues(alpha: isDark ? 0.22 : 0.14),
                        scheme.outlineVariant,
                      ),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: item.brandBgColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          item.icon,
                          color: item.brandFgColor,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Color.alphaBlend(
                                item.brandBgColor.withValues(
                                  alpha: isDark ? 0.34 : 0.22,
                                ),
                                scheme.surfaceContainerHighest,
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              item.tag,
                              style: TextStyle(
                                color: isDark
                                    ? item.brandFgColor
                                    : item.brandBgColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Icon(
                            Icons.open_in_new_rounded,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMobileRecentGamesCard(
    BuildContext context, {
    required AsyncValue<List<StoredGame>> recentGames,
    required _AnalysisControllerReader controller,
    required Color accent,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return _MobilePanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Son oyunlar',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _ShellFilterChip(
                label: 'Tumu',
                selected: _recentFilter == _RecentFilter.all,
                onTap: () => setState(() => _recentFilter = _RecentFilter.all),
              ),
              _ShellFilterChip(
                label: 'Analizli',
                selected: _recentFilter == _RecentFilter.analyzed,
                onTap: () =>
                    setState(() => _recentFilter = _RecentFilter.analyzed),
              ),
              _ShellFilterChip(
                label: 'Bekleyen',
                selected: _recentFilter == _RecentFilter.pending,
                onTap: () =>
                    setState(() => _recentFilter = _RecentFilter.pending),
              ),
            ],
          ),
          const SizedBox(height: 12),
          recentGames.when(
            data: (games) {
              final visibleGames = games.where((game) {
                return switch (_recentFilter) {
                  _RecentFilter.all => true,
                  _RecentFilter.analyzed => game.summary != null,
                  _RecentFilter.pending => game.summary == null,
                };
              }).toList();

              if (visibleGames.isEmpty) {
                return Text(
                  'Bu filtre icin gosterilecek oyun yok.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                );
              }

              return Column(
                children: visibleGames.take(4).map((game) {
                  final analyzed = game.summary != null;
                  return Padding(
                    key: ValueKey<String>(
                      'recent-${game.id ?? game.pgn.hashCode}',
                    ),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            analyzed
                                ? Icons.check_rounded
                                : Icons.schedule_rounded,
                            color: accent,
                            size: 18,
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
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  game.opening?.localizedDisplayName ??
                                      'Acilis tespit edilmedi',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: scheme.onSurface,
                              side: BorderSide(
                                color: scheme.outlineVariant,
                              ),
                              minimumSize: const Size(58, 40),
                              backgroundColor: scheme.surfaceContainerHigh,
                            ),
                            onPressed: () async {
                              await controller().loadGame(game);
                              if (context.mounted) {
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const MobileAnalysisPage(),
                                  ),
                                );
                              }
                            },
                            child: const Text('Ac'),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => Text(
              error.toString(),
              style: TextStyle(color: scheme.error),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileSourceGamesCard(
    BuildContext context, {
    required _AnalysisControllerReader controller,
    required Color accent,
    required AsyncValue<List<StoredGame>> localGames,
    required AsyncValue<List<StoredGame>> lichessGames,
    required AsyncValue<List<StoredGame>> chessComGames,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final sourceTone = switch (_mobileGamesSource) {
      _MobileGamesSource.local => scheme.secondary,
      _MobileGamesSource.lichess => scheme.tertiary,
      _MobileGamesSource.chessCom => scheme.primary,
    };
    final selectedGamesValue = switch (_mobileGamesSource) {
      _MobileGamesSource.local => localGames,
      _MobileGamesSource.lichess => lichessGames,
      _MobileGamesSource.chessCom => chessComGames,
    };
    final title = switch (_mobileGamesSource) {
      _MobileGamesSource.local => 'Yerel oyunlar',
      _MobileGamesSource.lichess => 'Lichess oyunlari',
      _MobileGamesSource.chessCom => 'Chess.com oyunlari',
    };

    return _MobilePanelCard(
      tone: sourceTone,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          _buildMobileGamesList(
            context,
            gamesValue: selectedGamesValue,
            controller: controller,
            accent: accent,
            sourceTone: sourceTone,
            emptyLabel: switch (_mobileGamesSource) {
              _MobileGamesSource.local =>
                'Bu filtre icin yerel oyun bulunmadi.',
              _MobileGamesSource.lichess =>
                'Henuz Lichess oyunu yok. Ustteki kutudan ice aktarabilirsiniz.',
              _MobileGamesSource.chessCom =>
                'Henuz Chess.com oyunu yok. Ustteki kutudan ice aktarabilirsiniz.',
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMobileGamesList(
    BuildContext context, {
    required AsyncValue<List<StoredGame>> gamesValue,
    required _AnalysisControllerReader controller,
    required Color accent,
    required Color sourceTone,
    required String emptyLabel,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return gamesValue.when(
      data: (games) {
        final searchQuery =
            _mobileGamesSearchController.text.trim().toLowerCase();
        final fromDate =
            _parseGameFilterDate(_mobileGamesFromDateController.text);
        final toDate = _parseGameFilterDate(_mobileGamesToDateController.text);
        final sourceFilteredGames =
            _mobileGamesSource == _MobileGamesSource.local
            ? games.where((game) {
                return switch (_recentFilter) {
                  _RecentFilter.all => true,
                  _RecentFilter.analyzed => game.summary != null,
                  _RecentFilter.pending => game.summary == null,
                };
              }).toList()
            : games;
        final filteredGames = sourceFilteredGames
            .where(
              (game) => _matchesGameSearch(
                game,
                query: searchQuery,
                field: _mobileGameSearchField,
                fromDate: fromDate,
                toDate: toDate,
              ),
            )
            .toList();

        Widget buildSearchControls() {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _mobileGamesSearchController,
                onChanged: (_) => setState(() {
                  _setPageIndexForMobileSource(_mobileGamesSource, 0);
                }),
                decoration: InputDecoration(
                  hintText:
                      'Oyuncu, acilis, ECO, sonuc veya turnuvaya gore ara',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Temizle',
                          onPressed: () => setState(() {
                            _mobileGamesSearchController.clear();
                            _setPageIndexForMobileSource(
                              _mobileGamesSource,
                              0,
                            );
                          }),
                          icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _MobileDashboardTabButton(
                    label: _showMobileGameFilters
                        ? 'Filtreleri gizle'
                        : 'Filtreleri goster',
                    selected: _showMobileGameFilters,
                    onTap: () => setState(
                      () => _showMobileGameFilters = !_showMobileGameFilters,
                    ),
                  ),
                  _MobileDashboardTabButton(
                    label: _showMobileGameBatchTools
                        ? 'Toplu islemleri gizle'
                        : 'Toplu islemleri goster',
                    selected: _showMobileGameBatchTools,
                    onTap: () => setState(
                      () => _showMobileGameBatchTools =
                          !_showMobileGameBatchTools,
                    ),
                  ),
                ],
              ),
              if (_showMobileGameFilters) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _MobileGameSearchField.values
                      .map(
                        (field) => _MobileDashboardTabButton(
                          label: switch (field) {
                            _MobileGameSearchField.all => 'Tum alanlar',
                            _MobileGameSearchField.white => 'Beyaz',
                            _MobileGameSearchField.black => 'Siyah',
                            _MobileGameSearchField.opening => 'Acilis',
                            _MobileGameSearchField.eco => 'ECO',
                            _MobileGameSearchField.tournament => 'Turnuva',
                          },
                          selected: _mobileGameSearchField == field,
                          onTap: () => setState(() {
                            _mobileGameSearchField = field;
                            _setPageIndexForMobileSource(
                              _mobileGamesSource,
                              0,
                            );
                          }),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _mobileGamesFromDateController,
                        onChanged: (_) => setState(() {
                          _setPageIndexForMobileSource(_mobileGamesSource, 0);
                        }),
                        decoration: const InputDecoration(
                          labelText: 'Tarih baslangic',
                          hintText: 'GG.AA.YYYY',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _mobileGamesToDateController,
                        onChanged: (_) => setState(() {
                          _setPageIndexForMobileSource(_mobileGamesSource, 0);
                        }),
                        decoration: const InputDecoration(
                          labelText: 'Tarih bitis',
                          hintText: 'GG.AA.YYYY',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _MobileDashboardTabButton(
                      label: 'Son 7 gun',
                      selected: false,
                      onTap: () => setState(
                        () => _applyQuickDateFilter(_QuickDateFilter.last7Days),
                      ),
                    ),
                    _MobileDashboardTabButton(
                      label: 'Son 30 gun',
                      selected: false,
                      onTap: () => setState(
                        () =>
                            _applyQuickDateFilter(_QuickDateFilter.last30Days),
                      ),
                    ),
                    _MobileDashboardTabButton(
                      label: 'Bu ay',
                      selected: false,
                      onTap: () => setState(
                        () => _applyQuickDateFilter(_QuickDateFilter.thisMonth),
                      ),
                    ),
                    _MobileDashboardTabButton(
                      label: 'Temizle',
                      selected: false,
                      onTap: () => setState(
                        () => _applyQuickDateFilter(_QuickDateFilter.clear),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );
        }

        if (filteredGames.isEmpty) {
          final ctaLabel = switch (_mobileGamesSource) {
            _MobileGamesSource.local => 'Tahtada oyna',
            _MobileGamesSource.lichess => 'Lichess ice aktar',
            _MobileGamesSource.chessCom => 'Chess.com ice aktar',
          };
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              buildSearchControls(),
              const SizedBox(height: 10),
              _MobileInsightCard(
                title: 'Henuz oyun yok',
                body: (searchQuery.isNotEmpty ||
                        fromDate != null ||
                        toDate != null)
                    ? 'Arama sonucu bulunamadi. Farkli bir oyuncu, acilis veya tarih araligi deneyin.'
                    : emptyLabel,
                tone: sourceTone,
              ),
              const SizedBox(height: 10),
              _MobileActionPill(
                label: ctaLabel,
                icon: _mobileGamesSource == _MobileGamesSource.local
                    ? Icons.edit_note_rounded
                    : Icons.cloud_download_rounded,
                filled: true,
                onTap: () async {
                  if (_mobileGamesSource == _MobileGamesSource.local) {
                    final request = await _showManualGameStartDialog(context);
                    if (request == null) {
                      return;
                    }
                    await controller().startManualGame(
                      whitePlayer: request.whitePlayer,
                      blackPlayer: request.blackPlayer,
                      initialFen: request.initialFen,
                    );
                    if (!context.mounted) {
                      return;
                    }
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const MobileAnalysisPage(),
                      ),
                    );
                    return;
                  }
                  await _showCloudImportDialog(
                    context,
                    title: _mobileGamesSource == _MobileGamesSource.lichess
                        ? 'Lichess ice aktar'
                        : 'Chess.com ice aktar',
                    hintText: _mobileGamesSource == _MobileGamesSource.lichess
                        ? 'Lichess kullanici adi'
                        : 'Chess.com kullanici adi',
                    onImport: (request) =>
                        _mobileGamesSource == _MobileGamesSource.lichess
                            ? controller().importLichessGames(
                                username: request.username,
                                maxGames: request.maxGames,
                                fromDate: request.fromDate,
                                toDate: request.toDate,
                                ratedOnly: request.ratedOnly,
                                timeClasses: request.timeClasses,
                              )
                            : controller().importChessComGames(
                                username: request.username,
                                maxGames: request.maxGames,
                                fromDate: request.fromDate,
                                toDate: request.toDate,
                                ratedOnly: request.ratedOnly,
                                timeClasses: request.timeClasses,
                              ),
                  );
                },
              ),
            ],
          );
        }

        final totalPages = (filteredGames.length / _mobileGamesPageSize).ceil();
        final pageIndex = _pageIndexForMobileSource(_mobileGamesSource)
            .clamp(0, totalPages - 1);
        final start = pageIndex * _mobileGamesPageSize;
        final end =
            (start + _mobileGamesPageSize).clamp(0, filteredGames.length);
        final visibleGames = filteredGames.sublist(start, end);

        final filteredKeys = filteredGames.map(_mobileGameSelectionKey).toSet();
        final visibleKeys = visibleGames.map(_mobileGameSelectionKey).toSet();
        final selectedFilteredCount =
            filteredKeys.where(_mobileSelectedGameKeys.contains).length;
        final selectedVisibleCount =
            visibleKeys.where(_mobileSelectedGameKeys.contains).length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            buildSearchControls(),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _ShellStatusChip(
                  label: 'Toplam',
                  value: '${filteredGames.length}',
                ),
                _ShellStatusChip(
                  label: 'Sayfa',
                  value: '${pageIndex + 1}/$totalPages',
                ),
                if (searchQuery.isNotEmpty || fromDate != null || toDate != null)
                  _ShellStatusChip(
                    label: 'Arama',
                    value: '${filteredGames.length}',
                  ),
                if (selectedFilteredCount > 0)
                  _ShellStatusChip(
                    label: 'Secili',
                    value: '$selectedFilteredCount',
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_showMobileGameBatchTools) ...<Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _MobileBatchPreset.values
                    .map(
                      (preset) => _MobileDashboardTabButton(
                        label: '${preset.label} • d${preset.depth} • pv${preset.multiPv}',
                        selected: _mobileBatchPreset == preset,
                        onTap: () =>
                            setState(() => _mobileBatchPreset = preset),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  FilterChip(
                    label: const Text('Sadece analizsizler'),
                    selected: _mobileOnlyUnanalyzed,
                    onSelected: (value) =>
                        setState(() => _mobileOnlyUnanalyzed = value),
                  ),
                  FilterChip(
                    label: const Text('Sistem korumasi'),
                    selected: _mobileProtectSystem,
                    onSelected: (value) =>
                        setState(() => _mobileProtectSystem = value),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _MobileActionPill(
                    label: selectedFilteredCount == filteredGames.length
                        ? 'Tum secimi kaldir'
                        : 'Tumunu sec',
                    icon: Icons.select_all_rounded,
                    onTap: () => setState(
                      () => _selectAllMobileGames(
                        filteredGames,
                        selectedFilteredCount != filteredGames.length,
                      ),
                    ),
                  ),
                  _MobileActionPill(
                    label: selectedVisibleCount == visibleGames.length
                        ? 'Sayfa secimini kaldir'
                        : 'Sayfadakileri sec',
                    icon: Icons.checklist_rounded,
                    onTap: () => setState(
                      () => _selectVisibleMobileGames(
                        visibleGames,
                        selectedVisibleCount != visibleGames.length,
                      ),
                    ),
                  ),
                  _MobileActionPill(
                    label: 'Analizsizleri sec',
                    icon: Icons.rule_folder_outlined,
                    onTap: () => setState(
                      () => _selectAllMobileGames(
                        filteredGames
                            .where((game) => game.summary == null)
                            .toList(),
                        true,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _mobileSelectedGameKeys.isEmpty
                        ? null
                        : () => setState(_mobileSelectedGameKeys.clear),
                    icon: const Icon(Icons.deselect_rounded, size: 16),
                    label: const Text('Secimi temizle'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _mobileGamesSource != _MobileGamesSource.local
                        ? null
                        : () async {
                            final removedCount =
                                await controller().cleanupDuplicateGames();
                            if (!context.mounted) {
                              return;
                            }
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  removedCount == 0
                                      ? 'Ayni oyun bulunamadi.'
                                      : '$removedCount tekrar oyun silindi.',
                                ),
                              ),
                            );
                          },
                    icon:
                        const Icon(Icons.cleaning_services_rounded, size: 16),
                    label: const Text('Ayni oyunlari temizle'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _mobileGamesSource != _MobileGamesSource.local
                        ? null
                        : () async {
                            final repairedCount =
                                await controller().repairGameTextEncoding();
                            if (!context.mounted) {
                              return;
                            }
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  repairedCount == 0
                                      ? 'Karakter sorunu bulunan oyun bulunamadi.'
                                      : '$repairedCount oyundaki metin duzeltildi.',
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.text_fields_rounded, size: 16),
                    label: const Text('Turkce karakterleri duzelt'),
                  ),
                  FilledButton.icon(
                    onPressed: selectedFilteredCount == 0
                        ? null
                        : () async {
                            final selected = filteredGames
                                .where(
                                  (game) => _mobileSelectedGameKeys.contains(
                                    _mobileGameSelectionKey(game),
                                  ),
                                )
                                .toList(growable: false);
                            if (selected.isEmpty) {
                              return;
                            }
                            await controller().analyzeGames(
                              selected,
                              depth: _mobileBatchPreset.depth,
                              multiPv: _mobileBatchPreset.multiPv,
                              onlyUnanalyzed: _mobileOnlyUnanalyzed,
                              protectSystem: _mobileProtectSystem,
                            );
                            if (!context.mounted) {
                              return;
                            }
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Toplu analiz basladi: ${selected.length} oyun',
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.batch_prediction_rounded, size: 16),
                    label: const Text('Toplu analiz'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            ...visibleGames.map((game) {
              final analyzed = game.summary != null;
              final isSelected = _mobileSelectedGameKeys
                  .contains(_mobileGameSelectionKey(game));
              return Padding(
                key: ValueKey<String>(
                  'source-${game.id ?? game.pgn.hashCode}',
                ),
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Color.alphaBlend(
                            sourceTone.withValues(alpha: isDark ? 0.30 : 0.18),
                            scheme.surfaceContainerHighest,
                          )
                        : Color.alphaBlend(
                            sourceTone.withValues(alpha: isDark ? 0.12 : 0.06),
                            scheme.surfaceContainerHighest,
                          ),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: isSelected
                          ? Color.alphaBlend(
                              sourceTone.withValues(
                                  alpha: isDark ? 0.55 : 0.42),
                              scheme.outlineVariant,
                            )
                          : Color.alphaBlend(
                              sourceTone.withValues(
                                  alpha: isDark ? 0.22 : 0.14),
                              scheme.outlineVariant,
                            ),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Checkbox(
                        value: isSelected,
                        onChanged: (value) => setState(
                          () => _toggleMobileGameSelection(
                            game,
                            value ?? false,
                          ),
                        ),
                      ),
                      Icon(
                        analyzed ? Icons.check_rounded : Icons.schedule_rounded,
                        color: accent,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              game.localizedTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              [
                                game.opening?.localizedDisplayName ??
                                    'Acilis tespit edilmedi',
                                if (game.createdAt != null)
                                  _formatTimestamp(game.createdAt!)
                                      .split(' • ')
                                      .first,
                              ].join(' • '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: scheme.onSurface,
                          side: BorderSide(
                            color: scheme.outlineVariant,
                          ),
                          minimumSize: const Size(56, 38),
                          backgroundColor: Color.alphaBlend(
                            sourceTone.withValues(alpha: isDark ? 0.16 : 0.08),
                            scheme.surfaceContainerHigh,
                          ),
                        ),
                        onPressed: () async {
                          await controller().loadGame(game);
                          if (context.mounted) {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const MobileAnalysisPage(),
                              ),
                            );
                          }
                        },
                        child: const Text('Ac'),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: pageIndex <= 0
                      ? null
                      : () => setState(
                            () => _setPageIndexForMobileSource(
                              _mobileGamesSource,
                              pageIndex - 1,
                            ),
                          ),
                  icon: const Icon(Icons.chevron_left_rounded),
                  label: const Text('Onceki'),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: pageIndex >= totalPages - 1
                      ? null
                      : () => setState(
                            () => _setPageIndexForMobileSource(
                              _mobileGamesSource,
                              pageIndex + 1,
                            ),
                          ),
                  icon: const Icon(Icons.chevron_right_rounded),
                  label: const Text('Sonraki'),
                ),
              ],
            ),
          ],
        );
      },
      loading: () => const LinearProgressIndicator(),
      error: (error, _) => Text(
        error.toString(),
        style: TextStyle(color: scheme.error),
      ),
    );
  }

  Widget _buildMobileImportSourcesCard(
    BuildContext context, {
    required _AnalysisControllerReader controller,
    required AsyncValue<List<StoredGame>> recentLichessGames,
    required AsyncValue<List<StoredGame>> recentChessComGames,
  }) {
    final lichessCount = recentLichessGames.valueOrNull?.length ?? 0;
    final chessComCount = recentChessComGames.valueOrNull?.length ?? 0;
    final lastLichess = (recentLichessGames.valueOrNull?.isNotEmpty ?? false)
        ? recentLichessGames.valueOrNull!.first
        : null;
    final lastChessCom = (recentChessComGames.valueOrNull?.isNotEmpty ?? false)
        ? recentChessComGames.valueOrNull!.first
        : null;

    return _MobilePanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Bulut ice aktarma',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _ShellStatusChip(label: 'Lichess', value: '$lichessCount'),
              _ShellStatusChip(label: 'Chess.com', value: '$chessComCount'),
            ],
          ),
          const SizedBox(height: 10),
          _MobileInsightCard(
            title: 'Kaynaklar',
            tone: Theme.of(context).colorScheme.secondary,
            body: [
              'Masaustundeki kutuphane mantigi burada da var. Kullanici adi girerek son oyunlari ice aktarabilirsiniz.',
              if (lastLichess != null)
                'Son Lichess: ${lastLichess.localizedTitle}',
              if (lastChessCom != null)
                'Son Chess.com: ${lastChessCom.localizedTitle}',
            ].join('\n'),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _MobileActionPill(
                label: 'Akilli senkron',
                icon: Icons.sync_alt_rounded,
                filled: true,
                onTap: () async {
                  await _showSmartCloudSyncDialog(
                    context,
                    controller: controller,
                  );
                },
              ),
              _MobileActionPill(
                label: 'Hizli tekrar',
                icon: Icons.history_toggle_off_rounded,
                onTap: () async {
                  await _runSmartCloudSyncFromSaved(
                    context,
                    controller: controller,
                  );
                },
              ),
              _MobileActionPill(
                label: 'Lichess',
                icon: Icons.cloud_download_rounded,
                onTap: () async {
                  await _showCloudImportDialog(
                    context,
                    title: 'Lichess ice aktar',
                    hintText: 'Lichess kullanici adi',
                    onImport: (request) => controller().importLichessGames(
                      username: request.username,
                      maxGames: request.maxGames,
                      fromDate: request.fromDate,
                      toDate: request.toDate,
                      ratedOnly: request.ratedOnly,
                      timeClasses: request.timeClasses,
                    ),
                  );
                },
              ),
              _MobileActionPill(
                label: 'Chess.com',
                icon: Icons.cloud_sync_outlined,
                onTap: () async {
                  await _showCloudImportDialog(
                    context,
                    title: 'Chess.com ice aktar',
                    hintText: 'Chess.com kullanici adi',
                    onImport: (request) => controller().importChessComGames(
                      username: request.username,
                      maxGames: request.maxGames,
                      fromDate: request.fromDate,
                      toDate: request.toDate,
                      ratedOnly: request.ratedOnly,
                      timeClasses: request.timeClasses,
                    ),
                  );
                },
              ),
              if (lastLichess != null)
                _MobileActionPill(
                  label: 'Son Lichess',
                  icon: Icons.open_in_new_rounded,
                  onTap: () async {
                    await controller().loadGame(lastLichess);
                    if (context.mounted) {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const MobileAnalysisPage(),
                        ),
                      );
                    }
                  },
                ),
              if (lastChessCom != null)
                _MobileActionPill(
                  label: 'Son Chess.com',
                  icon: Icons.open_in_new_rounded,
                  onTap: () async {
                    await controller().loadGame(lastChessCom);
                    if (context.mounted) {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const MobileAnalysisPage(),
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  int _pageIndexForMobileSource(_MobileGamesSource source) {
    return switch (source) {
      _MobileGamesSource.local => _mobileLocalGamesPageIndex,
      _MobileGamesSource.lichess => _mobileLichessGamesPageIndex,
      _MobileGamesSource.chessCom => _mobileChessComGamesPageIndex,
    };
  }

  void _setPageIndexForMobileSource(_MobileGamesSource source, int pageIndex) {
    final normalized = pageIndex < 0 ? 0 : pageIndex;
    switch (source) {
      case _MobileGamesSource.local:
        _mobileLocalGamesPageIndex = normalized;
        break;
      case _MobileGamesSource.lichess:
        _mobileLichessGamesPageIndex = normalized;
        break;
      case _MobileGamesSource.chessCom:
        _mobileChessComGamesPageIndex = normalized;
        break;
    }
  }

  String _mobileGameSelectionKey(StoredGame game) {
    return '${game.id ?? '-'}|${game.title}|${game.createdAt?.toIso8601String() ?? '-'}';
  }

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
    required _MobileGameSearchField field,
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    final dateLabel = game.createdAt == null
        ? ''
        : '${game.createdAt!.day.toString().padLeft(2, '0')}.${game.createdAt!.month.toString().padLeft(2, '0')}.${game.createdAt!.year}';
    if (fromDate != null && (game.createdAt == null || game.createdAt!.isBefore(DateTime(fromDate.year, fromDate.month, fromDate.day)))) {
      return false;
    }
    if (toDate != null && (game.createdAt == null || game.createdAt!.isAfter(DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59)))) {
      return false;
    }
    if (query.isEmpty) {
      return true;
    }
    final haystack = switch (field) {
      _MobileGameSearchField.all => <String>[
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
      _MobileGameSearchField.white => game.whitePlayer,
      _MobileGameSearchField.black => game.blackPlayer,
      _MobileGameSearchField.opening => game.opening?.localizedDisplayName ?? '',
      _MobileGameSearchField.eco => game.opening?.eco ?? '',
      _MobileGameSearchField.tournament => game.headers['Event'] ?? '',
    }.toLowerCase();
    return haystack.contains(query);
  }

  String _formatFilterDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day.$month.${date.year}';
  }

  void _applyQuickDateFilter(_QuickDateFilter filter) {
    final now = DateTime.now();
    switch (filter) {
      case _QuickDateFilter.last7Days:
        _mobileGamesFromDateController.text =
            _formatFilterDate(now.subtract(const Duration(days: 7)));
        _mobileGamesToDateController.text = _formatFilterDate(now);
        break;
      case _QuickDateFilter.last30Days:
        _mobileGamesFromDateController.text =
            _formatFilterDate(now.subtract(const Duration(days: 30)));
        _mobileGamesToDateController.text = _formatFilterDate(now);
        break;
      case _QuickDateFilter.thisMonth:
        _mobileGamesFromDateController.text =
            _formatFilterDate(DateTime(now.year, now.month, 1));
        _mobileGamesToDateController.text = _formatFilterDate(now);
        break;
      case _QuickDateFilter.clear:
        _mobileGamesFromDateController.clear();
        _mobileGamesToDateController.clear();
        break;
    }
    _setPageIndexForMobileSource(_mobileGamesSource, 0);
  }

  void _toggleMobileGameSelection(StoredGame game, bool selected) {
    final key = _mobileGameSelectionKey(game);
    if (selected) {
      _mobileSelectedGameKeys.add(key);
    } else {
      _mobileSelectedGameKeys.remove(key);
    }
  }

  void _selectVisibleMobileGames(List<StoredGame> games, bool selected) {
    for (final game in games) {
      _toggleMobileGameSelection(game, selected);
    }
  }

  void _selectAllMobileGames(List<StoredGame> games, bool selected) {
    for (final game in games) {
      _toggleMobileGameSelection(game, selected);
    }
  }

  Future<void> _showCloudImportDialog(
    BuildContext context, {
    required String title,
    required String hintText,
    required Future<int> Function(_CloudImportRequest request) onImport,
  }) async {
    final usernameController = TextEditingController();
    final countController = TextEditingController(text: '20');
    var ratedOnly = false;
    DateTime? fromDate;
    DateTime? toDate;
    final selectedSpeeds = <_CloudImportSpeed>{};
    try {
      final result = await showDialog<_CloudImportRequest>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (dialogContext, setDialogState) {
              final canSubmit = usernameController.text.trim().isNotEmpty;

              Future<void> pickDate({
                required bool isFrom,
              }) async {
                final initialDate =
                    (isFrom ? fromDate : toDate) ?? DateTime.now();
                final picked = await showDatePicker(
                  context: dialogContext,
                  initialDate: initialDate,
                  firstDate: DateTime(2010),
                  lastDate: DateTime.now(),
                );
                if (picked == null) {
                  return;
                }
                setDialogState(() {
                  if (isFrom) {
                    fromDate = picked;
                  } else {
                    toDate = picked;
                  }
                });
              }

              String formatDate(DateTime? date) {
                if (date == null) {
                  return '-';
                }
                return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
              }

              return AlertDialog(
                title: Text(title),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      TextField(
                        controller: usernameController,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(hintText: hintText),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: countController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: 'Oyun sayisi',
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Tarih araligi',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          OutlinedButton.icon(
                            onPressed: () => pickDate(isFrom: true),
                            icon: const Icon(Icons.event_rounded, size: 18),
                            label: Text('Baslangic ${formatDate(fromDate)}'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => pickDate(isFrom: false),
                            icon: const Icon(Icons.event_available_rounded,
                                size: 18),
                            label: Text('Bitis ${formatDate(toDate)}'),
                          ),
                          if (fromDate != null || toDate != null)
                            TextButton(
                              onPressed: () {
                                setDialogState(() {
                                  fromDate = null;
                                  toDate = null;
                                });
                              },
                              child: const Text('Temizle'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SwitchListTile.adaptive(
                        value: ratedOnly,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Sadece rated oyunlar'),
                        onChanged: (value) {
                          setDialogState(() {
                            ratedOnly = value;
                          });
                        },
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Tempo',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _CloudImportSpeed.values.map((speed) {
                          final label = switch (speed) {
                            _CloudImportSpeed.blitz => 'Blitz',
                            _CloudImportSpeed.rapid => 'Rapid',
                            _CloudImportSpeed.classical => 'Classical',
                          };
                          final selected = selectedSpeeds.contains(speed);
                          return FilterChip(
                            label: Text(label),
                            selected: selected,
                            onSelected: (value) {
                              setDialogState(() {
                                if (value) {
                                  selectedSpeeds.add(speed);
                                } else {
                                  selectedSpeeds.remove(speed);
                                }
                              });
                            },
                          );
                        }).toList(),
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
                    onPressed: canSubmit
                        ? () {
                            final username = usernameController.text.trim();
                            final maxGames =
                                int.tryParse(countController.text.trim()) ?? 20;
                            Navigator.of(dialogContext).pop(
                              _CloudImportRequest(
                                username: username,
                                maxGames: maxGames.clamp(1, 100),
                                fromDate: fromDate,
                                toDate: toDate,
                                ratedOnly: ratedOnly,
                                timeClasses: selectedSpeeds.map((speed) {
                                  return switch (speed) {
                                    _CloudImportSpeed.blitz => 'blitz',
                                    _CloudImportSpeed.rapid => 'rapid',
                                    _CloudImportSpeed.classical => 'classical',
                                  };
                                }).toSet(),
                              ),
                            );
                          }
                        : null,
                    child: const Text('Ice aktar'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (!context.mounted || result == null) {
        return;
      }
      final username = result.username;
      final importedCount = await onImport(result);
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$username icin $importedCount oyun ice aktarildi.',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    } finally {
      usernameController.dispose();
      countController.dispose();
    }
  }

  Future<void> _showSmartCloudSyncDialog(
    BuildContext context, {
    required _AnalysisControllerReader controller,
  }) async {
    final defaults = await controller().loadCloudImportPreferences();
    if (!context.mounted) {
      return;
    }
    final lichessController = TextEditingController(
      text: defaults.lichessUsername ?? '',
    );
    final chessComController = TextEditingController(
      text: defaults.chessComUsername ?? '',
    );
    final countController = TextEditingController(
      text: defaults.lichessMaxGames.toString(),
    );
    try {
      final request = await showDialog<_SmartCloudImportRequest>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (dialogContext, setDialogState) {
              final hasInput = lichessController.text.trim().isNotEmpty ||
                  chessComController.text.trim().isNotEmpty;
              return AlertDialog(
                title: const Text('Akilli senkron'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      TextField(
                        controller: lichessController,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Lichess kullanici adi (opsiyonel)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: chessComController,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Chess.com kullanici adi (opsiyonel)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: countController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: 'Kaynak basi oyun sayisi',
                        ),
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
                    onPressed: hasInput
                        ? () {
                            Navigator.of(dialogContext).pop(
                              _SmartCloudImportRequest(
                                lichessUsername: lichessController.text.trim(),
                                chessComUsername:
                                    chessComController.text.trim(),
                                maxGames: (int.tryParse(
                                          countController.text.trim(),
                                        ) ??
                                        20)
                                    .clamp(1, 100),
                              ),
                            );
                          }
                        : null,
                    child: const Text('Senkronu baslat'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (!context.mounted || request == null) {
        return;
      }

      final result = await controller().runSmartCloudSync(
        lichessUsername: request.lichessUsername,
        chessComUsername: request.chessComUsername,
        lichessMaxGames: request.maxGames,
        chessComMaxGames: request.maxGames,
      );

      if (!context.mounted) {
        return;
      }
      setState(() => _mobileGamesSource = _MobileGamesSource.local);
      final detail = result.notes.isEmpty ? '' : '\n${result.notes.join('\n')}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${result.summary}$detail')),
      );
    } finally {
      lichessController.dispose();
      chessComController.dispose();
      countController.dispose();
    }
  }

  Future<void> _runSmartCloudSyncFromSaved(
    BuildContext context, {
    required _AnalysisControllerReader controller,
  }) async {
    final defaults = await controller().loadCloudImportPreferences();
    final result = await controller().runSmartCloudSyncWithSavedPreferences();
    if (!context.mounted) {
      return;
    }
    setState(() => _mobileGamesSource = _MobileGamesSource.local);
    final hasUsernames = (defaults.lichessUsername?.isNotEmpty ?? false) ||
        (defaults.chessComUsername?.isNotEmpty ?? false);
    final detail = result.notes.isEmpty ? '' : '\n${result.notes.join('\n')}';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          hasUsernames
              ? '${result.summary}$detail'
              : 'Kayitli kullanici adi yok. Once Akilli senkron ile hesaplari girin.',
        ),
      ),
    );
  }
}

class _MobileShellBrand extends StatelessWidget {
  const _MobileShellBrand({this.displayName});

  final String? displayName;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.sports_esports_rounded,
            color: scheme.primary,
            size: 16,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'ChessCoach',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  height: 1.0,
                ),
              ),
              if (displayName != null && displayName!.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  displayName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    height: 1.0,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MobilePanelCard extends StatelessWidget {
  const _MobilePanelCard({
    required this.child,
    this.tone,
  });

  final Widget child;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = tone == null
        ? scheme.surfaceContainerHigh
        : Color.alphaBlend(
            tone!.withValues(alpha: isDark ? 0.14 : 0.07),
            scheme.surfaceContainerHigh,
          );
    final borderColor = tone == null
        ? scheme.outlineVariant
        : Color.alphaBlend(
            tone!.withValues(alpha: isDark ? 0.20 : 0.10),
            scheme.outlineVariant,
          );
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _MobileActionPill extends StatelessWidget {
  const _MobileActionPill({
    required this.label,
    required this.icon,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 6, bottom: 6),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: filled ? scheme.onPrimary : scheme.onSurface,
          backgroundColor:
              filled ? scheme.primary : scheme.surfaceContainerHigh,
          side: BorderSide(
            color: filled ? scheme.primary : scheme.outlineVariant,
          ),
          minimumSize: const Size(40, 38),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        onPressed: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                height: 1.0,
                fontWeight: filled ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShellStatusChip extends StatelessWidget {
  const _ShellStatusChip({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: RichText(
        text: TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text: '$label ',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                height: 1.0,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                height: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileDashboardTabButton extends StatelessWidget {
  const _MobileDashboardTabButton({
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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? scheme.primary : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? scheme.onPrimary : scheme.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 11,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _MobileSummaryRow extends StatelessWidget {
  const _MobileSummaryRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 11,
                height: 1.1,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 11,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileMetricCard extends StatelessWidget {
  const _MobileMetricCard({
    required this.title,
    required this.rows,
  });

  final String title;
  final List<MapEntry<String, String>> rows;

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
          const SizedBox(height: 10),
          ...rows.map(
            (row) => _MobileSummaryRow(
              label: row.key,
              value: row.value,
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileInsightCard extends StatelessWidget {
  const _MobileInsightCard({
    required this.title,
    required this.body,
    this.tone,
  });

  final String title;
  final String body;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = tone == null
        ? scheme.surfaceContainerHighest
        : Color.alphaBlend(
            tone!.withValues(alpha: isDark ? 0.16 : 0.09),
            scheme.surfaceContainerHighest,
          );
    final borderColor = tone == null
        ? scheme.outlineVariant
        : Color.alphaBlend(
            tone!.withValues(alpha: isDark ? 0.22 : 0.12),
            scheme.outlineVariant,
          );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 11,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 10.5,
              height: 1.34,
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileListTile extends StatelessWidget {
  const _MobileListTile({
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final String title;
  final String subtitle;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 10,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            trailing,
            style: TextStyle(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 11,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShellFilterChip extends StatelessWidget {
  const _ShellFilterChip({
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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primaryContainer
                : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              fontSize: 11,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

extension on _MobileBatchPreset {
  String get label => switch (this) {
        _MobileBatchPreset.quick => 'Hizli',
        _MobileBatchPreset.balanced => 'Dengeli',
        _MobileBatchPreset.deep => 'Derin',
      };

  int get depth => switch (this) {
        _MobileBatchPreset.quick => 6,
        _MobileBatchPreset.balanced => 8,
        _MobileBatchPreset.deep => 10,
      };

  int get multiPv => switch (this) {
        _MobileBatchPreset.quick => 1,
        _MobileBatchPreset.balanced => 1,
        _MobileBatchPreset.deep => 2,
      };
}

String _formatTrendPercent(double delta) {
  final sign = delta >= 0 ? '+' : '';
  return '$sign${(delta * 100).toStringAsFixed(1)} puan';
}

String _formatCplDelta(double delta) {
  final sign = delta >= 0 ? '+' : '';
  return '$sign${delta.toStringAsFixed(0)} CPL';
}

class _RecentFilterChip extends StatelessWidget {
  const _RecentFilterChip({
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
      child: ChoiceChip(
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            height: 1.0,
          ),
        ),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
        ),
        selectedColor: scheme.primary,
        backgroundColor: scheme.surfaceContainerHighest,
        labelStyle: TextStyle(
          color: selected ? scheme.onPrimary : scheme.onSurface,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _ProgressTrendChart extends StatelessWidget {
  const _ProgressTrendChart({required this.snapshot});

  final ProgressSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    if (snapshot.trendPoints.length < 2) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color:
              Theme.of(context).colorScheme.surfaceTint.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Text(
          'Trend grafigi icin en az iki analizli oyun gerekiyor.',
        ),
      );
    }

    final cplSpots = <FlSpot>[];
    final blunderSpots = <FlSpot>[];
    for (var i = 0; i < snapshot.trendPoints.length; i++) {
      final point = snapshot.trendPoints[i];
      cplSpots.add(FlSpot(i.toDouble(), point.averageCentipawnLoss));
      blunderSpots.add(FlSpot(i.toDouble(), point.blunderRate * 100));
    }

    final cplMax = snapshot.trendPoints
        .map((point) => point.averageCentipawnLoss)
        .reduce((a, b) => a > b ? a : b);
    final blunderMax = snapshot.trendPoints
        .map((point) => point.blunderRate * 100)
        .reduce((a, b) => a > b ? a : b);
    final leftMax = (cplMax + 10).clamp(20, 400).toDouble();
    final rightMax = (blunderMax + 4).clamp(8, 100).toDouble();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color:
            Theme.of(context).colorScheme.surfaceTint.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'CPL ve blunder degisimi',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Sol eksen CPL, sag eksen blunder yuzdesi. Noktalar secilen pencereye gore gruplanir.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 220,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: leftMax,
                gridData: FlGridData(
                  show: true,
                  horizontalInterval: _axisInterval(leftMax),
                  drawVerticalLine: false,
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      interval: _axisInterval(leftMax),
                    ),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 38,
                      interval: _axisInterval(rightMax),
                      getTitlesWidget: (value, meta) {
                        final scaledValue = (value / leftMax) * rightMax;
                        return Text(
                          '${scaledValue.toStringAsFixed(0)}%',
                          style: Theme.of(context).textTheme.bodySmall,
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < 0 || index >= snapshot.trendPoints.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            snapshot.trendPoints[index].label,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (spots) {
                      return spots.map((spot) {
                        final index = spot.x.toInt();
                        final point = snapshot.trendPoints[index];
                        final label = spot.barIndex == 0
                            ? 'CPL ${point.averageCentipawnLoss.toStringAsFixed(0)}'
                            : 'Agir hata %${(point.blunderRate * 100).toStringAsFixed(1)}';
                        return LineTooltipItem(
                          '${point.label}\n$label\n${point.gamesCount} oyun',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: <LineChartBarData>[
                  LineChartBarData(
                    spots: cplSpots,
                    isCurved: true,
                    barWidth: 3,
                    color: const Color(0xFF8A5A44),
                    dotData: const FlDotData(show: true),
                  ),
                  LineChartBarData(
                    spots: blunderSpots
                        .map(
                          (spot) => FlSpot(
                            spot.x,
                            (spot.y / rightMax) * leftMax,
                          ),
                        )
                        .toList(),
                    isCurved: true,
                    barWidth: 3,
                    color: const Color(0xFF2D6A4F),
                    dotData: const FlDotData(show: true),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const <Widget>[
              _ChartLegend(
                color: Color(0xFF8A5A44),
                label: 'Ort. CPL',
              ),
              _ChartLegend(
                color: Color(0xFF2D6A4F),
                label: 'Agir hata %',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

double _axisInterval(double maxValue) {
  return (maxValue / 4).clamp(2, 100).toDouble();
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceTint.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label),
        ],
      ),
    );
  }
}

String _formatTimestamp(DateTime value) {
  final twoDigitMonth = value.month.toString().padLeft(2, '0');
  final twoDigitDay = value.day.toString().padLeft(2, '0');
  final twoDigitHour = value.hour.toString().padLeft(2, '0');
  final twoDigitMinute = value.minute.toString().padLeft(2, '0');
  return '$twoDigitDay.$twoDigitMonth.${value.year} • $twoDigitHour:$twoDigitMinute';
}

String _phaseLabel(GamePhase phase) {
  return switch (phase) {
    GamePhase.opening => 'Acilis',
    GamePhase.middlegame => 'Orta oyun',
    GamePhase.endgame => 'Oyun sonu',
  };
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onPressed,
    required this.icon,
    required this.accent,
    this.enabled = true,
  });

  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onPressed;
  final IconData icon;
  final Color accent;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 348,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Icon(icon, color: accent),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 42,
                      height: 6,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                ),
                const SizedBox(height: 10),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        height: 1.55,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.7),
                      ),
                ),
                const SizedBox(height: 22),
                FilledButton.tonalIcon(
                  onPressed: enabled ? onPressed : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: accent.withValues(alpha: 0.12),
                    foregroundColor: accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                  icon: const Icon(Icons.arrow_outward_rounded, size: 18),
                  label: Text(actionLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroEyebrow extends StatelessWidget {
  const _HeroEyebrow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .primaryContainer
            .withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8), // Modern softer radius
        border: Border.all(
            color:
                Theme.of(context).colorScheme.primary.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          label.toUpperCase(),
          style: TextStyle(
            color: Theme.of(context).colorScheme.primaryContainer,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
            color:
                Theme.of(context).colorScheme.secondary.withValues(alpha: 0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.secondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceTint.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.7),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.value,
    required this.tone,
  });

  final String label;
  final String value;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          '$label: $value',
          style: TextStyle(color: tone, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

String _formatHamleValue(int ply) {
  if (ply <= 0) {
    return '-';
  }
  return '${((ply + 1) ~/ 2)}';
}
