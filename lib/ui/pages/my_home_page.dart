import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/engine/stockfish_locator.dart';
import 'package:chesscoach/ui/pages/analysis_page.dart';

class MyHomePage extends ConsumerWidget {
  const MyHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(analysisProvider.notifier);
    final analysisState = ref.watch(analysisProvider);
    final recentGames = ref.watch(recentGamesProvider);
    final stockfishLocation = StockfishLocator.locate();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFFF4DFC8), Color(0xFFDDE5D0)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'ChessCoach',
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF1B4332),
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Offline satranc koçu. PGN yukle, analiz et, tekrar eden karar kayiplarini gor.',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: <Widget>[
                    _ActionCard(
                      title: 'Yeni analiz',
                      subtitle: 'PGN dosyasi sec ve oyunu analiz ekranina tasi.',
                      actionLabel: 'PGN sec',
                      onPressed: () async {
                        await controller.pickAndImportPgn();
                        if (context.mounted && ref.read(analysisProvider).game != null) {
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
                      subtitle: 'Baslangic pozisyonunda depth 18 hizli analiz calistir.',
                      actionLabel: 'Test et',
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
                      title: 'Demo oyun',
                      subtitle: 'Hazir bir PGN yukle ve analiz akisini dosya secmeden dene.',
                      actionLabel: 'Demo ac',
                      onPressed: () async {
                        await controller.loadDemoGame();
                        if (context.mounted && ref.read(analysisProvider).game != null) {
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
                          ? 'Stockfish binary bulundu'
                          : 'Stockfish binary eksik',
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
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 10),
                        const Text('1. `Demo oyun` ile akisi hemen test et.'),
                        const Text('2. Kendi PGN dosyanizi yukleyip analizi baslatin.'),
                        const Text('3. Kritik anlar ve koçluk kartlarindan calisma plani çıkarın.'),
                        if (!stockfishLocation.exists) ...<Widget>[
                          const SizedBox(height: 12),
                          const Text(
                            'Not: Motor testi ve tam analiz icin Stockfish binary yolunun dogru olmasi gerekir.',
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (analysisState.isAnalyzing || analysisState.isLoading || analysisState.game != null)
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
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              analysisState.game?.title ?? 'Hazirlanan analiz',
                            ),
                            if (analysisState.isAnalyzing) ...<Widget>[
                              const SizedBox(height: 10),
                              LinearProgressIndicator(value: analysisState.analysisProgress),
                              const SizedBox(height: 8),
                              Text(analysisState.analysisStepLabel ?? 'Analiz suruyor'),
                            ] else if (analysisState.isLoading) ...<Widget>[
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
                                          builder: (_) => const AnalysisPage(),
                                        ),
                                      );
                                    },
                              icon: const Icon(Icons.open_in_new_rounded),
                              label: const Text('Analize don'),
                            ),
                            if (analysisState.game != null &&
                                !analysisState.isAnalyzing &&
                                analysisState.summary == null) ...<Widget>[
                              const SizedBox(height: 8),
                              FilledButton.icon(
                                onPressed: stockfishLocation.exists
                                    ? controller.analyzeCurrentGame
                                    : null,
                                icon: const Icon(Icons.psychology_alt_outlined),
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
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: recentGames.when(
                    data: (games) {
                      final analyzedGames = games.where((game) => game.summary != null).length;
                      final openingCount =
                          games.where((game) => game.opening != null).map((game) => game.opening!.eco).toSet().length;

                      if (games.isEmpty) {
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      'Henuz kayitli analiz yok',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 10),
                                    const Text(
                                      'Ilk oyunuzu eklemek icin demo akisini deneyin veya kendi PGN dosyanizi secin.',
                                    ),
                                    const SizedBox(height: 16),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 10,
                                      children: <Widget>[
                                        FilledButton.tonalIcon(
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
                                          icon: const Icon(Icons.play_circle_outline_rounded),
                                          label: const Text('Demo oyunu ac'),
                                        ),
                                        OutlinedButton.icon(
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
                                          icon: const Icon(Icons.upload_file_outlined),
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
                              child: Wrap(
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
                            ),
                          ),
                          const SizedBox(height: 12),
                          Expanded(
                            child: ListView.separated(
                              itemCount: games.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final game = games[index];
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
                                            builder: (_) => const AnalysisPage(),
                                          ),
                                        );
                                      }
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Row(
                                            children: <Widget>[
                                              Expanded(
                                                child: Text(
                                                  game.title,
                                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                                        fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              _MetricPill(
                                                label: analyzed ? 'Durum' : 'Bekliyor',
                                                value: analyzed ? 'Analiz hazir' : 'Sadece PGN',
                                                tone: analyzed
                                                    ? const Color(0xFF1B5E20)
                                                    : const Color(0xFFB26A00),
                                              ),
                                              const SizedBox(width: 8),
                                              const Icon(Icons.arrow_forward_rounded),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            [
                                              if (game.opening != null) game.opening!.displayName,
                                              if (game.result != null) 'Sonuc: ${game.result}',
                                            ].join(' • '),
                                          ),
                                          if (game.createdAt != null) ...<Widget>[
                                            const SizedBox(height: 6),
                                            Text(
                                              _formatTimestamp(game.createdAt!),
                                              style: Theme.of(context).textTheme.bodySmall,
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
                                                  value: '${summary.insights.length}',
                                                  tone: const Color(0xFF1B4332),
                                                ),
                                                _MetricPill(
                                                  label: 'Kural',
                                                  value: '${summary.nextGameRules.length}',
                                                  tone: const Color(0xFF9C6644),
                                                ),
                                                _MetricPill(
                                                  label: 'Odak',
                                                  value: '${summary.trainingFocus.length}',
                                                  tone: const Color(0xFF5F0F40),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            Text(
                                              summary.summary,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              summary.confidenceNote,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context).textTheme.bodySmall,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                    error: (error, _) => Center(child: Text(error.toString())),
                    loading: () => const Center(child: CircularProgressIndicator()),
                  ),
                ),
              ],
            ),
          ),
        ),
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

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onPressed,
    this.enabled = true,
  });

  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 320,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Text(subtitle),
              const SizedBox(height: 20),
              FilledButton.tonal(
                onPressed: enabled ? onPressed : null,
                child: Text(actionLabel),
              ),
            ],
          ),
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          '$label: $value',
          style: TextStyle(
            color: tone,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
