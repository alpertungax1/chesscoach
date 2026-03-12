import 'dart:math' as math;

import 'package:dartchess/dartchess.dart' show PieceKind;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/controllers/analysis_controller.dart';
import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/application/state/analysis_state.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/engine/stockfish_locator.dart';
import 'package:chesscoach/ui/board_piece_assets.dart';
import 'package:chesscoach/ui/pages/analysis_page.dart';

enum _WorkspaceSection { dashboard, analysis, library, settings }

class DesktopShellPage extends ConsumerStatefulWidget {
  const DesktopShellPage({super.key});

  @override
  ConsumerState<DesktopShellPage> createState() => _DesktopShellPageState();
}

class _DesktopShellPageState extends ConsumerState<DesktopShellPage> {
  _WorkspaceSection _section = _WorkspaceSection.dashboard;

  AnalysisController get _controller => ref.read(analysisProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final analysisState = ref.watch(analysisProvider);
    final recentGames = ref.watch(recentGamesProvider);
    final progressSnapshot = ref.watch(progressSnapshotProvider);
    final selectedPeriod = ref.watch(selectedProgressPeriodProvider);
    final stockfishLocation = StockfishLocator.locate();

    return Scaffold(
      backgroundColor: const Color(0xFFE5E0D3),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, shellConstraints) {
            final isCompactShell = shellConstraints.maxWidth < 1220;
            final isDenseShell = shellConstraints.maxWidth < 980;
            final isUltraCompactShell = shellConstraints.maxWidth < 820;

            return Padding(
              padding: EdgeInsets.all(isDenseShell ? 10 : 14),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F1E7),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0x22000000)),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 22,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  children: <Widget>[
                    _DesktopMenuBar(
                      selectedSection: _section,
                      onSelectSection: _selectSection,
                      compact: isCompactShell,
                      dense: isUltraCompactShell,
                    ),
                    _CompactToolbar(
                      stockfishReady: stockfishLocation.exists,
                      isAnalyzing: analysisState.isAnalyzing,
                      onPickPgn: _pickPgn,
                      onLoadDemo: _loadDemo,
                      onAnalyze: _analyzeCurrentGame,
                      onAnalyzeStart: _analyzeStartPosition,
                      compact: isCompactShell,
                      dense: isUltraCompactShell,
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          _SideWorkspaceNav(
                            selectedSection: _section,
                            onSelectSection: _selectSection,
                            compact: isCompactShell,
                            dense: isUltraCompactShell,
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.all(isDenseShell ? 12 : 16),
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
                                  _WorkspaceSection.analysis =>
                                    _AnalysisWorkspace(
                                      key: const ValueKey('analysis'),
                                      analysisState: analysisState,
                                      onAnalyze: _analyzeCurrentGame,
                                      onOpenAnalysis: _openAnalysis,
                                    ),
                                  _WorkspaceSection.library =>
                                    _LibraryWorkspace(
                                      key: const ValueKey('library'),
                                      recentGames: recentGames,
                                      onOpenGame: _openStoredGame,
                                    ),
                                  _WorkspaceSection.settings =>
                                    _SettingsWorkspace(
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
            );
          },
        ),
      ),
    );
  }

  void _selectSection(_WorkspaceSection section) {
    setState(() {
      _section = section;
    });
  }

  Future<void> _pickPgn() async {
    await _controller.pickAndImportPgn();
    if (!mounted) return;
    _selectSection(_WorkspaceSection.analysis);
  }

  Future<void> _loadDemo() async {
    await _controller.loadDemoGame();
    if (!mounted) return;
    _selectSection(_WorkspaceSection.analysis);
  }

  Future<void> _analyzeCurrentGame() async {
    await _controller.analyzeCurrentGame();
    if (!mounted) return;
    _selectSection(_WorkspaceSection.analysis);
  }

  Future<void> _analyzeStartPosition() async {
    await _controller.analyzeStartPosition();
    if (!mounted) return;
    _selectSection(_WorkspaceSection.analysis);
  }

  Future<void> _openAnalysis() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AnalysisPage()));
  }

  Future<void> _openStoredGame(StoredGame game) async {
    await _controller.loadGame(game);
    if (!mounted) return;
    _selectSection(_WorkspaceSection.analysis);
  }
}

class _DesktopMenuBar extends StatelessWidget {
  const _DesktopMenuBar({
    required this.selectedSection,
    required this.onSelectSection,
    required this.compact,
    required this.dense,
  });

  final _WorkspaceSection selectedSection;
  final ValueChanged<_WorkspaceSection> onSelectSection;
  final bool compact;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: dense ? 48 : 44,
      padding: EdgeInsets.symmetric(horizontal: dense ? 10 : 12),
      decoration: const BoxDecoration(
        color: Color(0xFFE0E5ED),
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.grid_view_rounded,
            size: dense ? 17 : 18,
            color: const Color(0xFF23343D),
          ),
          SizedBox(width: dense ? 8 : 10),
          if (compact)
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x18000000)),
              ),
              child: PopupMenuButton<_WorkspaceSection>(
                tooltip: 'Bolum sec',
                onSelected: onSelectSection,
                padding: EdgeInsets.symmetric(horizontal: dense ? 6 : 10),
                itemBuilder: (context) =>
                    const <PopupMenuEntry<_WorkspaceSection>>[
                  PopupMenuItem(
                    value: _WorkspaceSection.dashboard,
                    child: Text('Ana masa'),
                  ),
                  PopupMenuItem(
                    value: _WorkspaceSection.analysis,
                    child: Text('Analiz masasi'),
                  ),
                  PopupMenuItem(
                    value: _WorkspaceSection.library,
                    child: Text('Oyun kutuphanesi'),
                  ),
                  PopupMenuItem(
                    value: _WorkspaceSection.settings,
                    child: Text('Ayarlar'),
                  ),
                ],
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (!dense) ...<Widget>[
                      Text(
                        'Bolum',
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: const Color(0xFF23343D),
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    const Icon(Icons.tune_rounded, color: Color(0xFF23343D)),
                  ],
                ),
              ),
            )
          else
            MenuBar(
              style: const MenuStyle(
                padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
                  EdgeInsets.symmetric(horizontal: 2),
                ),
                backgroundColor:
                    WidgetStatePropertyAll<Color>(Color(0xFFE0E5ED)),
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
                      onPressed: () =>
                          onSelectSection(_WorkspaceSection.library),
                      child: const Text('Oyun kutuphanesi'),
                    ),
                    MenuItemButton(
                      onPressed: () =>
                          onSelectSection(_WorkspaceSection.settings),
                      child: const Text('Ayarlar'),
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
                      child: const Text('Durum paneli'),
                    ),
                  ],
                  child: const Text('Calisma'),
                ),
                const SubmenuButton(
                  menuChildren: <Widget>[
                    MenuItemButton(child: Text('Kompakt masaustu gorunumu')),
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
          if (compact && !dense) ...<Widget>[
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                _sectionTitle(selectedSection),
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF425156),
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ],
          const Spacer(),
          Text(
            dense
                ? _sectionShortTitle(selectedSection)
                : _sectionTitle(selectedSection),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }

  String _sectionTitle(_WorkspaceSection section) {
    return switch (section) {
      _WorkspaceSection.dashboard => 'Ana masa',
      _WorkspaceSection.analysis => 'Analiz',
      _WorkspaceSection.library => 'Oyunlar',
      _WorkspaceSection.settings => 'Ayarlar',
    };
  }

  String _sectionShortTitle(_WorkspaceSection section) {
    return switch (section) {
      _WorkspaceSection.dashboard => 'Masa',
      _WorkspaceSection.analysis => 'Analiz',
      _WorkspaceSection.library => 'Oyunlar',
      _WorkspaceSection.settings => 'Ayar',
    };
  }
}

class _CompactToolbar extends StatelessWidget {
  const _CompactToolbar({
    required this.stockfishReady,
    required this.isAnalyzing,
    required this.onPickPgn,
    required this.onLoadDemo,
    required this.onAnalyze,
    required this.onAnalyzeStart,
    required this.compact,
    required this.dense,
  });

  final bool stockfishReady;
  final bool isAnalyzing;
  final Future<void> Function() onPickPgn;
  final Future<void> Function() onLoadDemo;
  final Future<void> Function() onAnalyze;
  final Future<void> Function() onAnalyzeStart;
  final bool compact;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final toolbarChildren = _buildToolbarChildren(dense);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        dense ? 10 : 12,
        dense ? 8 : 10,
        dense ? 10 : 12,
        dense ? 10 : 12,
      ),
      color: const Color(0xFFF7F9FC),
      child: compact
          ? ScrollConfiguration(
              behavior: const MaterialScrollBehavior().copyWith(
                scrollbars: true,
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: toolbarChildren,
                ),
              ),
            )
          : Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: toolbarChildren,
            ),
    );
  }

  List<Widget> _buildToolbarChildren(bool dense) {
    return <Widget>[
      _ToolbarButton(
        icon: Icons.folder_open_rounded,
        label: 'PGN ac',
        onPressed: onPickPgn,
        dense: dense,
      ),
      SizedBox(width: dense ? 8 : 10),
      _ToolbarButton(
        icon: Icons.sports_esports_rounded,
        label: 'Demo',
        onPressed: onLoadDemo,
        dense: dense,
      ),
      SizedBox(width: dense ? 8 : 10),
      _ToolbarButton(
        icon: Icons.psychology_alt_rounded,
        label: isAnalyzing ? 'Calisiyor' : 'Analiz et',
        onPressed: isAnalyzing ? null : onAnalyze,
        emphasized: true,
        dense: dense,
      ),
      SizedBox(width: dense ? 8 : 10),
      _ToolbarButton(
        icon: Icons.memory_rounded,
        label: 'Motor testi',
        onPressed: stockfishReady ? onAnalyzeStart : null,
        dense: dense,
      ),
      SizedBox(width: dense ? 8 : 10),
      _ToolbarStatusPill(
        label: stockfishReady ? 'Stockfish hazir' : 'Stockfish eksik',
        color:
            stockfishReady ? const Color(0xFF2E6A4B) : const Color(0xFF8E6A2C),
        dense: dense,
      ),
      SizedBox(width: dense ? 8 : 10),
      _ToolbarStatusPill(
        label: isAnalyzing ? 'Analiz aktif' : 'Beklemede',
        color: isAnalyzing ? const Color(0xFF8E4020) : const Color(0xFF5A6676),
        dense: dense,
      ),
    ];
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.dense,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final Future<void> Function()? onPressed;
  final bool dense;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final foreground = enabled
        ? emphasized
            ? Colors.white
            : const Color(0xFF20363A)
        : const Color(0xFF93A0AF);
    final background = enabled
        ? emphasized
            ? const Color(0xFF213D33)
            : Colors.white
        : const Color(0xFFF0F3F7);

    return OutlinedButton.icon(
      onPressed: enabled ? () => onPressed!.call() : null,
      icon: Icon(icon, size: 16),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: dense ? 12 : 14,
          vertical: dense ? 10 : 12,
        ),
        backgroundColor: background,
        foregroundColor: foreground,
        side: BorderSide(
          color: emphasized ? const Color(0xFF213D33) : const Color(0x22000000),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: dense ? 13 : 14,
        ),
      ),
      label: Text(label),
    );
  }
}

class _ToolbarStatusPill extends StatelessWidget {
  const _ToolbarStatusPill({
    required this.label,
    required this.color,
    required this.dense,
  });

  final String label;
  final Color color;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: dense ? 10 : 12,
          vertical: dense ? 9 : 11,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: dense ? 12 : null,
              ),
        ),
      ),
    );
  }
}

class _SideWorkspaceNav extends StatelessWidget {
  const _SideWorkspaceNav({
    required this.selectedSection,
    required this.onSelectSection,
    required this.compact,
    required this.dense,
  });

  final _WorkspaceSection selectedSection;
  final ValueChanged<_WorkspaceSection> onSelectSection;
  final bool compact;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: dense ? 60 : (compact ? 68 : 88),
      color: const Color(0xFFF0F3F7),
      child: Column(
        children: <Widget>[
          SizedBox(height: dense ? 10 : 14),
          _NavButton(
            icon: Icons.dashboard_rounded,
            label: 'Masa',
            selected: selectedSection == _WorkspaceSection.dashboard,
            onTap: () => onSelectSection(_WorkspaceSection.dashboard),
            compact: compact,
            dense: dense,
          ),
          _NavButton(
            icon: Icons.psychology_alt_rounded,
            label: 'Analiz',
            selected: selectedSection == _WorkspaceSection.analysis,
            onTap: () => onSelectSection(_WorkspaceSection.analysis),
            compact: compact,
            dense: dense,
          ),
          _NavButton(
            icon: Icons.collections_bookmark_rounded,
            label: 'Oyunlar',
            selected: selectedSection == _WorkspaceSection.library,
            onTap: () => onSelectSection(_WorkspaceSection.library),
            compact: compact,
            dense: dense,
          ),
          _NavButton(
            icon: Icons.settings_rounded,
            label: 'Ayar',
            selected: selectedSection == _WorkspaceSection.settings,
            onTap: () => onSelectSection(_WorkspaceSection.settings),
            compact: compact,
            dense: dense,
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
    required this.compact,
    required this.dense,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      waitDuration: const Duration(milliseconds: 350),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: dense ? 6 : 10,
          vertical: dense ? 3 : 4,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding:
                EdgeInsets.symmetric(vertical: dense ? 8 : (compact ? 10 : 12)),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF183226) : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: <Widget>[
                Icon(
                  icon,
                  size: dense ? 22 : 24,
                  color: selected ? Colors.white : const Color(0xFF425156),
                ),
                if (!compact) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color:
                              selected ? Colors.white : const Color(0xFF425156),
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ],
            ),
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
          subtitle: 'Klasik masaustu duzeniyle sabit paneller ve hizli erisim.',
        ),
        const SizedBox(height: 14),
        Expanded(
          child: Row(
            children: <Widget>[
              Expanded(
                flex: 5,
                child: Column(
                  children: <Widget>[
                    Expanded(
                      flex: 4,
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: _PanelCard(
                              title: 'Durum ozeti',
                              child: ListView(
                                physics: const ClampingScrollPhysics(),
                                children: <Widget>[
                                  _SummaryLine(
                                    label: 'Motor',
                                    value: stockfishReady ? 'Hazir' : 'Eksik',
                                  ),
                                  _SummaryLine(
                                    label: 'Analiz',
                                    value: analysisState.isAnalyzing
                                        ? 'Calisiyor'
                                        : 'Beklemede',
                                  ),
                                  _SummaryLine(
                                    label: 'Gecerli oyun',
                                    value: analysisState.game?.title ?? '-',
                                  ),
                                  _SummaryLine(
                                    label: 'Ply',
                                    value: '${analysisState.currentPly}',
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton.icon(
                                      onPressed: onOpenAnalysis,
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.open_in_new_rounded,
                                      ),
                                      label: const Text(
                                        'Analizi ac',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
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
                                        'Henuz ilerleme verisi yok. Ilk analizden sonra bu panel dolacak.',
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
                                            .bodyLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              height: 1.35,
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
                                        value: snapshot.averageCentipawnLoss
                                            .toStringAsFixed(0),
                                      ),
                                      _SummaryLine(
                                        label: 'Blunder',
                                        value:
                                            '%${snapshot.blunderRate.toStringAsFixed(1)}',
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: ProgressPeriod.values
                                            .map(
                                              (period) => ChoiceChip(
                                                label: Text(period.label),
                                                selected:
                                                    selectedPeriod == period,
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
                      flex: 3,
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
                                        'PGN ac ya da demo yukle komutu ile oyunu iceri al.',
                                  ),
                                  _NoteRow(
                                    title: '2. Analiz',
                                    body:
                                        'Analiz sekmesinde motor satirlari ve not panellerini ayni shell icinde incele.',
                                  ),
                                  _NoteRow(
                                    title: '3. Tekrar',
                                    body:
                                        'Oyunlar panelinden son calismalari acip hizli tekrar yap.',
                                  ),
                                ],
                              ),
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
                flex: 3,
                child: _PanelCard(
                  title: 'Son oyunlar',
                  child: recentGames.when(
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
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0x16000000),
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  analyzed
                                      ? Icons.check_circle_rounded
                                      : Icons.schedule_rounded,
                                  color: analyzed
                                      ? const Color(0xFF2E6A4B)
                                      : const Color(0xFF8E6A2C),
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
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        game.opening?.displayName ??
                                            'Acilis tespit edilmedi',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: const Color(0xFF61706A),
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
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
    required this.onAnalyze,
    required this.onOpenAnalysis,
  });

  final AnalysisState analysisState;
  final Future<void> Function() onAnalyze;
  final Future<void> Function() onOpenAnalysis;

  @override
  Widget build(BuildContext context) {
    final annotations = analysisState.annotations.take(10).toList();
    final topNotes = analysisState.summary?.trainingFocus ?? const <String>[];
    final boardFen = analysisState.currentFen.split(' ').first;
    final quickStats = <({String label, String value})>[
      (
        label: 'Oyun',
        value: analysisState.game?.title ?? 'Acik oyun yok',
      ),
      (
        label: 'Secili hamle',
        value: analysisState.selectedMove?.san ?? 'Baslangic pozisyonu',
      ),
      (
        label: 'Ply',
        value: '${analysisState.currentPly}',
      ),
      (
        label: 'Durum',
        value: analysisState.isAnalyzing ? 'Analiz calisiyor' : 'Hazir',
      ),
    ];

    return DefaultTabController(
      length: 3,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 1180;
          final isMedium = constraints.maxWidth >= 860;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const _WorkspaceHeader(
                title: 'Analiz masasi',
                subtitle:
                    'Oyun ozeti, motor notlari ve sonraki adimlar tek kabukta.',
              ),
              const SizedBox(height: 14),
              Expanded(
                child: isWide
                    ? Row(
                        children: <Widget>[
                          Expanded(
                            flex: 6,
                            child: _buildPositionPanel(
                              context,
                              boardFen: boardFen,
                              quickStats: quickStats,
                              topNotes: topNotes,
                              previewMaxSize: 460,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 4,
                            child: _buildWorkspaceTabs(
                              context,
                              annotations: annotations,
                              topNotes: topNotes,
                            ),
                          ),
                        ],
                      )
                    : isMedium
                        ? Column(
                            children: <Widget>[
                              Expanded(
                                flex: 6,
                                child: _buildPositionPanel(
                                  context,
                                  boardFen: boardFen,
                                  quickStats: quickStats,
                                  topNotes: topNotes,
                                  previewMaxSize: 400,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Expanded(
                                flex: 5,
                                child: _buildWorkspaceTabs(
                                  context,
                                  annotations: annotations,
                                  topNotes: topNotes,
                                ),
                              ),
                            ],
                          )
                        : SingleChildScrollView(
                            child: Column(
                              children: <Widget>[
                                SizedBox(
                                  height: 760,
                                  child: _buildPositionPanel(
                                    context,
                                    boardFen: boardFen,
                                    quickStats: quickStats,
                                    topNotes: topNotes,
                                    previewMaxSize: 360,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 520,
                                  child: _buildWorkspaceTabs(
                                    context,
                                    annotations: annotations,
                                    topNotes: topNotes,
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
    required String boardFen,
    required List<({String label, String value})> quickStats,
    required List<String> topNotes,
    required double previewMaxSize,
  }) {
    return _PanelCard(
      title: 'Gecerli pozisyon',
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
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: _WorkspaceBoardPreview(
                            size: boardSize,
                            fen: boardFen,
                          ),
                        ),
                      );
                    },
                  ),
                  ...quickStats.map(
                    (item) => _SummaryLine(
                      label: item.label,
                      value: item.value,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F4EC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0x16000000),
                      ),
                    ),
                    child: Text(
                      analysisState.summary?.summary ??
                          'Bir oyun secildiginde analiz ozeti ve koçluk notlari burada sabit panel olarak gorunecek.',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(height: 1.45),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Hizli bakis',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: <Widget>[
                      _DesktopInsightPill(
                        label: 'Not',
                        value:
                            '${analysisState.annotations.length} motor kaydi',
                      ),
                      _DesktopInsightPill(
                        label: 'Odak',
                        value: topNotes.isEmpty
                            ? 'Hazirlaniyor'
                            : '${topNotes.length} madde',
                      ),
                      _DesktopInsightPill(
                        label: 'Detay',
                        value: analysisState.game == null
                            ? 'Oyun bekleniyor'
                            : 'Tam ekran analiz hazir',
                      ),
                    ],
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
              FilledButton.icon(
                onPressed: onOpenAnalysis,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Analizi ac'),
              ),
              OutlinedButton.icon(
                onPressed:
                    analysisState.game == null || analysisState.isAnalyzing
                        ? null
                        : onAnalyze,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                icon: const Icon(Icons.psychology_alt_rounded),
                label: const Text('Tekrar analiz'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWorkspaceTabs(
    BuildContext context, {
    required List<MoveAnnotation> annotations,
    required List<String> topNotes,
  }) {
    return _PanelCard(
      title: 'Calisma paneli',
      child: Column(
        children: <Widget>[
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF1EEE6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x16000000)),
            ),
            child: const TabBar(
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Color(0xFF173328),
              unselectedLabelColor: Color(0xFF667085),
              tabs: <Widget>[
                Tab(text: 'Notlar'),
                Tab(text: 'Odak'),
                Tab(text: 'Akis'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                annotations.isEmpty
                    ? const Center(
                        child: Text('Henuz analiz notu yok.'),
                      )
                    : ListView.separated(
                        physics: const ClampingScrollPhysics(),
                        itemCount: annotations.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final annotation = annotations[index];
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0x16000000),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '${annotation.ply}. ${annotation.san}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  annotation.note,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'CPL ${annotation.centipawnLoss}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: const Color(0xFF61706A),
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                topNotes.isEmpty
                    ? const Center(
                        child: Text(
                          'Analiz sonrasi odak maddeleri burada listelenecek.',
                        ),
                      )
                    : ListView.separated(
                        physics: const ClampingScrollPhysics(),
                        itemCount: topNotes.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF7F4EC),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0x16000000),
                              ),
                            ),
                            child: Text(topNotes[index]),
                          );
                        },
                      ),
                ListView(
                  physics: const ClampingScrollPhysics(),
                  children: <Widget>[
                    const _NoteRow(
                      title: '1. Oyunu ac',
                      body:
                          'PGN veya demo oyun yukledikten sonra detay analiz ekranina gec.',
                    ),
                    const _NoteRow(
                      title: '2. Detay analizi kullan',
                      body:
                          'Buyuk tahta, varyantlar ve koçluk kartlari icin "Analizi ac" eylemini kullan.',
                    ),
                    _NoteRow(
                      title: '3. Tekrar analiz',
                      body: analysisState.game == null
                          ? 'Yeni bir oyun secildiginde bu aksiyon aktif olur.'
                          : 'Motor ciktilarini guncelleyip notlari yeniden uretir.',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF1EEE6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x16000000)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Text(
          '$label: $value',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: const Color(0xFF29443A),
                fontWeight: FontWeight.w800,
              ),
        ),
      ),
    );
  }
}

class _WorkspaceBoardPreview extends StatelessWidget {
  const _WorkspaceBoardPreview({
    required this.size,
    required this.fen,
  });

  final double size;
  final String fen;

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
                  left: boardPadding + (file * squareSize),
                  top: boardPadding + (rank * squareSize),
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
                left: boardPadding + (piece.file * squareSize),
                top: boardPadding + (piece.rank * squareSize),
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
                  String.fromCharCode(97 + file),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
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
                  '${8 - rank}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: const Color(0xFFF7EEE0),
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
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
          subtitle: 'Kayitli oyunlari sabit liste paneliyle yonet.',
        ),
        const SizedBox(height: 14),
        Expanded(
          child: _PanelCard(
            title: 'Kayitli oyunlar',
            child: recentGames.when(
              data: (games) {
                if (games.isEmpty) {
                  return const Center(child: Text('Kayitli oyun bulunmuyor.'));
                }
                return ListView.separated(
                  physics: const ClampingScrollPhysics(),
                  itemCount: games.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final game = games[index];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        game.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        game.opening?.displayName ?? 'Acilis bilinmiyor',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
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
          subtitle: 'Motor yolu ve masaustu arayuz notlari.',
        ),
        const SizedBox(height: 14),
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
                    'Bu surumde ana hedef, web sayfasi hissini azaltip klasik Windows uygulamasi gibi sabit bir calisma masasi sunmaktir.',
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
                color: const Color(0xFF5C6763),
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

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFAF7),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x16000000)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 14),
          Expanded(child: child),
        ],
      ),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 120,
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
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
        ],
      ),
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
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF4E5956),
                ),
          ),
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
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: const BoxDecoration(
        color: Color(0xFFE3E9F1),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      child: Row(
        children: <Widget>[
          Text(
            stockfishReady ? 'Motor hazir' : 'Motor eksik',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              analysisState.game?.title ?? 'Acik oyun yok',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          const SizedBox(width: 16),
          Text(
            analysisState.isAnalyzing ? 'Analiz calisiyor' : 'Hazir',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }
}
