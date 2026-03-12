import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/controllers/analysis_controller.dart';
import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/engine/stockfish_locator.dart';
import 'package:chesscoach/ui/pages/analysis_page.dart';

enum _WorkspaceSection { dashboard, analysis, library, settings }

class DesktopShellPage extends ConsumerStatefulWidget {
  const DesktopShellPage({super.key});

  @override
  ConsumerState<DesktopShellPage> createState() => _DesktopShellPageState();
}

class _DesktopShellPageState extends ConsumerState<DesktopShellPage> {
  _WorkspaceSection _section = _WorkspaceSection.dashboard;

  @override
  Widget build(BuildContext context) {
    final analysisState = ref.watch(analysisProvider);
    final recentGames = ref.watch(recentGamesProvider);
    final progressSnapshot = ref.watch(progressSnapshotProvider);
    final selectedPeriod = ref.watch(selectedProgressPeriodProvider);
    final stockfishLocation = StockfishLocator.locate();

    return Scaffold(
      backgroundColor: const Color(0xFFE8E2D4),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFF3EEE4),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0x1F000000)),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x12000000),
                  blurRadius: 18,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: <Widget>[
                _DesktopMenuBar(
                  selectedSection: _section,
                  onSelectSection: (section) {
                    setState(() {
                      _section = section;
                    });
                  },
                ),
                _CommandRibbon(
                  stockfishReady: stockfishLocation.exists,
                  isAnalyzing: analysisState.isAnalyzing,
                  onPickPgn: _pickPgn,
                  onLoadDemo: _loadDemo,
                  onAnalyze: _analyzeCurrentGame,
                  onAnalyzeStart: _analyzeStartPosition,
                ),
                const Divider(height: 1),
                Expanded(
                  child: Row(
                    children: <Widget>[
                      _SideWorkspaceNav(
                        selectedSection: _section,
                        onSelectSection: (section) {
                          setState(() {
                            _section = section;
                          });
                        },
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: switch (_section) {
                              _WorkspaceSection.dashboard =>
                                _DashboardWorkspace(
                                  key: const ValueKey('dashboard'),
                                  recentGames: recentGames,
                                  progressSnapshot: progressSnapshot,
                                  selectedPeriod: selectedPeriod,
                                  stockfishReady: stockfishLocation.exists,
                                  analysisState: analysisState,
                                  onOpenAnalysis: _openAnalysis,
                                ),
                              _WorkspaceSection.analysis => _AnalysisWorkspace(
                                  key: const ValueKey('analysis'),
                                  analysisState: analysisState,
                                  onOpenAnalysis: _openAnalysis,
                                  onAnalyze: _analyzeCurrentGame,
                                ),
                              _WorkspaceSection.library => _LibraryWorkspace(
                                  key: const ValueKey('library'),
                                  recentGames: recentGames,
                                  onOpenGame: _openStoredGame,
                                ),
                              _WorkspaceSection.settings => _SettingsWorkspace(
                                  key: const ValueKey('settings'),
                                  stockfishLocation: stockfishLocation,
                                ),
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _StatusStrip(
                  stockfishReady: stockfishLocation.exists,
                  analysisState: analysisState,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  AnalysisController get _controller => ref.read(analysisProvider.notifier);

  Future<void> _pickPgn() async {
    await _controller.pickAndImportPgn();
    if (!mounted) return;
    setState(() => _section = _WorkspaceSection.analysis);
  }

  Future<void> _loadDemo() async {
    await _controller.loadDemoGame();
    if (!mounted) return;
    setState(() => _section = _WorkspaceSection.analysis);
  }

  Future<void> _analyzeCurrentGame() async {
    await _controller.analyzeCurrentGame();
    if (!mounted) return;
    setState(() => _section = _WorkspaceSection.analysis);
  }

  Future<void> _analyzeStartPosition() async {
    await _controller.analyzeStartPosition();
    if (!mounted) return;
    setState(() => _section = _WorkspaceSection.analysis);
  }

  Future<void> _openAnalysis() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AnalysisPage()));
  }

  Future<void> _openStoredGame(StoredGame game) async {
    await _controller.loadGame(game);
    if (!mounted) return;
    setState(() => _section = _WorkspaceSection.analysis);
  }
}

class _DesktopMenuBar extends StatelessWidget {
  const _DesktopMenuBar({
    required this.selectedSection,
    required this.onSelectSection,
  });

  final _WorkspaceSection selectedSection;
  final ValueChanged<_WorkspaceSection> onSelectSection;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        color: Color(0xFFE4E8EF),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.dashboard_customize_rounded, size: 18),
          const SizedBox(width: 10),
          MenuBar(
            style: const MenuStyle(
              backgroundColor: WidgetStatePropertyAll<Color>(Color(0xFFE4E8EF)),
              elevation: WidgetStatePropertyAll<double>(0),
            ),
            children: <Widget>[
              SubmenuButton(
                menuChildren: <Widget>[
                  MenuItemButton(
                    onPressed: () =>
                        onSelectSection(_WorkspaceSection.dashboard),
                    child: const Text('Ana masa'),
                  ),
                  MenuItemButton(
                    onPressed: () => onSelectSection(_WorkspaceSection.library),
                    child: const Text('Oyun kutuphanesi'),
                  ),
                  MenuItemButton(
                    onPressed: () =>
                        onSelectSection(_WorkspaceSection.settings),
                    child: const Text('Uygulama ayarlari'),
                  ),
                ],
                child: const Text('Dosya'),
              ),
              SubmenuButton(
                menuChildren: <Widget>[
                  MenuItemButton(
                    onPressed: () =>
                        onSelectSection(_WorkspaceSection.analysis),
                    child: const Text('Analiz masasi'),
                  ),
                  MenuItemButton(
                    onPressed: () =>
                        onSelectSection(_WorkspaceSection.dashboard),
                    child: const Text('Performans paneli'),
                  ),
                ],
                child: const Text('Calisma'),
              ),
              const SubmenuButton(
                menuChildren: <Widget>[
                  MenuItemButton(child: Text('Masaustu yerlesimi etkin')),
                ],
                child: Text('Gorunum'),
              ),
              const SubmenuButton(
                menuChildren: <Widget>[
                  MenuItemButton(child: Text('ChessCoach Desktop')),
                ],
                child: Text('Yardim'),
              ),
            ],
          ),
          const Spacer(),
          Text(
            switch (selectedSection) {
              _WorkspaceSection.dashboard => 'Ana masa',
              _WorkspaceSection.analysis => 'Analiz',
              _WorkspaceSection.library => 'Kutuphane',
              _WorkspaceSection.settings => 'Ayarlar',
            },
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _CommandRibbon extends StatelessWidget {
  const _CommandRibbon({
    required this.stockfishReady,
    required this.isAnalyzing,
    required this.onPickPgn,
    required this.onLoadDemo,
    required this.onAnalyze,
    required this.onAnalyzeStart,
  });

  final bool stockfishReady;
  final bool isAnalyzing;
  final Future<void> Function() onPickPgn;
  final Future<void> Function() onLoadDemo;
  final Future<void> Function() onAnalyze;
  final Future<void> Function() onAnalyzeStart;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 112,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: const Color(0xFFF7F8FB),
      child: Row(
        children: <Widget>[
          _RibbonGroup(
            title: 'Dosya',
            children: <Widget>[
              _RibbonButton(
                icon: Icons.folder_open_rounded,
                label: 'PGN ac',
                onPressed: onPickPgn,
              ),
              _RibbonButton(
                icon: Icons.sports_esports_rounded,
                label: 'Demo',
                onPressed: onLoadDemo,
              ),
            ],
          ),
          _RibbonGroup(
            title: 'Analiz',
            children: <Widget>[
              _RibbonButton(
                icon: Icons.psychology_alt_rounded,
                label: isAnalyzing ? 'Calisiyor' : 'Oyunu analiz et',
                onPressed: isAnalyzing ? null : onAnalyze,
              ),
              _RibbonButton(
                icon: Icons.memory_rounded,
                label: 'Motor testi',
                onPressed: stockfishReady ? onAnalyzeStart : null,
              ),
            ],
          ),
          _RibbonGroup(
            title: 'Durum',
            children: <Widget>[
              _IndicatorBadge(
                label: stockfishReady ? 'Stockfish hazir' : 'Stockfish eksik',
                color: stockfishReady
                    ? const Color(0xFF2B6A4A)
                    : const Color(0xFF9A6B26),
              ),
              _IndicatorBadge(
                label: isAnalyzing ? 'Analiz aktif' : 'Beklemede',
                color: isAnalyzing
                    ? const Color(0xFF8C3D1F)
                    : const Color(0xFF52606D),
              ),
            ],
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _RibbonGroup extends StatelessWidget {
  const _RibbonGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x14000000)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Row(
              children: children
                  .map(
                    (child) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: child,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: const Color(0xFF667085),
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _RibbonButton extends StatelessWidget {
  const _RibbonButton({
    required this.icon,
    required this.label,
    this.onPressed,
  });

  final IconData icon;
  final String label;
  final Future<void> Function()? onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onPressed == null ? null : () => onPressed!.call(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: onPressed == null
              ? const Color(0xFFF1F3F6)
              : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x14000000)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              icon,
              size: 18,
              color: onPressed == null
                  ? const Color(0xFF9AA4B2)
                  : const Color(0xFF183226),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IndicatorBadge extends StatelessWidget {
  const _IndicatorBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        )
            .textTheme
            .labelMedium
            ?.copyWith(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _SideWorkspaceNav extends StatelessWidget {
  const _SideWorkspaceNav({
    required this.selectedSection,
    required this.onSelectSection,
  });

  final _WorkspaceSection selectedSection;
  final ValueChanged<_WorkspaceSection> onSelectSection;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 94,
      color: const Color(0xFFF0F2F6),
      child: Column(
        children: <Widget>[
          const SizedBox(height: 10),
          _NavButton(
            icon: Icons.space_dashboard_rounded,
            label: 'Masa',
            selected: selectedSection == _WorkspaceSection.dashboard,
            onTap: () => onSelectSection(_WorkspaceSection.dashboard),
          ),
          _NavButton(
            icon: Icons.psychology_alt_rounded,
            label: 'Analiz',
            selected: selectedSection == _WorkspaceSection.analysis,
            onTap: () => onSelectSection(_WorkspaceSection.analysis),
          ),
          _NavButton(
            icon: Icons.collections_bookmark_rounded,
            label: 'Oyunlar',
            selected: selectedSection == _WorkspaceSection.library,
            onTap: () => onSelectSection(_WorkspaceSection.library),
          ),
          _NavButton(
            icon: Icons.settings_rounded,
            label: 'Ayar',
            selected: selectedSection == _WorkspaceSection.settings,
            onTap: () => onSelectSection(_WorkspaceSection.settings),
          ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF183226) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: <Widget>[
              Icon(
                icon,
                color: selected ? Colors.white : const Color(0xFF3A4A42),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: selected ? Colors.white : const Color(0xFF3A4A42),
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardWorkspace extends ConsumerWidget {
  const _DashboardWorkspace({
    super.key,
    required this.recentGames,
    required this.progressSnapshot,
    required this.selectedPeriod,
    required this.stockfishReady,
    required this.analysisState,
    required this.onOpenAnalysis,
  });

  final AsyncValue<List<StoredGame>> recentGames;
  final AsyncValue<ProgressSnapshot?> progressSnapshot;
  final ProgressPeriod selectedPeriod;
  final bool stockfishReady;
  final AnalysisState analysisState;
  final Future<void> Function() onOpenAnalysis;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _WorkspaceHeader(
          title: 'Ana masa',
          subtitle: 'Masaustu akisi icin sabit paneller ve hizli komutlar.',
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Row(
            children: <Widget>[
              Expanded(
                flex: 3,
                child: Column(
                  children: <Widget>[
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: _PanelCard(
                              title: 'Durum ozeti',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  _SummaryLine(
                                    label: 'Secili pencere',
                                    value: selectedPeriod.label,
                                  ),
                                  _SummaryLine(
                                    label: 'Motor',
                                    value: stockfishReady ? 'Hazir' : 'Eksik',
                                  ),
                                  _SummaryLine(
                                    label: 'Gecerli oyun',
                                    value: analysisState.game?.title ?? 'Yok',
                                  ),
                                  _SummaryLine(
                                    label: 'Analiz',
                                    value: analysisState.isAnalyzing
                                        ? 'Devam ediyor'
                                        : 'Beklemede',
                                  ),
                                  const Spacer(),
                                  FilledButton.icon(
                                    onPressed: analysisState.game == null
                                        ? null
                                        : onOpenAnalysis,
                                    icon: const Icon(Icons.launch_rounded),
                                    label: const Text('Analiz masasini ac'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _PanelCard(
                              title: 'Gelisim penceresi',
                              child: progressSnapshot.when(
                                data: (snapshot) {
                                  if (snapshot == null) {
                                    return const Center(
                                      child: Text(
                                        'Yeterli analiz yok.\nBirkac oyunu tam analizden gecir.',
                                        textAlign: TextAlign.center,
                                      ),
                                    );
                                  }
                                  return ListView(
                                    physics: const ClampingScrollPhysics(),
                                    children: <Widget>[
                                      Text(
                                        snapshot.headline,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                                fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 10),
                                      _SummaryLine(
                                        label: 'Analizli oyun',
                                        value: '${snapshot.analyzedGames}',
                                      ),
                                      _SummaryLine(
                                        label: 'Ort. CPL',
                                        value: snapshot.averageCentipawnLoss
                                            .toStringAsFixed(0),
                                      ),
                                      _SummaryLine(
                                        label: 'Blunder',
                                        value:
                                            '%${(snapshot.blunderRate * 100).toStringAsFixed(1)}',
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        snapshot.recommendations
                                            .take(2)
                                            .join('\n'),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  );
                                },
                                error: (error, _) =>
                                    Center(child: Text(error.toString())),
                                loading: () => const Center(
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: _PanelCard(
                        title: 'Calisma notlari',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: ListView(
                                physics: const ClampingScrollPhysics(),
                                children: const <Widget>[
                                  _NoteRow(
                                    title: '1. Import',
                                    body:
                                        'PGN ac ya da demo oyunla analizi baslat.',
                                  ),
                                  _NoteRow(
                                    title: '2. Analiz',
                                    body:
                                        'Motor satirlarini ve kritik hata panellerini sabit masada incele.',
                                  ),
                                  _NoteRow(
                                    title: '3. Tekrar',
                                    body:
                                        'Kutuphane panelinden son oyunlari yeniden ac.',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: ProgressPeriod.values
                                  .map(
                                    (period) => ChoiceChip(
                                      label: Text(period.label),
                                      selected: selectedPeriod == period,
                                      onSelected: (_) => ref
                                          .read(
                                            selectedProgressPeriodProvider
                                                .notifier,
                                          )
                                          .state = period,
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: _PanelCard(
                  title: 'Son oyunlar',
                  child: recentGames.when(
                    data: (games) {
                      if (games.isEmpty) {
                        return const Center(
                          child: Text('Kutuphane bos. Ilk oyunu yukle.'),
                        );
                      }
                      return ListView(
                        physics: const ClampingScrollPhysics(),
                        children: games.take(8).map((game) {
                          final hasSummary = game.summary != null;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: const Color(0x14000000)),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  hasSummary
                                      ? Icons.check_circle_rounded
                                      : Icons.schedule_rounded,
                                  color: hasSummary
                                      ? const Color(0xFF2B6A4A)
                                      : const Color(0xFF8A6B3F),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        game.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                                fontWeight: FontWeight.w700),
                                      ),
                                      Text(
                                        game.opening?.displayName ??
                                            'Acilis yok',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      );
                    },
                    error: (error, _) => Center(child: Text(error.toString())),
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AnalysisWorkspace extends StatelessWidget {
  const _AnalysisWorkspace({
    super.key,
    required this.analysisState,
    required this.onOpenAnalysis,
    required this.onAnalyze,
  });

  final AnalysisState analysisState;
  final Future<void> Function() onOpenAnalysis;
  final Future<void> Function() onAnalyze;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _WorkspaceHeader(
          title: 'Analiz masasi',
          subtitle:
              'Oyun, motor ve koçluk panelleri icin ayrilmis calisma alani.',
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Row(
            children: <Widget>[
              Expanded(
                flex: 3,
                child: _PanelCard(
                  title: 'Gecerli pozisyon',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _SummaryLine(
                        label: 'Oyun',
                        value: analysisState.game?.title ?? 'Acik oyun yok',
                      ),
                      _SummaryLine(
                        label: 'Ply',
                        value: '${analysisState.currentPly}',
                      ),
                      _SummaryLine(
                        label: 'Secili hamle',
                        value: analysisState.selectedMove?.san ?? 'Baslangic',
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7F4EC),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0x14000000)),
                          ),
                          child: Text(
                            analysisState.game == null
                                ? 'Bir oyun secildiginde bu alan analiz masasina gecis icin hazir olur.'
                                : 'Tam analiz gorunumu ayri bir masa olarak aciliyor. Burasi secili oyunun sabit masaustu ozetidir.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          FilledButton.icon(
                            onPressed: analysisState.game == null
                                ? null
                                : onOpenAnalysis,
                            icon: const Icon(Icons.open_in_new_rounded),
                            label: const Text('Analiz masasini ac'),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: analysisState.game == null ||
                                    analysisState.isAnalyzing
                                ? null
                                : onAnalyze,
                            icon: const Icon(Icons.psychology_alt_rounded),
                            label: const Text('Tekrar analiz et'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: _PanelCard(
                  title: 'Motor ve notlar',
                  child: analysisState.annotations.isEmpty
                      ? const Center(child: Text('Henuz analiz notu yok.'))
                      : ListView(
                          children: analysisState.annotations
                              .take(8)
                              .map((annotation) {
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title:
                                  Text('${annotation.ply}. ${annotation.san}'),
                              subtitle: Text(
                                annotation.note,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Text('CPL ${annotation.centipawnLoss}'),
                            );
                          }).toList(),
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LibraryWorkspace extends StatelessWidget {
  const _LibraryWorkspace({
    super.key,
    required this.recentGames,
    required this.onOpenGame,
  });

  final AsyncValue<List<StoredGame>> recentGames;
  final Future<void> Function(StoredGame game) onOpenGame;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _WorkspaceHeader(
          title: 'Oyun kutuphanesi',
          subtitle: 'Kayitli oyunlari masaustu liste gorunumuyle yonet.',
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _PanelCard(
            title: 'Kayitli oyunlar',
            child: recentGames.when(
              data: (games) {
                if (games.isEmpty) {
                  return const Center(child: Text('Kayitli oyun bulunmuyor.'));
                }
                return ListView.separated(
                  itemCount: games.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final game = games[index];
                    return ListTile(
                      dense: true,
                      title: Text(game.title),
                      subtitle: Text(
                          game.opening?.displayName ?? 'Acilis bilinmiyor'),
                      trailing: TextButton(
                        onPressed: () => onOpenGame(game),
                        child: const Text('Ac'),
                      ),
                    );
                  },
                );
              },
              error: (error, _) => Center(child: Text(error.toString())),
              loading: () => const Center(child: CircularProgressIndicator()),
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsWorkspace extends StatelessWidget {
  const _SettingsWorkspace({
    super.key,
    required this.stockfishLocation,
  });

  final StockfishLocation stockfishLocation;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _WorkspaceHeader(
          title: 'Ayarlar',
          subtitle: 'Masaustu uygulama ortami ve motor yolu bilgileri.',
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Row(
            children: <Widget>[
              Expanded(
                child: _PanelCard(
                  title: 'Motor konumu',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _SummaryLine(
                        label: 'Durum',
                        value: stockfishLocation.exists ? 'Hazir' : 'Eksik',
                      ),
                      _SummaryLine(
                        label: 'Beklenen yol',
                        value: stockfishLocation.expectedRelativePath,
                      ),
                      _SummaryLine(
                        label: 'Bulunan yol',
                        value: stockfishLocation.resolvedPath ?? '-',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: _PanelCard(
                  title: 'Arayuz notu',
                  child: Text(
                    'Bu surumde ana hedef, web-benzeri uzun sayfayi masaustu benzeri sabit bir calisma alanina cevirmektir.',
                  ),
                ),
              ),
            ],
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: const Color(0xFF5B655F),
              ),
        ),
      ],
    );
  }
}

class _PanelCard extends StatelessWidget {
  const _PanelCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFAF6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x14000000)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 12),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF667085),
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({required this.title, required this.body});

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
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(body),
        ],
      ),
    );
  }
}

class _StatusStrip extends StatelessWidget {
  const _StatusStrip({
    required this.stockfishReady,
    required this.analysisState,
  });

  final bool stockfishReady;
  final AnalysisState analysisState;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFE7ECF4),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      child: Row(
        children: <Widget>[
          Text(
            stockfishReady ? 'Motor hazir' : 'Motor eksik',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(width: 16),
          Text(
            analysisState.game?.title ?? 'Acik oyun yok',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const Spacer(),
          Text(
            analysisState.isAnalyzing ? 'Analiz calisiyor' : 'Hazir',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
