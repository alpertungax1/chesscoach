import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/domain/services/lichess_broadcast_service.dart';
import 'package:chesscoach/ui/pages/mobile_analysis_page.dart';

class MobileBroadcastPage extends ConsumerStatefulWidget {
  const MobileBroadcastPage({super.key});

  @override
  ConsumerState<MobileBroadcastPage> createState() =>
      _MobileBroadcastPageState();
}

class _MobileBroadcastPageState extends ConsumerState<MobileBroadcastPage> {
  Future<List<LichessBroadcastTour>>? _toursFuture;
  LichessBroadcastTour? _selectedTour;
  LichessBroadcastRound? _selectedRound;
  Future<LichessBroadcastRoundSnapshot?>? _snapshotFuture;
  Timer? _refreshTimer;
  int _selectedGameIndex = 0;
  int _currentPly = 0;
  bool _flipped = false;
  bool _autoRefresh = true;

  @override
  void initState() {
    super.initState();
    _loadTours();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _loadTours() {
    final service = ref.read(lichessBroadcastServiceProvider);
    setState(() {
      _toursFuture = service.fetchBroadcasts(limit: 24);
    });
  }

  void _selectTour(LichessBroadcastTour tour) {
    final effectiveRound = _resolveRoundForTour(tour);
    setState(() {
      _selectedTour = tour;
      _selectedRound = effectiveRound;
      _selectedGameIndex = 0;
      _currentPly = 0;
    });
    if (effectiveRound != null) {
      _loadRound(effectiveRound);
    }
  }

  LichessBroadcastRound? _resolveRoundForTour(LichessBroadcastTour tour) {
    if (tour.rounds.isEmpty) {
      return null;
    }
    final byDefault =
        tour.rounds.where((round) => round.id == tour.defaultRoundId);
    if (byDefault.isNotEmpty) {
      return byDefault.first;
    }
    final ongoing = tour.rounds.where((round) => round.ongoing);
    if (ongoing.isNotEmpty) {
      return ongoing.first;
    }
    return tour.rounds.first;
  }

  void _loadRound(LichessBroadcastRound round) {
    final service = ref.read(lichessBroadcastServiceProvider);
    _refreshTimer?.cancel();
    setState(() {
      _selectedRound = round;
      _selectedGameIndex = 0;
      _currentPly = 0;
      _snapshotFuture = service.fetchRoundSnapshot(round);
    });
    _refreshTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!_autoRefresh || !mounted || _selectedRound == null) {
        return;
      }
      setState(() {
        _snapshotFuture = service.fetchRoundSnapshot(_selectedRound!);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Canli etkinlikler'),
        actions: <Widget>[
          IconButton(
            tooltip:
                _autoRefresh ? 'Canli yenileme acik' : 'Canli yenileme kapali',
            onPressed: () => setState(() => _autoRefresh = !_autoRefresh),
            icon: Icon(
              _autoRefresh
                  ? Icons.wifi_tethering_rounded
                  : Icons.wifi_off_rounded,
            ),
          ),
          IconButton(
            tooltip: 'Tahtayi dondur',
            onPressed: () => setState(() => _flipped = !_flipped),
            icon: const Icon(Icons.sync_alt_rounded),
          ),
        ],
      ),
      body: FutureBuilder<List<LichessBroadcastTour>>(
        future: _toursFuture,
        builder: (context, toursSnapshot) {
          if (toursSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final tours = toursSnapshot.data ?? const <LichessBroadcastTour>[];
          if (tours.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Canli broadcast listesi alinamadi.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (_selectedTour == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted || _selectedTour != null || tours.isEmpty) {
                return;
              }
              _selectTour(tours.first);
            });
          }
          return Column(
            children: <Widget>[
              SizedBox(
                height: 92,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                  scrollDirection: Axis.horizontal,
                  itemBuilder: (context, index) {
                    final tour = tours[index];
                    final selected = _selectedTour?.id == tour.id;
                    return SizedBox(
                      width: 216,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _selectTour(tour),
                        child: Ink(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: selected
                                ? scheme.primaryContainer
                                : scheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                tour.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: selected
                                      ? scheme.onPrimaryContainer
                                      : scheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${tour.rounds.length} round',
                                style: TextStyle(
                                  color: selected
                                      ? scheme.onPrimaryContainer
                                          .withValues(alpha: 0.8)
                                      : scheme.onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemCount: tours.length,
                ),
              ),
              Expanded(
                child: _selectedRound == null
                    ? Center(
                        child: Text(
                          'Bir etkinlik secin.',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      )
                    : FutureBuilder<LichessBroadcastRoundSnapshot?>(
                        future: _snapshotFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }
                          final roundSnapshot = snapshot.data;
                          if (roundSnapshot == null ||
                              roundSnapshot.games.isEmpty) {
                            return Center(
                              child: Text(
                                'Bu round icin oyun verisi yok.',
                                style:
                                    TextStyle(color: scheme.onSurfaceVariant),
                              ),
                            );
                          }
                          final safeGameIndex = _selectedGameIndex.clamp(
                              0, roundSnapshot.games.length - 1);
                          final game = roundSnapshot.games[safeGameIndex];
                          final safePly =
                              _currentPly.clamp(0, game.moves.length);
                          final fen = safePly == 0
                              ? game.initialFen
                              : game.moves[safePly - 1].fenAfter;
                          final moveLabel = safePly == 0
                              ? 'Baslangic'
                              : '${((safePly + 1) ~/ 2)}. ${game.moves[safePly - 1].san}';

                          return ListView(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                            children: <Widget>[
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: <Widget>[
                                  _LiveChip(
                                    label: 'Round',
                                    value: roundSnapshot.round.name,
                                  ),
                                  _LiveChip(
                                    label: 'Oyun',
                                    value:
                                        '${safeGameIndex + 1}/${roundSnapshot.games.length}',
                                  ),
                                  _LiveChip(
                                    label: 'Hamle',
                                    value: '$safePly/${game.moves.length}',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<int>(
                                initialValue: safeGameIndex,
                                decoration: const InputDecoration(
                                  labelText: 'Masa secimi',
                                ),
                                items: List<DropdownMenuItem<int>>.generate(
                                  roundSnapshot.games.length,
                                  (index) {
                                    final item = roundSnapshot.games[index];
                                    return DropdownMenuItem<int>(
                                      value: index,
                                      child: Text(
                                        item.localizedTitle,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  },
                                ),
                                onChanged: (value) {
                                  if (value == null) {
                                    return;
                                  }
                                  setState(() {
                                    _selectedGameIndex = value;
                                    _currentPly = 0;
                                  });
                                },
                              ),
                              const SizedBox(height: 10),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final size =
                                      math.min(constraints.maxWidth, 332.0);
                                  return Center(
                                    child: MobileAnalysisBoard(
                                      size: size,
                                      fen: fen,
                                      flipped: _flipped,
                                      lastMoveUci: safePly == 0
                                          ? null
                                          : game.moves[safePly - 1].uci,
                                      onToggleOrientation: () => setState(
                                        () => _flipped = !_flipped,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 10),
                              Center(
                                child: Text(
                                  moveLabel,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: safePly <= 0
                                          ? null
                                          : () =>
                                              setState(() => _currentPly -= 1),
                                      icon: const Icon(
                                          Icons.chevron_left_rounded),
                                      label: const Text('Geri'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: safePly >= game.moves.length
                                          ? null
                                          : () =>
                                              setState(() => _currentPly += 1),
                                      icon: const Icon(
                                          Icons.chevron_right_rounded),
                                      label: const Text('Ileri'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: () => setState(() =>
                                          _currentPly = game.moves.length),
                                      icon: const Icon(Icons.bolt_rounded),
                                      label: const Text('Canli'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LiveChip extends StatelessWidget {
  const _LiveChip({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
