import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

enum _SeverityFilter { all, blunder, mistake, inaccuracy }

class AnalysisPage extends ConsumerStatefulWidget {
  const AnalysisPage({super.key});

  @override
  ConsumerState<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends ConsumerState<AnalysisPage> {
  _SeverityFilter _filter = _SeverityFilter.all;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(analysisProvider);
    final controller = ref.read(analysisProvider.notifier);
    final game = state.game;
    final selectedAnalysis = state.currentPly > 0 && state.currentPly <= state.analyses.length
        ? state.analyses[state.currentPly - 1]
        : state.analyses.isNotEmpty
            ? state.analyses.first
            : null;
    final boardFen = state.currentFen.split(' ').first;
    final filteredAnnotations = switch (_filter) {
      _SeverityFilter.all => state.annotations,
      _SeverityFilter.blunder => state.annotations
          .where((item) => item.severity == AnnotationSeverity.blunder)
          .toList(),
      _SeverityFilter.mistake => state.annotations
          .where((item) => item.severity == AnnotationSeverity.mistake)
          .toList(),
      _SeverityFilter.inaccuracy => state.annotations
          .where((item) => item.severity == AnnotationSeverity.inaccuracy)
          .toList(),
    };
    final topMistakes = [...state.annotations]
      ..sort((a, b) => b.centipawnLoss.compareTo(a.centipawnLoss));
    final severityCounts = <AnnotationSeverity, int>{
      for (final severity in AnnotationSeverity.values)
        severity: state.annotations.where((item) => item.severity == severity).length,
    };
    final phaseCounts = <GamePhase, int>{
      for (final phase in GamePhase.values)
        phase: state.annotations.where((item) => item.phase == phase).length,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(game?.title ?? 'Pozisyon Analizi'),
        actions: <Widget>[
          FilledButton.tonalIcon(
            onPressed: state.isAnalyzing || game == null ? null : controller.analyzeCurrentGame,
            icon: const Icon(Icons.psychology_alt_outlined),
            label: Text(state.isAnalyzing ? 'Analiz ediyor' : 'Oyunu analiz et'),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: state.error != null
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
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 12),
                          Text(state.error!),
                          const SizedBox(height: 16),
                          FilledButton.tonalIcon(
                            onPressed: game == null ? null : controller.analyzeCurrentGame,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Tekrar dene'),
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
                final boardSize = constraints.maxWidth > 1200 ? 520.0 : 420.0;
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Wrap(
                    spacing: 20,
                    runSpacing: 20,
                    children: <Widget>[
                      SizedBox(
                        width: boardSize,
                        child: Column(
                          children: <Widget>[
                            _SectionCard(
                              title: 'OpeningHeader',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: <Widget>[
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              game?.opening?.displayName ?? 'Acilis tespit edilmedi',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleLarge
                                                  ?.copyWith(fontWeight: FontWeight.w700),
                                            ),
                                            Text(game?.opening?.eco ?? 'Offline match'),
                                          ],
                                        ),
                                      ),
                                      _EvalBadge(
                                        label: selectedAnalysis?.primaryLine?.score.label ?? '--',
                                      ),
                                    ],
                                  ),
                                  if (state.summary != null) ...<Widget>[
                                    const SizedBox(height: 12),
                                    Text(state.summary!.summary),
                                  ] else ...<Widget>[
                                    const SizedBox(height: 12),
                                    const Text(
                                      'Bu oyun icin henuz tam analiz kaydi yok. "Oyunu analiz et" ile motor ve koçluk ciktilarini uretebilirsiniz.',
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            _SectionCard(
                              title: 'BoardSection',
                              child: Center(
                                child: Chessboard.fixed(
                                  size: boardSize - 32,
                                  fen: boardFen,
                                  orientation: Side.white,
                                  settings: const ChessboardSettings(
                                    colorScheme: ChessboardColorScheme.brown,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _SectionCard(
                              title: 'VariationList',
                              child: Column(
                                children: (selectedAnalysis?.lines ?? const <EngineLine>[])
                                    .map(
                                      (line) => ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(
                                          '#${line.multiPv} ${line.score.label}',
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                        subtitle: Text(line.principalVariation.join(' ')),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 420,
                        child: Column(
                          children: <Widget>[
                            _SectionCard(
                              title: 'MoveList',
                              child: Column(
                                children: <Widget>[
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: <Widget>[
                                      _FilterChip(
                                        label: 'Tum',
                                        selected: _filter == _SeverityFilter.all,
                                        onTap: () => setState(() => _filter = _SeverityFilter.all),
                                      ),
                                      _FilterChip(
                                        label: 'Blunder',
                                        selected: _filter == _SeverityFilter.blunder,
                                        onTap: () => setState(() => _filter = _SeverityFilter.blunder),
                                      ),
                                      _FilterChip(
                                        label: 'Mistake',
                                        selected: _filter == _SeverityFilter.mistake,
                                        onTap: () => setState(() => _filter = _SeverityFilter.mistake),
                                      ),
                                      _FilterChip(
                                        label: 'Inaccuracy',
                                        selected: _filter == _SeverityFilter.inaccuracy,
                                        onTap: () => setState(() => _filter = _SeverityFilter.inaccuracy),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    height: 220,
                                    child: game == null || game.moves.isEmpty
                                        ? const Center(child: Text('Hamle listesi bulunmuyor.'))
                                        : ListView.builder(
                                            itemCount: _filter == _SeverityFilter.all
                                                ? game.moves.length
                                                : filteredAnnotations.length,
                                            itemBuilder: (context, index) {
                                              final annotation = _filter == _SeverityFilter.all
                                                  ? (index < state.annotations.length
                                                      ? state.annotations[index]
                                                      : null)
                                                  : filteredAnnotations[index];
                                              final move = annotation == null
                                                  ? game.moves[index]
                                                  : game.moves[annotation.ply - 1];
                                              return ListTile(
                                                dense: true,
                                                selected: state.currentPly == move.ply,
                                                leading: Text('${move.ply}.'),
                                                title: Text(move.san),
                                                subtitle: annotation == null
                                                    ? null
                                                    : Text(
                                                        '${annotation.severity.name} • CPL ${annotation.centipawnLoss}',
                                                      ),
                                                onTap: () => controller.jumpToPly(move.ply),
                                              );
                                            },
                                          ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            _SectionCard(
                              title: 'EvalGraph',
                              child: SizedBox(
                                height: 220,
                                child: LineChart(
                                  LineChartData(
                                    titlesData: const FlTitlesData(show: false),
                                    gridData: const FlGridData(show: true),
                                    borderData: FlBorderData(show: false),
                                    lineBarsData: <LineChartBarData>[
                                      LineChartBarData(
                                        color: const Color(0xFF1B4332),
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
                                            FlSpot(
                                              i.toDouble(),
                                              state.annotations[i].evalAfter / 100,
                                            ),
                                        ],
                                      ),
                                    ],
                                    lineTouchData: LineTouchData(
                                      handleBuiltInTouches: true,
                                      touchCallback: (event, response) {
                                        final spots = response?.lineBarSpots;
                                        final spot = spots != null && spots.isNotEmpty ? spots.first : null;
                                        if (spot != null) {
                                          controller.jumpToPly(spot.x.toInt() + 1);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _SectionCard(
                              title: 'EnginePanel',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    selectedAnalysis == null
                                        ? 'Motor ciktisi bekleniyor.'
                                        : 'Depth ${selectedAnalysis.depth} • Best ${selectedAnalysis.bestMove ?? '--'}',
                                  ),
                                  const SizedBox(height: 8),
                                  if (state.isAnalyzing) ...<Widget>[
                                    LinearProgressIndicator(value: state.analysisProgress),
                                    const SizedBox(height: 8),
                                    Text(
                                      state.analysisStepLabel ?? 'Analiz suruyor',
                                      style: Theme.of(context).textTheme.bodyMedium,
                                    ),
                                    if (state.analysisTotalSteps > 0)
                                      Text(
                                        '${state.analysisCurrentStep}/${state.analysisTotalSteps} adim',
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                  ],
                                  const SizedBox(height: 12),
                                  ...state.annotations.take(4).map(
                                        (annotation) => Padding(
                                          padding: const EdgeInsets.only(bottom: 8),
                                          child: Text(
                                            '${annotation.ply}. ${annotation.san}: ${annotation.note}',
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
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Hata Siddeti',
                                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: AnnotationSeverity.values.map((severity) {
                                      return _SummaryPill(
                                        label: severity.name,
                                        value: '${severityCounts[severity] ?? 0}',
                                        color: _severityColor(severity),
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Oyun Fazlari',
                                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: GamePhase.values.map((phase) {
                                      return _SummaryPill(
                                        label: phase.name,
                                        value: '${phaseCounts[phase] ?? 0}',
                                        color: const Color(0xFF1B4332),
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
                                  ? const Text('Analiz sonrasinda kritik hata kartlari burada gorunecek.')
                                  : Column(
                                      children: topMistakes.take(3).map((annotation) {
                                        final tone = _severityColor(annotation.severity);
                                        return InkWell(
                                          borderRadius: BorderRadius.circular(16),
                                          onTap: () => controller.jumpToPly(annotation.ply),
                                          child: Container(
                                            margin: const EdgeInsets.only(bottom: 10),
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: tone.withValues(alpha: 0.10),
                                              borderRadius: BorderRadius.circular(16),
                                              border:
                                                  Border.all(color: tone.withValues(alpha: 0.25)),
                                            ),
                                            child: Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: <Widget>[
                                                Icon(Icons.flag_rounded, color: tone),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: <Widget>[
                                                      Text(
                                                        '${annotation.ply}. ${annotation.san} • ${annotation.severity.name}',
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.w700,
                                                          color: tone,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                      Text('CPL kaybi: ${annotation.centipawnLoss}'),
                                                      const SizedBox(height: 4),
                                                      Text(annotation.note),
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
                              title: 'Koçluk Özeti',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(state.summary?.summary ?? 'Henuz koçluk ozeti yok.'),
                                  const SizedBox(height: 12),
                                  if (state.summary != null)
                                    ...state.summary!.insights.map(
                                      (insight) => Padding(
                                        padding: const EdgeInsets.only(bottom: 10),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              insight.title,
                                              style: const TextStyle(fontWeight: FontWeight.w700),
                                            ),
                                            Text(insight.body),
                                          ],
                                        ),
                                      ),
                                    ),
                                  if (state.summary != null) ...<Widget>[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Sonraki oyun kurallari',
                                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    ...state.summary!.nextGameRules.map(
                                      (rule) => Padding(
                                        padding: const EdgeInsets.only(bottom: 6),
                                        child: Text('• $rule'),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Antrenman odagi',
                                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    ...state.summary!.trainingFocus.map(
                                      (focus) => Padding(
                                        padding: const EdgeInsets.only(bottom: 6),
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
    );
  }
}

Color _severityColor(AnnotationSeverity severity) {
  switch (severity) {
    case AnnotationSeverity.good:
      return const Color(0xFF1B5E20);
    case AnnotationSeverity.inaccuracy:
      return const Color(0xFF9C6644);
    case AnnotationSeverity.mistake:
      return const Color(0xFFB26A00);
    case AnnotationSeverity.blunder:
      return const Color(0xFF9D0208);
  }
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
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          '$label: $value',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            child,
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF1B4332),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
