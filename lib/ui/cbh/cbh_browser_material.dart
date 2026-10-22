import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/controllers/analysis_controller.dart';
import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/ui/cbh/cbh_browser_outcome.dart';

Future<CbhBrowserOutcome> showMaterialCbhBrowser(BuildContext context) {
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
    final page = session?.page;
    if (session == null || page == null) {
      return const AlertDialog(title: Text('ChessBase'));
    }
    final busy = session.isBusy;
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text('ChessBase: ${page.basename}'),
      content: SizedBox(
        width: 520,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${page.gameCount} oyun. Buyuk veritabanlari tek seferde '
              'kutuphaneye alinmaz. Satira dokununca oyun acilir.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _query,
              enabled: !busy,
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'Oyuncu, turnuva, yer',
              ),
              onSubmitted: (_) => _search(controller),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                SizedBox(
                  width: 88,
                  child: TextField(
                    controller: _eco,
                    enabled: !busy,
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'ECO',
                    ),
                    onSubmitted: (_) => _search(controller),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _result,
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem(value: '', child: Text('Tum sonuclar')),
                      DropdownMenuItem(value: '1-0', child: Text('1-0')),
                      DropdownMenuItem(value: '0-1', child: Text('0-1')),
                      DropdownMenuItem(
                        value: '1/2-1/2',
                        child: Text('1/2-1/2'),
                      ),
                      DropdownMenuItem(value: '*', child: Text('*')),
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
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${page.matchCount} eslesme · ${page.page + 1}/${page.pageCount}'
                    '${session.status == null ? '' : '\n${session.status}'}',
                  ),
                ),
                IconButton(
                  onPressed: busy || page.page <= 0
                      ? null
                      : () => controller.searchCbhBrowser(
                            query: _query.text,
                            eco: _eco.text,
                            result: _result,
                            page: page.page - 1,
                          ),
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  onPressed: busy || page.page + 1 >= page.pageCount
                      ? null
                      : () => controller.searchCbhBrowser(
                            query: _query.text,
                            eco: _eco.text,
                            result: _result,
                            page: page.page + 1,
                          ),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Expanded(
              child: busy
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: page.entries.length,
                      itemBuilder: (context, index) {
                        final entry = page.entries[index];
                        final selected =
                            session.selectedIndexes.contains(entry.index);
                        return CheckboxListTile(
                          dense: true,
                          value: selected,
                          onChanged: busy
                              ? null
                              : (_) => controller
                                  .toggleCbhBrowserSelection(entry.index),
                          title: Text(entry.title),
                          subtitle: Text(
                            '${entry.result}  ${entry.date}  ${entry.eco}  '
                            '${entry.fullMoves} hamle\n${entry.event}',
                          ),
                          secondary: IconButton(
                            tooltip: 'Ac',
                            onPressed: busy
                                ? null
                                : () =>
                                    controller.openCbhBrowserGame(entry.index),
                            icon: const Icon(Icons.open_in_new),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : controller.dismissCbhBrowser,
          child: const Text('Kapat'),
        ),
        TextButton(
          onPressed: busy || session.selectedIndexes.isEmpty
              ? null
              : controller.importSelectedCbhGames,
          child: Text('Secilen (${session.selectedIndexes.length})'),
        ),
        FilledButton(
          onPressed: busy ? null : controller.importMatchingCbhGames,
          child: const Text('Ilk 200'),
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
