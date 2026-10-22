import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:chesscoach/application/providers.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/lichess_puzzle_service.dart';
import 'package:chesscoach/ui/pages/mobile_analysis_page.dart';

enum _PuzzleSourceTab { personal, gm, lichess }

enum MobilePuzzleSourceTab { personal, gm, online }

class MobilePuzzlePage extends ConsumerStatefulWidget {
  const MobilePuzzlePage({
    super.key,
    this.initialSource = MobilePuzzleSourceTab.personal,
  });

  final MobilePuzzleSourceTab initialSource;

  @override
  ConsumerState<MobilePuzzlePage> createState() => _MobilePuzzlePageState();
}

class _MobilePuzzlePageState extends ConsumerState<MobilePuzzlePage> {
  _PuzzleSourceTab _source = _PuzzleSourceTab.personal;
  int _selectedIndex = 0;
  bool _revealed = false;
  String? _attemptUci;
  bool _boardFlipped = false;
  String? _feedback;
  String? _attemptFen;
  bool? _attemptCorrect;
  String? _localBestHint;
  int? _latestPuzzleScore;
  int? _lastScoreDelta;
  String _lichessThemeKey = 'mix';
  String _lichessThemeGroupKey = 'recommended';
  Future<LichessPuzzleItem?>? _lichessPuzzleFuture;

  @override
  void initState() {
    super.initState();
    _source = switch (widget.initialSource) {
      MobilePuzzleSourceTab.personal => _PuzzleSourceTab.personal,
      MobilePuzzleSourceTab.gm => _PuzzleSourceTab.gm,
      MobilePuzzleSourceTab.online => _PuzzleSourceTab.lichess,
    };
    _reloadLichessPuzzle();
  }

  void _selectSource(_PuzzleSourceTab next) {
    setState(() {
      _source = next;
      _selectedIndex = 0;
      _resetAttempt();
    });
    if (next == _PuzzleSourceTab.lichess) {
      _reloadLichessPuzzle();
    }
  }

  void _selectPuzzle(int index) {
    setState(() {
      _selectedIndex = index;
      _resetAttempt();
    });
  }

  void _resetAttempt() {
    _revealed = false;
    _feedback = null;
    _attemptFen = null;
    _attemptUci = null;
    _attemptCorrect = null;
    _localBestHint = null;
    _lastScoreDelta = null;
  }

  void _reloadLichessPuzzle() {
    final service = ref.read(lichessPuzzleServiceProvider);
    setState(() {
      _lichessPuzzleFuture = service.fetchNext(theme: _lichessThemeKey);
      _resetAttempt();
    });
  }

  void _selectLichessTheme(String key) {
    final group = LichessPuzzleService.supportedThemeGroups.firstWhere(
      (item) => item.themes.any((theme) => theme.key == key),
      orElse: () => LichessPuzzleService.supportedThemeGroups.first,
    );
    setState(() {
      _lichessThemeKey = key;
      _lichessThemeGroupKey = group.key;
    });
    _reloadLichessPuzzle();
  }

  void _selectLichessThemeGroup(String key) {
    final group = LichessPuzzleService.supportedThemeGroups.firstWhere(
      (item) => item.key == key,
      orElse: () => LichessPuzzleService.supportedThemeGroups.first,
    );
    setState(() {
      _lichessThemeGroupKey = group.key;
    });
  }

  Future<void> _recordPuzzleResult(bool success) async {
    final database = ref.read(appDatabaseProvider);
    final previousScore =
        ref.read(authProvider).valueOrNull?.puzzleScore ?? 1200;
    final updated = await database.applyPuzzleScoreResult(success: success);
    if (updated != null && mounted) {
      _latestPuzzleScore = updated.puzzleScore;
      _lastScoreDelta = updated.puzzleScore - previousScore;
      await ref.read(authProvider.notifier).refreshCurrentProfile();
    }
  }

  Future<void> _handleMove(PuzzleExercise exercise, Move move) async {
    if (_revealed || _attemptCorrect != null) {
      return;
    }
    final attemptedMove = move.uci;
    final attemptedFen = _applyMoveToFen(exercise.fen, attemptedMove);
    final correct = _matchesExpectedPuzzleMove(
      exercise: exercise,
      attemptedMove: attemptedMove,
      attemptedFen: attemptedFen,
    );
    setState(() {
      _attemptFen = attemptedFen;
      _attemptUci = attemptedMove;
      _attemptCorrect = correct;
      _feedback = correct
          ? 'Dogru hamle bulundu.'
          : 'Bu hamle oynanabilir ama en iyi devam bu degil.';
    });
    await _recordPuzzleResult(correct);
    if (!mounted || !correct) {
      return;
    }
    final nextIndex = _selectedIndex + 1;
    Future<void>.delayed(const Duration(milliseconds: 1100), () {
      if (!mounted || _attemptCorrect != true) {
        return;
      }
      final maxCount = _activeExerciseCount();
      if (maxCount <= 1) {
        setState(_resetAttempt);
        return;
      }
      _selectPuzzle(nextIndex % maxCount);
    });
  }

  Future<void> _handleLichessMove(LichessPuzzleItem puzzle, Move move) async {
    if (_revealed || _attemptCorrect != null) {
      return;
    }
    final attemptedMove = move.uci;
    final expected = puzzle.solution.first.toLowerCase();
    final correct = attemptedMove.toLowerCase() == expected;
    final attemptedFen = _applyMoveToFen(puzzle.fen, attemptedMove);
    String? localHint;
    if (!correct) {
      final local = await ref.read(analysisProvider.notifier).analyzeFenLocally(
            attemptedFen,
            depth: 12,
            multiPv: 1,
          );
      final line = local?.primaryLine;
      if (line != null && line.principalVariation.isNotEmpty) {
        localHint =
            'Yerel SF onerisi: ${line.principalVariation.first} (${line.score.label})';
      } else {
        localHint = 'Yerel SF bu pozisyonda net devam uretemedi.';
      }
    }
    setState(() {
      _attemptFen = attemptedFen;
      _attemptUci = attemptedMove;
      _attemptCorrect = correct;
      _localBestHint = localHint;
      _feedback = correct
          ? 'Dogru hamle bulundu.'
          : 'Bu hamle en iyi devam degil. Yerel motor onerisi asagida.';
    });
    await _recordPuzzleResult(correct);
  }

  int _activeExerciseCount() {
    if (_source == _PuzzleSourceTab.lichess) {
      return 1;
    }
    final snapshot = _source == _PuzzleSourceTab.personal
        ? ref.read(puzzleWorkspaceSnapshotProvider).valueOrNull
        : ref.read(gmPuzzleWorkspaceSnapshotProvider).valueOrNull;
    return snapshot?.exercises.length ?? 0;
  }

  bool _matchesExpectedPuzzleMove({
    required PuzzleExercise exercise,
    required String attemptedMove,
    required String attemptedFen,
  }) {
    final normalizedAttempt = attemptedMove.trim().toLowerCase();
    final normalizedExpected = exercise.expectedMove.trim().toLowerCase();
    if (normalizedAttempt == normalizedExpected) {
      return true;
    }

    final shortAttempt =
        normalizedAttempt.length >= 4 ? normalizedAttempt.substring(0, 4) : '';
    final shortExpected = normalizedExpected.length >= 4
        ? normalizedExpected.substring(0, 4)
        : '';
    if (shortAttempt.isNotEmpty && shortAttempt == shortExpected) {
      return true;
    }

    final expectedFen = _applyMoveToFen(exercise.fen, exercise.expectedMove);
    return _normalizeFenPosition(expectedFen) ==
        _normalizeFenPosition(attemptedFen);
  }

  String _normalizeFenPosition(String fen) {
    final parts = fen.split(' ');
    if (parts.length < 4) {
      return fen.trim().toLowerCase();
    }
    return '${parts[0]} ${parts[1]} ${parts[2]} ${parts[3]}'
        .trim()
        .toLowerCase();
  }

  String _applyMoveToFen(String fen, String uci) {
    try {
      final position = Chess.fromSetup(Setup.parseFen(fen));
      final move = NormalMove.fromUci(uci);
      final (nextPosition, _) = position.makeSan(move);
      return nextPosition.fen;
    } catch (_) {
      return fen;
    }
  }

  String _sideToMoveLabel(String fen) {
    final parts = fen.split(' ');
    if (parts.length > 1 && parts[1] == 'b') {
      return 'Siyah';
    }
    return 'Beyaz';
  }

  String _variationPreview(String fen, List<String> line) {
    if (line.isEmpty) {
      return 'Varyant yok.';
    }
    try {
      Position position = Chess.fromSetup(Setup.parseFen(fen));
      final sanMoves = <String>[];
      for (final uci in line.take(6)) {
        final move = NormalMove.fromUci(uci);
        final (nextPosition, san) = position.makeSan(move);
        sanMoves.add(san);
        position = nextPosition;
      }
      return sanMoves.join(' ');
    } catch (_) {
      return line.take(6).join(' ');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final profile = ref.watch(authProvider).valueOrNull;
    final visiblePuzzleScore =
        _latestPuzzleScore ?? profile?.puzzleScore ?? 1200;
    final personalSnapshot = ref.watch(puzzleWorkspaceSnapshotProvider);
    final gmSnapshot = ref.watch(gmPuzzleWorkspaceSnapshotProvider);
    final activeValue = _source == _PuzzleSourceTab.personal
        ? personalSnapshot
        : _source == _PuzzleSourceTab.gm
            ? gmSnapshot
            : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Puzzle seansi'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Tahtayi dondur',
            onPressed: () => setState(() => _boardFlipped = !_boardFlipped),
            icon: Icon(
              _boardFlipped
                  ? Icons.screen_rotation_alt_rounded
                  : Icons.sync_alt_rounded,
            ),
          ),
          IconButton(
            tooltip: 'Ana sayfa',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.home_rounded),
          ),
        ],
      ),
      body: _source == _PuzzleSourceTab.lichess
          ? FutureBuilder<LichessPuzzleItem?>(
              future: _lichessPuzzleFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        snapshot.error.toString(),
                        style: TextStyle(color: scheme.error),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final puzzle = snapshot.data;
                if (puzzle == null) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Online puzzle getirilemedi. Tema veya baglanti kontrol edin.',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final boardFen = _revealed
                    ? _applyMoveToFen(puzzle.fen, puzzle.solution.first)
                    : _attemptFen ?? puzzle.fen;
                final selectedThemeGroup =
                    LichessPuzzleService.supportedThemeGroups.firstWhere(
                  (group) => group.key == _lichessThemeGroupKey,
                  orElse: () => LichessPuzzleService.supportedThemeGroups.first,
                );
                return Column(
                  children: <Widget>[
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: scheme.outlineVariant),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Kaynak',
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: <Widget>[
                                    _PuzzleToggleChip(
                                      label: 'Kisisel',
                                      selected:
                                          _source == _PuzzleSourceTab.personal,
                                      onTap: () => _selectSource(
                                        _PuzzleSourceTab.personal,
                                      ),
                                    ),
                                    _PuzzleToggleChip(
                                      label: 'GM',
                                      selected: _source == _PuzzleSourceTab.gm,
                                      onTap: () =>
                                          _selectSource(_PuzzleSourceTab.gm),
                                    ),
                                    _PuzzleToggleChip(
                                      label: 'Online',
                                      selected:
                                          _source == _PuzzleSourceTab.lichess,
                                      onTap: () => _selectSource(
                                        _PuzzleSourceTab.lichess,
                                      ),
                                    ),
                                    _PuzzleToggleChip(
                                      label: 'Sonraki',
                                      selected: false,
                                      onTap: _reloadLichessPuzzle,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: scheme.outlineVariant),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Tema secimi',
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: LichessPuzzleService
                                        .supportedThemeGroups
                                        .map(
                                          (group) => Padding(
                                            padding: const EdgeInsets.only(
                                              right: 8,
                                            ),
                                            child: _PuzzleToggleChip(
                                              label: group.label,
                                              selected: _lichessThemeGroupKey ==
                                                  group.key,
                                              onTap: () =>
                                                  _selectLichessThemeGroup(
                                                group.key,
                                              ),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: selectedThemeGroup.themes
                                      .map(
                                        (theme) => _PuzzleToggleChip(
                                          label: theme.label,
                                          selected:
                                              _lichessThemeKey == theme.key,
                                          onTap: () =>
                                              _selectLichessTheme(theme.key),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          _PuzzleInfoCard(
                            title: 'Online Puzzle #${puzzle.id}',
                            body:
                                'Tema: ${puzzle.themes.take(3).join(', ')}\nPerf: ${puzzle.perf}\nOyuncular: ${puzzle.playersLabel}',
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              _PuzzleMetaChip(
                                label: 'Puzzle puani',
                                value: '$visiblePuzzleScore',
                              ),
                              _PuzzleMetaChip(
                                label: 'Rating',
                                value: '${puzzle.rating}',
                              ),
                              _PuzzleMetaChip(
                                label: 'Oynanma',
                                value: '${puzzle.plays}',
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final boardSize =
                                  math.min(constraints.maxWidth, 340.0);
                              return Center(
                                child: MobileAnalysisBoard(
                                  size: boardSize,
                                  fen: boardFen,
                                  flipped: _boardFlipped,
                                  lastMoveUci: _revealed
                                      ? puzzle.solution.first
                                      : _attemptUci,
                                  onToggleOrientation: () => setState(
                                    () => _boardFlipped = !_boardFlipped,
                                  ),
                                  onMove: _revealed || _attemptCorrect != null
                                      ? null
                                      : (move) =>
                                          _handleLichessMove(puzzle, move),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          _PuzzleInfoCard(
                            title: _attemptCorrect == null
                                ? 'Gorev'
                                : _attemptCorrect!
                                    ? 'Dogru'
                                    : 'Yanlis',
                            body: _attemptCorrect == null
                                ? 'En iyi hamleyi bulun. Yanlis hamlede yerel SF en iyi devami onerecek.'
                                : '${_feedback ?? ''}\n${_localBestHint ?? ''}',
                          ),
                          const SizedBox(height: 10),
                          if (_revealed)
                            _PuzzleInfoCard(
                              title: 'Online cozum',
                              body:
                                  '${puzzle.solution.join(' ')}\nTemalar: ${puzzle.themes.join(', ')}',
                            ),
                        ],
                      ),
                    ),
                    SafeArea(
                      top: false,
                      minimum: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () {
                                setState(() {
                                  _revealed = !_revealed;
                                  if (_revealed) {
                                    _feedback =
                                        'Online cozum cizgisi gosteriliyor.';
                                  }
                                });
                              },
                              icon: Icon(
                                _revealed
                                    ? Icons.visibility_off_rounded
                                    : Icons.visibility_rounded,
                              ),
                              label: Text(
                                  _revealed ? 'Cozumu kapat' : 'Cozumu goster'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => setState(_resetAttempt),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Tekrar'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            )
          : activeValue!.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    error.toString(),
                    style: TextStyle(color: scheme.error),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              data: (snapshot) {
                if (snapshot == null || snapshot.exercises.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _source == _PuzzleSourceTab.personal
                            ? 'Puzzle seansini doldurmak icin once analizli oyun birikmesi gerekiyor.'
                            : 'GM puzzle havuzu su an doldurulamadi.',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final safeIndex =
                    _selectedIndex.clamp(0, snapshot.exercises.length - 1);
                final exercise = snapshot.exercises[safeIndex];
                final boardFen = _revealed
                    ? _applyMoveToFen(exercise.fen, exercise.expectedMove)
                    : _attemptFen ?? exercise.fen;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          _PuzzleToggleChip(
                            label: 'Kisisel',
                            selected: _source == _PuzzleSourceTab.personal,
                            onTap: () =>
                                _selectSource(_PuzzleSourceTab.personal),
                          ),
                          _PuzzleToggleChip(
                            label: 'GM',
                            selected: _source == _PuzzleSourceTab.gm,
                            onTap: () => _selectSource(_PuzzleSourceTab.gm),
                          ),
                          _PuzzleToggleChip(
                            label: 'Online',
                            selected: _source == _PuzzleSourceTab.lichess,
                            onTap: () =>
                                _selectSource(_PuzzleSourceTab.lichess),
                          ),
                          _PuzzleToggleChip(
                            label: 'Sonraki',
                            selected: false,
                            onTap: () => _selectPuzzle(
                                (safeIndex + 1) % snapshot.exercises.length),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _PuzzleInfoCard(
                      title: exercise.title,
                      body:
                          '${_sideToMoveLabel(exercise.fen)} oynar. ${exercise.prompt}\nKaynak: ${exercise.sourceGame.localizedTitle}',
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _PuzzleMetaChip(
                          label: 'Puzzle puani',
                          value: '$visiblePuzzleScore',
                        ),
                        if (_lastScoreDelta != null)
                          _PuzzleMetaChip(
                            label: 'Son degisim',
                            value: _lastScoreDelta! >= 0
                                ? '+${_lastScoreDelta!}'
                                : '${_lastScoreDelta!}',
                          ),
                        _PuzzleMetaChip(
                          label: 'Kaynak',
                          value: _source == _PuzzleSourceTab.personal
                              ? 'Kisisel'
                              : 'GM',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final boardSize = math.min(constraints.maxWidth, 360.0);
                        return Center(
                          child: MobileAnalysisBoard(
                            size: boardSize,
                            fen: boardFen,
                            flipped: _boardFlipped,
                            lastMoveUci:
                                _revealed ? exercise.expectedMove : _attemptUci,
                            onToggleOrientation: () => setState(
                              () => _boardFlipped = !_boardFlipped,
                            ),
                            onMove: _revealed || _attemptCorrect != null
                                ? null
                                : (move) => _handleMove(exercise, move),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _PuzzleMetaChip(
                          label: 'Sira',
                          value: _sideToMoveLabel(exercise.fen),
                        ),
                        _PuzzleMetaChip(
                          label: 'Hamle',
                          value: exercise.sourceMoveLabel,
                        ),
                        _PuzzleMetaChip(
                          label: 'Puzzle',
                          value:
                              '${safeIndex + 1}/${snapshot.exercises.length}',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _PuzzleInfoCard(
                      title: _attemptCorrect == null
                          ? 'Gorev'
                          : _attemptCorrect!
                              ? 'Dogru'
                              : 'Tekrar dene',
                      body: _attemptCorrect == null
                          ? exercise.note
                          : _feedback ??
                              (_attemptCorrect!
                                  ? 'Dogru hamle bulundu. Puzzle puani guncellendi.'
                                  : 'En iyi devam farkli. Puzzle puani buna gore guncellendi.'),
                    ),
                    const SizedBox(height: 12),
                    if (_revealed)
                      _PuzzleInfoCard(
                        title: 'En iyi hamle',
                        body:
                            '${exercise.expectedMove}\n${_variationPreview(exercise.fen, exercise.principalVariation)}',
                      ),
                    if (_revealed) const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _revealed = !_revealed;
                              if (_revealed) {
                                _feedback =
                                    'Dogru hamle ve devam tahtada gosteriliyor.';
                              }
                            });
                          },
                          icon: Icon(
                            _revealed
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                          ),
                          label: Text(
                              _revealed ? 'Cozumu kapat' : 'Cozumu goster'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => setState(_resetAttempt),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Tekrar'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await ref.read(analysisProvider.notifier).loadGame(
                                  exercise.sourceGame,
                                );
                            if (!context.mounted) {
                              return;
                            }
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const MobileAnalysisPage(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.open_in_new_rounded),
                          label: const Text('Kaynak oyun'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Puzzle listesi',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 8),
                    ...snapshot.exercises
                        .take(8)
                        .toList()
                        .asMap()
                        .entries
                        .map((entry) {
                      final selected = entry.key == safeIndex;
                      final item = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _selectPuzzle(entry.key),
                          child: Ink(
                            padding: const EdgeInsets.all(12),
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
                              children: <Widget>[
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: selected
                                        ? scheme.onPrimaryContainer
                                        : scheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${item.sourceMoveLabel} • ${item.prompt}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: selected
                                        ? scheme.onPrimaryContainer
                                            .withValues(alpha: 0.8)
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                );
              },
            ),
    );
  }
}

class _PuzzleToggleChip extends StatelessWidget {
  const _PuzzleToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : scheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? scheme.primary : scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _PuzzleMetaChip extends StatelessWidget {
  const _PuzzleMetaChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PuzzleInfoCard extends StatelessWidget {
  const _PuzzleInfoCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
          ),
        ],
      ),
    );
  }
}
