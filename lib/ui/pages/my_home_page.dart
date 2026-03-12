import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/engine/stockfish_locator.dart';
import 'package:chesscoach/ui/pages/analysis_page.dart';

enum _RecentFilter { all, analyzed, pending }

class MyHomePage extends ConsumerStatefulWidget {
  const MyHomePage({super.key});

  @override
  ConsumerState<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends ConsumerState<MyHomePage> {
  _RecentFilter _recentFilter = _RecentFilter.all;

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(analysisProvider.notifier);
    final analysisState = ref.watch(analysisProvider);
    final recentGames = ref.watch(recentGamesProvider);
    final selectedPeriod = ref.watch(selectedProgressPeriodProvider);
    final progressSnapshot = ref.watch(progressSnapshotProvider);
    final stockfishLocation = StockfishLocator.locate();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFF6E8D3),
              Color(0xFFE7E6D5),
              Color(0xFFD7E3D2),
            ],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: <Widget>[
              Positioned(
                top: -80,
                right: -60,
                child: _BackdropOrb(
                  size: 220,
                  colors: const <Color>[Color(0x66C2D3B5), Color(0x00C2D3B5)],
                ),
              ),
              Positioned(
                top: 110,
                left: -40,
                child: _BackdropOrb(
                  size: 180,
                  colors: const <Color>[Color(0x55EAB98C), Color(0x00EAB98C)],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: ListView(
                      children: <Widget>[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(34),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(36),
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: <Color>[
                                Color(0xFF173227),
                                Color(0xFF214132),
                                Color(0xFF111917),
                              ],
                            ),
                            border: Border.all(color: const Color(0x1FB88A52)),
                            boxShadow: const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x24101614),
                                blurRadius: 40,
                                offset: Offset(0, 24),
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
                                    label: stockfishLocation.exists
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
                                  'ChessCoach, PGN importu, motor analizi ve kocluk katmanini tek bir masa etrafinda birlestirir. Hedef, her oyundan sonra net kararlar, temiz raporlar ve tekrar edilebilir bir gelisim rutini olusturmak.',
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
                                    value: 'Kontrol paneli + kocluk ozeti',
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
                                  'PGN dosyasi sec ve oyunu analiz ekranina tasi.',
                              actionLabel: 'PGN sec',
                              icon: Icons.upload_file_rounded,
                              accent: const Color(0xFF224536),
                              onPressed: () async {
                                await controller.pickAndImportPgn();
                                if (context.mounted &&
                                    ref.read(analysisProvider).game != null) {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const AnalysisPage(),
                                    ),
                                  );
                                }
                              },
                            ),
                            _ActionCard(
                              title: 'Motor testi',
                              subtitle:
                                  'Baslangic pozisyonunda depth 18 hizli analiz calistir.',
                              actionLabel: 'Test et',
                              icon: Icons.memory_rounded,
                              accent: const Color(0xFF86623B),
                              enabled: stockfishLocation.exists,
                              onPressed: () async {
                                await controller.analyzeStartPosition();
                                if (context.mounted) {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const AnalysisPage(),
                                    ),
                                  );
                                }
                              },
                            ),
                            _ActionCard(
                              title: 'Ornek oyun',
                              subtitle:
                                  'Hazir bir PGN yukle ve analiz akisini dosya secmeden dene.',
                              actionLabel: 'Ornek oyunu ac',
                              icon: Icons.sports_esports_rounded,
                              accent: const Color(0xFF8A5A44),
                              onPressed: () async {
                                await controller.loadDemoGame();
                                if (context.mounted &&
                                    ref.read(analysisProvider).game != null) {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const AnalysisPage(),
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
                            color: const Color(0xFFFFF4E5),
                            child: ListTile(
                              leading: const Icon(
                                Icons.error_outline_rounded,
                                color: Color(0xFFB26A00),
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
                              stockfishLocation.exists
                                  ? Icons.memory_rounded
                                  : Icons.warning_amber_rounded,
                              color: stockfishLocation.exists
                                  ? const Color(0xFF1B5E20)
                                  : const Color(0xFFB26A00),
                            ),
                            title: Text(
                              stockfishLocation.exists
                                  ? 'Stockfish dosyasi bulundu'
                                  : 'Stockfish dosyasi eksik',
                            ),
                            subtitle: Text(
                              stockfishLocation.exists
                                  ? 'Bulunan yol: ${stockfishLocation.resolvedPath}'
                                  : 'Aranan goreli yol: ${stockfishLocation.expectedRelativePath}',
                            ),
                            trailing: stockfishLocation.exists
                                ? null
                                : const SizedBox(
                                    width: 280,
                                    child: Text(
                                      'Binary dosyasini bu adla koyup uygulamayi yeniden acin.',
                                      textAlign: TextAlign.right,
                                    ),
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
                                  '3. Kritik anlar ve koçluk kartlarindan calisma plani çıkarın.',
                                ),
                                if (!stockfishLocation.exists) ...<Widget>[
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
                                                      const AnalysisPage(),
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
                                        onPressed: stockfishLocation.exists
                                            ? controller.analyzeCurrentGame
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
                                                  await controller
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
                                                            const AnalysisPage(),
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
                                                  await controller
                                                      .pickAndImportPgn();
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
                                                            const AnalysisPage(),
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
                                          await controller.loadGame(game);
                                          if (context.mounted) {
                                            await Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    const AnalysisPage(),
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
            ],
          ),
        ),
      ),
    );
  }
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
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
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
          color: const Color(0xFFF6F2EA),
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
        color: const Color(0xFFF9F5EE),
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
        color: Colors.white.withValues(alpha: 0.75),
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
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Colors.white.withValues(alpha: 0.96),
                accent.withValues(alpha: 0.08),
              ],
            ),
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
                        color: const Color(0xFF182420),
                      ),
                ),
                const SizedBox(height: 10),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        height: 1.55,
                        color: const Color(0xFF53605A),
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
        color: const Color(0x1FB88A52),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x33F4D7A6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: Color(0xFFF0DAB8),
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
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFFF4EBDD),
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
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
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
                    color: const Color(0xFFD0C2AA),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: const Color(0xFFF9F3E7),
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackdropOrb extends StatelessWidget {
  const _BackdropOrb({required this.size, required this.colors});

  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: colors),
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
        borderRadius: BorderRadius.circular(999),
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
