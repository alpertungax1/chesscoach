import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/controllers/analysis_controller.dart';
import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/data/chessbase/cb_database.dart';
import 'package:chesscoach/ui/cbh/cbh_browser_outcome.dart';

Future<CbhBrowserOutcome> showFluentCbhBrowser(BuildContext context) {
  return showDialog<CbhBrowserOutcome>(
    context: context,
    builder: (context) => const _CbhBrowserDialog(),
  ).then((value) => value ?? CbhBrowserOutcome.dismissed);
}

class _CbhBrowserDialog extends ConsumerStatefulWidget {
  const _CbhBrowserDialog();

  @override
  ConsumerState<_CbhBrowserDialog> createState() => _CbhBrowserDialogState();
}

class _CbhBrowserDialogState extends ConsumerState<_CbhBrowserDialog> {
  late final TextEditingController _query;
  late final TextEditingController _eco;
  String _result = '';

  @override
  void initState() {
    super.initState();
    final page = ref.read(analysisProvider).cbhBrowser?.page;
    _query = TextEditingController(text: page?.query ?? '');
    _eco = TextEditingController(text: page?.eco ?? '');
    _result = page?.result ?? '';
  }

  @override
  void dispose() {
    _query.dispose();
    _eco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(analysisProvider, (previous, next) {
      if (previous?.cbhBrowser != null && next.cbhBrowser == null) {
        final message = next.importMessage ?? '';
        final outcome = message.contains('acildi ve')
            ? CbhBrowserOutcome.opened
            : message.contains('kutuphaneye')
                ? CbhBrowserOutcome.imported
                : CbhBrowserOutcome.dismissed;
        Navigator.of(context).pop(outcome);
      }
    });

    final session = ref.watch(analysisProvider).cbhBrowser;
    final controller = ref.read(analysisProvider.notifier);
    if (session == null) {
      return const ContentDialog(
        title: Text('ChessBase'),
        content: Text('Tarayici kapatildi.'),
      );
    }
    final page = session.page;
    final busy = session.isBusy;

    return ContentDialog(
      constraints: const BoxConstraints(maxWidth: 760, maxHeight: 640),
      title: Text('ChessBase: ${page.basename}'),
      content: SizedBox(
        width: 720,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${page.gameCount} oyun, ${page.playerCount} oyuncu, '
              '${page.tournamentCount} turnuva. '
              'Buyuk veritabanlari tek seferde kutuphaneye alinmaz.',
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextBox(
                    controller: _query,
                    placeholder: 'Oyuncu, turnuva, yer',
                    enabled: !busy,
                    onSubmitted: (_) => _search(controller),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 90,
                  child: TextBox(
                    controller: _eco,
                    placeholder: 'ECO',
                    enabled: !busy,
                    onSubmitted: (_) => _search(controller),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 130,
                  child: ComboBox<String>(
                    value: _result,
                    isExpanded: true,
                    items: const <ComboBoxItem<String>>[
                      ComboBoxItem(value: '', child: Text('Sonuc')),
                      ComboBoxItem(value: '1-0', child: Text('1-0')),
                      ComboBoxItem(value: '0-1', child: Text('0-1')),
                      ComboBoxItem(
                        value: '1/2-1/2',
                        child: Text('1/2-1/2'),
                      ),
                      ComboBoxItem(value: '*', child: Text('*')),
                    ],
                    onChanged: busy
                        ? null
                        : (value) {
                            setState(() => _result = value ?? '');
                            _search(controller);
                          },
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: busy ? null : () => _search(controller),
                  child: const Text('Ara'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${page.matchCount} eslesme · sayfa ${page.page + 1}/${page.pageCount}'
                    '${session.status == null ? '' : ' · ${session.status}'}',
                  ),
                ),
                IconButton(
                  icon: const Icon(FluentIcons.chevron_left),
                  onPressed: busy || page.page <= 0
                      ? null
                      : () => controller.searchCbhBrowser(
                            query: _query.text,
                            eco: _eco.text,
                            result: _result,
                            page: page.page - 1,
                          ),
                ),
                IconButton(
                  icon: const Icon(FluentIcons.chevron_right),
                  onPressed: busy || page.page + 1 >= page.pageCount
                      ? null
                      : () => controller.searchCbhBrowser(
                            query: _query.text,
                            eco: _eco.text,
                            result: _result,
                            page: page.page + 1,
                          ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: busy
                  ? const Center(child: ProgressRing())
                  : ListView.separated(
                      itemCount: page.entries.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 4),
                      itemBuilder: (context, index) {
                        final entry = page.entries[index];
                        final selected =
                            session.selectedIndexes.contains(entry.index);
                        return _GameTile(
                          entry: entry,
                          selected: selected,
                          onToggle: () => controller
                              .toggleCbhBrowserSelection(entry.index),
                          onOpen: () =>
                              controller.openCbhBrowserGame(entry.index),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        Button(
          onPressed: busy ? null : controller.dismissCbhBrowser,
          child: const Text('Kapat'),
        ),
        Button(
          onPressed: busy || session.selectedIndexes.isEmpty
              ? null
              : controller.importSelectedCbhGames,
          child: Text('Secilenleri al (${session.selectedIndexes.length})'),
        ),
        FilledButton(
          onPressed: busy ? null : controller.importMatchingCbhGames,
          child: const Text('Ilk 200 eslesen'),
        ),
      ],
    );
  }

  void _search(AnalysisController controller) {
    controller.searchCbhBrowser(
      query: _query.text,
      eco: _eco.text,
      result: _result,
      page: 0,
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.entry,
    required this.selected,
    required this.onToggle,
    required this.onOpen,
  });

  final CbCatalogEntry entry;
  final bool selected;
  final VoidCallback onToggle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final elo = entry.whiteElo == 0 && entry.blackElo == 0
        ? ''
        : '  ${entry.whiteElo}/${entry.blackElo}';
    final variations =
        entry.variationCount == 0 ? '' : '  ${entry.variationCount} varyant';
    return ListTile(
      leading: Checkbox(checked: selected, onChanged: (_) => onToggle()),
      title: Text(entry.title),
      subtitle: Text(
        '${entry.result}  ${entry.date}  ${entry.eco}  '
        '${entry.fullMoves} hamle$elo$variations\n'
        '${entry.event} · ${entry.site}',
      ),
      onPressed: onOpen,
    );
  }
}
