import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/ui/board_piece_assets.dart';

class MobileAnalysisPage extends ConsumerWidget {
  const MobileAnalysisPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(analysisProvider);
    final controller = ref.read(analysisProvider.notifier);
    final game = state.game;
    final selectedAnalysis =
        state.currentPly > 0 && state.currentPly <= state.analyses.length
            ? state.analyses[state.currentPly - 1]
            : state.analyses.isNotEmpty
                ? state.analyses.first
                : null;
    final topMistakes = [...state.annotations]
      ..sort((a, b) => b.centipawnLoss.compareTo(a.centipawnLoss));
    final hasSummary = state.summary != null;
    final openingLabel =
        game?.opening?.localizedDisplayName ?? 'Acilis henuz tespit edilmedi';
    final ecoLabel = game?.opening?.eco ?? 'Yerel analiz akisi';
    final primaryLine = selectedAnalysis?.primaryLine;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: const Color(0xFFF9F3E7),
        title: Text(game?.localizedTitle ?? 'Mobil analiz'),
        actions: <Widget>[
          IconButton(
            tooltip: 'FEN kopyala',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: state.currentFen));
            },
            icon: const Icon(Icons.grid_view_rounded),
          ),
          IconButton(
            tooltip: 'PGN kopyala',
            onPressed: game == null
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: game.pgn));
                  },
            icon: const Icon(Icons.content_copy_rounded),
          ),
          IconButton(
            tooltip: state.isAnalyzing ? 'Analizi durdur' : 'Oyunu analiz et',
            onPressed: state.isAnalyzing
                ? controller.stopActiveAnalysis
                : game == null
                    ? null
                    : controller.analyzeCurrentGame,
            icon: Icon(
              state.isAnalyzing
                  ? Icons.stop_circle_outlined
                  : Icons.psychology_alt_outlined,
            ),
          ),
        ],
      ),
      backgroundColor: const Color(0xFFF5F7F4),
      body: SafeArea(
        child: state.error != null
            ? _ErrorBody(message: state.error!)
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        color: const Color(0xFF0F172A),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x260F172A),
                            blurRadius: 32,
                            offset: Offset(0, 16),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              const _HeroBadge(label: 'Analiz masasi'),
                              _HeroBadge(
                                label: state.isAnalyzing
                                    ? 'Canli analiz'
                                    : 'Hazir inceleme',
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Text(
                            game?.localizedTitle ?? 'Mobil analiz',
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  color: const Color(0xFFF9F3E7),
                                  fontWeight: FontWeight.w900,
                                  height: 1.02,
                                  letterSpacing: -1.1,
                                ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            hasSummary
                                ? state.summary!.summary
                                : 'Bu oyun icin henuz tam analiz uretilmedi. Motor ve koc katmanini calistirip kritik karar anlarini toplayabilirsiniz.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: const Color(0xFFD9D3C6),
                                  height: 1.55,
                                ),
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: <Widget>[
                              _HeroMetric(
                                label: 'Acilis',
                                value: openingLabel,
                              ),
                              _HeroMetric(
                                label: 'Kod',
                                value: ecoLabel,
                              ),
                              _HeroMetric(
                                label: 'En iyi cizgi',
                                value: primaryLine?.score.label ?? 'Bekleniyor',
                              ),
                            ],
                          ),
                          if (state.isAnalyzing) ...<Widget>[
                            const SizedBox(height: 18),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: state.analysisProgress,
                                minHeight: 10,
                                backgroundColor: const Color(0x332B3B50),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFF3FC9BC),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              state.analysisStepLabel ?? 'Analiz suruyor',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: const Color(0xFFD9D3C6)),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SectionCard(
                      title: 'Oyun durumu',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            openingLabel,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(ecoLabel),
                          if (state.summary != null) ...<Widget>[
                            const SizedBox(height: 12),
                            Text(state.summary!.summary),
                          ] else ...<Widget>[
                            const SizedBox(height: 12),
                            const Text(
                              'Bu oyun icin henuz tam analiz uretilmedi. Yukaridaki analiz dugmesi ile motor ve koc ciktisini olusturabilirsiniz.',
                            ),
                          ],
                          if (state.isAnalyzing) ...<Widget>[
                            const SizedBox(height: 14),
                            LinearProgressIndicator(
                              value: state.analysisProgress,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              state.analysisStepLabel ?? 'Analiz suruyor',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final boardSize = math.min(
                          constraints.maxWidth,
                          420.0,
                        );
                        return Column(
                          children: <Widget>[
                            MobileAnalysisBoard(
                              size: boardSize,
                              fen: state.currentFen,
                              onMove: controller.playManualMove,
                            ),
                            const SizedBox(height: 14),
                            _BoardNavigationRow(
                              currentPly: state.currentPly,
                              maxPly: game?.moves.length ?? 0,
                              selectedMove: state.selectedMove,
                              onStart: () => controller.jumpToPly(0),
                              onPrevious: controller.stepBackward,
                              onNext: controller.stepForward,
                              onEnd: () =>
                                  controller.jumpToPly(game?.moves.length ?? 0),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _SectionCard(
                      title: 'Motor varyantlari',
                      child: (selectedAnalysis?.lines ?? const <EngineLine>[])
                              .isEmpty
                          ? const Text('Henuz motor varyanti yok.')
                          : Column(
                              children: (selectedAnalysis?.lines ??
                                      const <EngineLine>[])
                                  .map(
                                    (line) => ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        '#${line.multiPv} • ${line.score.label}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      subtitle: Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          line.principalVariation.join(' '),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                    ),
                    const SizedBox(height: 16),
                    _SectionCard(
                      title: 'Kritik hatalar',
                      child: topMistakes.isEmpty
                          ? const Text('Henuz hata ozeti yok.')
                          : Column(
                              children: topMistakes.take(8).map((annotation) {
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    child: Text('${annotation.ply}'),
                                  ),
                                  title: Text(
                                    '${annotation.san} • ${_severityLabel(annotation.severity)}',
                                  ),
                                  subtitle: Text(annotation.note),
                                  trailing: Text(
                                    '${annotation.centipawnLoss} cp',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                    ),
                    if (state.summary != null) ...<Widget>[
                      const SizedBox(height: 16),
                      _SectionCard(
                        title: 'Koc notlari',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(state.summary!.confidenceNote),
                            const SizedBox(height: 12),
                            ...state.summary!.insights.take(4).map(
                                  (insight) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          insight.title,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(insight.body),
                                      ],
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
      elevation: 0,
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: const Color(0xFF0F172A),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.error_outline_rounded,
                  size: 42,
                  color: Color(0xFFF9F3E7),
                ),
                const SizedBox(height: 12),
                Text(
                  'Analiz hatasi',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFF9F3E7),
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFFD9D3C6),
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardNavigationRow extends StatelessWidget {
  const _BoardNavigationRow({
    required this.currentPly,
    required this.maxPly,
    required this.selectedMove,
    required this.onStart,
    required this.onPrevious,
    required this.onNext,
    required this.onEnd,
  });

  final int currentPly;
  final int maxPly;
  final ParsedMove? selectedMove;
  final VoidCallback onStart;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            IconButton.filledTonal(
              onPressed: currentPly > 0 ? onStart : null,
              icon: const Icon(Icons.first_page_rounded),
            ),
            IconButton.filledTonal(
              onPressed: currentPly > 0 ? onPrevious : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            IconButton.filledTonal(
              onPressed: currentPly < maxPly ? onNext : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
            IconButton.filledTonal(
              onPressed: currentPly < maxPly ? onEnd : null,
              icon: const Icon(Icons.last_page_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          selectedMove == null
              ? 'Baslangic pozisyonu'
              : 'Ply $currentPly • ${selectedMove!.san}',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}

class MobileAnalysisBoard extends StatelessWidget {
  const MobileAnalysisBoard({
    super.key,
    required this.size,
    required this.fen,
    this.onMove,
  });

  final double size;
  final String fen;
  final void Function(Move)? onMove;

  @override
  Widget build(BuildContext context) {
    final boardPadding = math.max(12.0, size * 0.045);
    final boardSize = size - (boardPadding * 2);
    final squareSize = boardSize / 8;
    final pieceSize = squareSize * 0.94;
    final pieces = _parseBoardPieces(fen);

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
                  child: DragTarget<_BoardPiece>(
                    onWillAcceptWithDetails: (details) => onMove != null,
                    onAcceptWithDetails: (details) {
                      if (onMove == null) {
                        return;
                      }
                      final fromSquare =
                          '${String.fromCharCode(97 + details.data.file)}${8 - details.data.rank}';
                      final toSquare =
                          '${String.fromCharCode(97 + file)}${8 - rank}';
                      onMove!(NormalMove.fromUci('$fromSquare$toSquare'));
                    },
                    builder: (context, candidateData, rejectedData) {
                      return ColoredBox(
                        color: (rank + file).isEven
                            ? const Color(0xFFE6D1AE)
                            : const Color(0xFFB98B63),
                      );
                    },
                  ),
                ),
            for (final piece in pieces)
              Positioned(
                left: boardPadding + (piece.file * squareSize),
                top: boardPadding + (piece.rank * squareSize),
                width: squareSize,
                height: squareSize,
                child: Draggable<_BoardPiece>(
                  data: piece,
                  feedback: Transform.translate(
                    offset: Offset(
                      0,
                      piece.kind.isPawn ? squareSize * 0.06 : 0,
                    ),
                    child: Image(
                      image: piece.asset,
                      width: pieceSize,
                      height: pieceSize,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                  childWhenDragging: const SizedBox.shrink(),
                  child: Center(
                    child: Transform.translate(
                      offset: Offset(
                        0,
                        piece.kind.isPawn ? squareSize * 0.06 : 0,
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
            for (var file = 0; file < 8; file++)
              Positioned(
                left: boardPadding + (file * squareSize) + 6,
                bottom: 4,
                child: Text(
                  String.fromCharCode(97 + file),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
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

List<_BoardPiece> _parseBoardPieces(String fen) {
  final placement = fen.split('/');
  final pieces = <_BoardPiece>[];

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
          _BoardPiece(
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

class _BoardPiece {
  const _BoardPiece({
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

extension on PieceKind {
  bool get isPawn => this == PieceKind.blackPawn || this == PieceKind.whitePawn;
}

String _severityLabel(AnnotationSeverity severity) {
  return switch (severity) {
    AnnotationSeverity.blunder => 'Agir hata',
    AnnotationSeverity.mistake => 'Hata',
    AnnotationSeverity.inaccuracy => 'Tutarsizlik',
    AnnotationSeverity.good => 'Iyi hamle',
  };
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x3322C55E),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x665EEAD4)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFFE6F8F4),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x1AF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x223FC9BC)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFFD9D3C6),
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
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
