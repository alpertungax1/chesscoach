import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

class AnalysisPage extends ConsumerWidget {
  const AnalysisPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(analysisProvider);
    final controller = ref.read(analysisProvider.notifier);
    final game = state.game;
    final selectedAnalysis = state.currentPly > 0 && state.currentPly <= state.analyses.length
        ? state.analyses[state.currentPly - 1]
        : state.analyses.isNotEmpty
            ? state.analyses.first
            : null;
    final boardFen = state.currentFen.split(' ').first;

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
          ? Center(child: Text(state.error!))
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
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          game?.opening?.displayName ?? 'Acilis tespit edilmedi',
                                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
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
                              child: SizedBox(
                                height: 260,
                                child: game == null || game.moves.isEmpty
                                    ? const Center(child: Text('Hamle listesi bulunmuyor.'))
                                    : ListView.builder(
                                        itemCount: game.moves.length,
                                        itemBuilder: (context, index) {
                                          final move = game.moves[index];
                                          final annotation = index < state.annotations.length
                                              ? state.annotations[index]
                                              : null;
                                          return ListTile(
                                            dense: true,
                                            selected: state.currentPly == index + 1,
                                            leading: Text('${move.ply}.'),
                                            title: Text(move.san),
                                            subtitle: annotation == null
                                                ? null
                                                : Text(
                                                    '${annotation.severity.name} • CPL ${annotation.centipawnLoss}',
                                                  ),
                                            onTap: () => controller.jumpToPly(index + 1),
                                          );
                                        },
                                      ),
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
                                        spots: <FlSpot>[
                                          for (var i = 0; i < state.annotations.length; i++)
                                            FlSpot(
                                              i.toDouble(),
                                              state.annotations[i].evalAfter / 100,
                                            ),
                                        ],
                                      ),
                                    ],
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
                                  if (state.isAnalyzing) const LinearProgressIndicator(),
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
