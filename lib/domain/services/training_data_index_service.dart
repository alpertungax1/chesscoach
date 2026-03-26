import 'dart:convert';
import 'dart:io';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/ui/platform/platform_utils.dart';

class TrainingDataIndexService {
  const TrainingDataIndexService();

  static const List<(String, String)> _sharedBucketSpecs = <(String, String)>[
    ('master_commentaries', 'Usta oyuncu anlatimlari'),
    ('annotated_games', 'Aciklamali oyunlar'),
    ('openings', 'Acilisler'),
    ('middlegame', 'Orta oyun'),
    ('endgames', 'Oyun sonlari'),
    ('tactics', 'Taktikler'),
    ('coaching_style', 'Antrenor uslubu'),
    ('reports', 'Raporlar'),
  ];

  static const List<(String, String)> _profileBucketSpecs = <(String, String)>[
    ('player_profile', 'Oyuncu profili'),
    ('annotated_games', 'Kisisel aciklamali oyunlar'),
    ('reports', 'Kisisel raporlar'),
  ];

  static const int _previewCharLimit = 320;
  static const int _analysisCharLimit = 12000;
  static const int _maxThemeTags = 5;
  static const int _maxTags = 10;

  static const Map<String, List<String>> _themeKeywords =
      <String, List<String>>{
    'opening': <String>[
      'opening',
      'openings',
      'repertoire',
      'novelty',
      'sicilian',
      'ruy lopez',
      'italian game',
      'french defense',
      'caro kann',
      'queens gambit',
      'opening prep',
      'opening plan',
      'variation',
      'line against',
    ],
    'middlegame': <String>[
      'middlegame',
      'middle game',
      'pawn structure',
      'piece activity',
      'initiative',
      'maneuver',
      'imbalance',
      'weak square',
      'outpost',
      'prophylaxis',
      'space advantage',
    ],
    'endgame': <String>[
      'endgame',
      'endgames',
      'ending',
      'rook ending',
      'rook endgame',
      'pawn ending',
      'king and pawn',
      'lucena',
      'philidor',
      'zugzwang',
      'opposition',
      'fortress',
    ],
    'tactics': <String>[
      'tactic',
      'tactics',
      'tactical',
      'combination',
      'fork',
      'pin',
      'skewer',
      'sacrifice',
      'mate attack',
      'blunder',
      'zwischenzug',
      'discovered attack',
    ],
    'strategy': <String>[
      'strategy',
      'strategic',
      'plan',
      'plans',
      'long term',
      'positional edge',
      'improve the worst piece',
      'good knight',
      'bad bishop',
      'minority attack',
    ],
    'calculation': <String>[
      'calculation',
      'calculate',
      'candidate moves',
      'forcing line',
      'concrete line',
      'variation tree',
      'visualize',
      'analysis line',
      'precise move order',
    ],
    'decision_making': <String>[
      'decision making',
      'practical decision',
      'practical choice',
      'choose the move',
      'judgment',
      'candidate move',
      'critical moment',
      'time trouble decision',
      'practical chances',
    ],
    'psychology': <String>[
      'psychology',
      'mindset',
      'confidence',
      'tilt',
      'nerves',
      'emotion',
      'stress',
      'self control',
      'fighting spirit',
    ],
    'attack': <String>[
      'attack',
      'attacking',
      'initiative on the king',
      'kingside attack',
      'mating attack',
      'assault',
      'direct attack',
      'attack on the king',
    ],
    'defense': <String>[
      'defense',
      'defensive',
      'defend',
      'holding',
      'save the game',
      'resourceful defense',
      'resilience',
      'fortress defense',
    ],
    'positional_play': <String>[
      'positional',
      'positional play',
      'maneuvering',
      'small edge',
      'weakness',
      'file control',
      'square control',
      'piece coordination',
      'squeeze',
    ],
  };

  Future<TrainingDataIndexSnapshot> buildSnapshot({
    String? rootPath,
    String? profileKey,
  }) async {
    if (isMobilePlatform && (rootPath == null || rootPath.trim().isEmpty)) {
      return _emptySnapshot(profileKey: profileKey);
    }

    final resolvedRootPath = rootPath ?? await _resolveTrainingDataRootPath();
    final rootDirectory = Directory(resolvedRootPath);
    final sharedRoot = Directory(
      '${rootDirectory.path}${Platform.pathSeparator}shared',
    );
    final fallbackSharedRoot = rootDirectory;
    final profileDirectoryName =
        _sanitizeProfileKey(profileKey ?? 'default_profile');
    final profileRoot = Directory(
      '${rootDirectory.path}${Platform.pathSeparator}users${Platform.pathSeparator}$profileDirectoryName',
    );
    final manifestFile = File(
      '${rootDirectory.path}${Platform.pathSeparator}index_manifest.json',
    );

    final hasSharedTree = await sharedRoot.exists();
    final sharedSnapshot = await _buildBucketGroup(
      root: hasSharedTree ? sharedRoot : fallbackSharedRoot,
      specs: _sharedBucketSpecs,
      scope: 'shared',
      rootDirectory: rootDirectory,
    );
    final profileSnapshot = await _buildBucketGroup(
      root: profileRoot,
      specs: _profileBucketSpecs,
      scope: 'profile',
      rootDirectory: rootDirectory,
    );
    final generatedAt = DateTime.now();
    final documents = <TrainingDataDocumentSummary>[
      ...sharedSnapshot.documents,
      ...profileSnapshot.documents,
    ]..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    final topTags = _buildTopTags(documents);

    final snapshot = TrainingDataIndexSnapshot(
      rootPath: rootDirectory.path,
      manifestPath: manifestFile.path,
      generatedAt: generatedAt,
      sharedRootPath: hasSharedTree ? sharedRoot.path : fallbackSharedRoot.path,
      profileRootPath: profileRoot.path,
      totalFiles: sharedSnapshot.totalFiles + profileSnapshot.totalFiles,
      sharedFiles: sharedSnapshot.totalFiles,
      profileFiles: profileSnapshot.totalFiles,
      sharedBuckets: sharedSnapshot.buckets,
      profileBuckets: profileSnapshot.buckets,
      documents: documents,
      topTags: topTags,
    );

    try {
      await _writeManifest(manifestFile, snapshot);
    } on FileSystemException {
      if (!isMobilePlatform) {
        rethrow;
      }
    }
    return snapshot;
  }

  Future<String> _resolveTrainingDataRootPath() async {
    final visited = <String>{};
    final candidates = <Directory>[];

    void addCandidate(String basePath) {
      if (basePath.trim().isEmpty) {
        return;
      }
      var current = Directory(basePath);
      for (var depth = 0; depth < 8; depth += 1) {
        final candidatePath =
            '${current.path}${Platform.pathSeparator}training_data';
        if (visited.add(candidatePath)) {
          candidates.add(Directory(candidatePath));
        }
        final parent = current.parent;
        if (parent.path == current.path) {
          break;
        }
        current = parent;
      }
    }

    addCandidate(Directory.current.path);
    addCandidate(File(Platform.resolvedExecutable).parent.path);

    for (final candidate in candidates) {
      final shared = Directory(
        '${candidate.path}${Platform.pathSeparator}shared',
      );
      final users = Directory(
        '${candidate.path}${Platform.pathSeparator}users',
      );
      if (await shared.exists() || await users.exists()) {
        return candidate.path;
      }
    }

    return '${Directory.current.path}${Platform.pathSeparator}training_data';
  }

  TrainingDataIndexSnapshot _emptySnapshot({String? profileKey}) {
    final generatedAt = DateTime.now();
    final profileDirectoryName =
        _sanitizeProfileKey(profileKey ?? 'default_profile');
    return TrainingDataIndexSnapshot(
      rootPath: 'training_data',
      manifestPath: 'training_data/index_manifest.json',
      generatedAt: generatedAt,
      sharedRootPath: 'training_data/shared',
      profileRootPath: 'training_data/users/$profileDirectoryName',
      totalFiles: 0,
      sharedFiles: 0,
      profileFiles: 0,
      sharedBuckets: _sharedBucketSpecs
          .map(
            (spec) => TrainingDataBucketSummary(
              key: spec.$1,
              label: spec.$2,
              fileCount: 0,
              formats: const <String>[],
            ),
          )
          .toList(),
      profileBuckets: _profileBucketSpecs
          .map(
            (spec) => TrainingDataBucketSummary(
              key: spec.$1,
              label: spec.$2,
              fileCount: 0,
              formats: const <String>[],
            ),
          )
          .toList(),
      documents: const <TrainingDataDocumentSummary>[],
      topTags: const <TrainingDataTagSummary>[],
    );
  }

  Future<_BucketGroupSnapshot> _buildBucketGroup({
    required Directory root,
    required List<(String, String)> specs,
    required String scope,
    required Directory rootDirectory,
  }) async {
    final buckets = <TrainingDataBucketSummary>[];
    final documents = <TrainingDataDocumentSummary>[];
    var totalFiles = 0;

    for (final spec in specs) {
      final directory =
          Directory('${root.path}${Platform.pathSeparator}${spec.$1}');
      if (!await directory.exists()) {
        buckets.add(
          TrainingDataBucketSummary(
            key: spec.$1,
            label: spec.$2,
            fileCount: 0,
            formats: const <String>[],
          ),
        );
        continue;
      }

      final files = await directory
          .list(recursive: true, followLinks: false)
          .where((entity) => entity is File)
          .cast<File>()
          .toList();

      final contentFiles = files
          .where((file) => !_isIgnoredIndexFile(file, rootDirectory))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      totalFiles += contentFiles.length;

      final formats = contentFiles.map(_extensionForFile).toSet().toList()
        ..sort();

      for (final file in contentFiles) {
        documents.add(
          await _buildDocumentSummary(
            file: file,
            scope: scope,
            bucketKey: spec.$1,
            bucketLabel: spec.$2,
            rootDirectory: rootDirectory,
          ),
        );
      }

      buckets.add(
        TrainingDataBucketSummary(
          key: spec.$1,
          label: spec.$2,
          fileCount: contentFiles.length,
          formats: formats,
        ),
      );
    }

    return _BucketGroupSnapshot(
      totalFiles: totalFiles,
      buckets: buckets,
      documents: documents,
    );
  }

  Future<TrainingDataDocumentSummary> _buildDocumentSummary({
    required File file,
    required String scope,
    required String bucketKey,
    required String bucketLabel,
    required Directory rootDirectory,
  }) async {
    final stat = await file.stat();
    final extension = _extensionForFile(file);
    final relativePath = _relativeToRoot(file.path, rootDirectory.path);
    final extractedText = await _extractDocumentText(file, extension);
    final previewText = extractedText.preview;
    final title = _extractTitle(
      fileName: file.uri.pathSegments.isEmpty
          ? file.path
          : file.uri.pathSegments.last,
      extension: extension,
      previewText: previewText,
    );
    final tags = _extractTags(
      fileName: file.uri.pathSegments.isEmpty
          ? file.path
          : file.uri.pathSegments.last,
      bucketKey: bucketKey,
      scope: scope,
      previewText: previewText,
      analysisText: extractedText.analysisText,
      extension: extension,
    );

    return TrainingDataDocumentSummary(
      id: relativePath.replaceAll('\\', '/'),
      scope: scope,
      bucketKey: bucketKey,
      bucketLabel: bucketLabel,
      title: title,
      fileName: file.uri.pathSegments.isEmpty
          ? file.path
          : file.uri.pathSegments.last,
      relativePath: relativePath,
      extension: extension,
      sizeBytes: stat.size,
      modifiedAt: stat.modified,
      tags: tags,
      preview: previewText,
    );
  }

  Future<_ExtractedDocumentText> _extractDocumentText(
    File file,
    String extension,
  ) async {
    if (extension == '.pdf') {
      return const _ExtractedDocumentText(
        preview:
            'PDF kaynagi. Baslik, bolum ve aciklama notlari bu dosyadan okunacak.',
        analysisText: '',
      );
    }

    if (!_isTextLikeExtension(extension)) {
      return const _ExtractedDocumentText(
        preview: 'Ikili veya ozel formatli kaynak.',
        analysisText: '',
      );
    }

    try {
      final text = await file.readAsString();
      final normalized =
          text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
      if (normalized.isEmpty) {
        return const _ExtractedDocumentText(
          preview: 'Icerik bos gorunuyor.',
          analysisText: '',
        );
      }

      if (extension == '.pgn') {
        final preview = _buildPgnPreview(normalized);
        return _ExtractedDocumentText(
          preview: preview.length > _previewCharLimit
              ? '${preview.substring(0, _previewCharLimit)}...'
              : preview,
          analysisText: _buildPgnAnalysisText(normalized),
        );
      }

      final lines = normalized
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .take(4)
          .join(' ');
      return _ExtractedDocumentText(
        preview: lines.length > _previewCharLimit
            ? '${lines.substring(0, _previewCharLimit)}...'
            : lines,
        analysisText: normalized.length > _analysisCharLimit
            ? normalized.substring(0, _analysisCharLimit)
            : normalized,
      );
    } catch (_) {
      return const _ExtractedDocumentText(
        preview: 'Icerik okunamadi. Dosya var ama onizleme cikartilamadi.',
        analysisText: '',
      );
    }
  }

  String _buildPgnPreview(String text) {
    final headerLines = text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.startsWith('['))
        .toList();
    final event = _extractPgnHeader(headerLines, 'Event');
    final white = _extractPgnHeader(headerLines, 'White');
    final black = _extractPgnHeader(headerLines, 'Black');
    final opening = _extractPgnHeader(headerLines, 'Opening');
    final parts = <String>[
      if (white != null && black != null) '$white - $black',
      if (event != null) event,
      if (opening != null) opening,
    ];
    if (parts.isNotEmpty) {
      return parts.join(' | ');
    }
    return text.split('\n').take(3).join(' ').trim();
  }

  String _buildPgnAnalysisText(String text) {
    final headerLines = text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.startsWith('['))
        .toList();
    final headerSummary = <String?>[
      _extractPgnHeader(headerLines, 'Event'),
      _extractPgnHeader(headerLines, 'White'),
      _extractPgnHeader(headerLines, 'Black'),
      _extractPgnHeader(headerLines, 'Opening'),
      _extractPgnHeader(headerLines, 'Variation'),
    ].whereType<String>().join(' ');

    final commentMatches = RegExp(r'\{([^}]*)\}', dotAll: true)
        .allMatches(text)
        .map((match) => match.group(1)?.trim() ?? '')
        .where((comment) => comment.isNotEmpty)
        .take(16)
        .join(' ');

    final fallbackMoves = text
        .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
        .replaceAll(RegExp(r'\{[^}]*\}'), ' ')
        .replaceAll(RegExp(r'\([^)]*\)'), ' ')
        .replaceAll(RegExp(r'\$\d+'), ' ')
        .replaceAll(RegExp(r'\d+\.(\.\.)?'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final combined = <String>[
      headerSummary,
      commentMatches,
      if (commentMatches.isEmpty)
        fallbackMoves.length > 1200
            ? fallbackMoves.substring(0, 1200)
            : fallbackMoves,
    ].where((part) => part.trim().isNotEmpty).join(' ');

    return combined.length > _analysisCharLimit
        ? combined.substring(0, _analysisCharLimit)
        : combined;
  }

  String? _extractPgnHeader(List<String> headerLines, String key) {
    for (final line in headerLines) {
      if (!line.startsWith('[$key ')) {
        continue;
      }
      final start = line.indexOf('"');
      final end = line.lastIndexOf('"');
      if (start != -1 && end > start) {
        return line.substring(start + 1, end).trim();
      }
    }
    return null;
  }

  String _extractTitle({
    required String fileName,
    required String extension,
    required String previewText,
  }) {
    if (extension == '.md' || extension == '.txt') {
      final firstLine = previewText.split(' ').join(' ').trim();
      if (firstLine.isNotEmpty &&
          firstLine != 'Icerik bos gorunuyor.' &&
          firstLine !=
              'Icerik okunamadi. Dosya var ama onizleme cikartilamadi.') {
        if (firstLine.startsWith('#')) {
          return firstLine.replaceFirst(RegExp(r'^#+\s*'), '').trim();
        }
      }
    }

    if (extension == '.pgn') {
      final firstPipe = previewText.split('|').first.trim();
      if (firstPipe.isNotEmpty) {
        return firstPipe;
      }
    }

    final withoutExtension = extension == 'dosya'
        ? fileName
        : fileName.substring(0, fileName.length - extension.length);
    return withoutExtension
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  List<String> _extractTags({
    required String fileName,
    required String bucketKey,
    required String scope,
    required String previewText,
    required String analysisText,
    required String extension,
  }) {
    final themeTags = _extractThemeTags(
      fileName: fileName,
      bucketKey: bucketKey,
      previewText: previewText,
      analysisText: analysisText,
      extension: extension,
    );
    final rawParts = <String>[
      bucketKey,
      scope,
      extension.replaceFirst('.', ''),
      ...fileName
          .toLowerCase()
          .replaceAll('.', ' ')
          .replaceAll('_', ' ')
          .replaceAll('-', ' ')
          .split(RegExp(r'\s+')),
      ...previewText
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
          .split(RegExp(r'\s+'))
          .take(24),
    ];

    final stopWords = <String>{
      '',
      'the',
      'and',
      'for',
      'with',
      'this',
      'that',
      'from',
      'dosya',
      'icerik',
      'kaynak',
      'gibi',
      'icin',
      've',
      'ile',
      'bir',
      'bu',
      'gore',
      'olan',
      'koyun',
      'altina',
      'readme',
      'md',
      'pdf',
      'txt',
      'json',
      'csv',
      'pgn',
      'shared',
      'profile',
      'default',
      'games',
      'game',
      'notes',
      'note',
      'commentary',
      'commentaries',
      'analysis',
      'master',
      'masters',
      'best',
    };

    final tags = rawParts
        .map((part) => part.trim())
        .where(
          (part) =>
              part.length >= 3 &&
              !stopWords.contains(part) &&
              !themeTags.contains(part),
        )
        .toSet()
        .toList()
      ..sort();
    return <String>[
      ...themeTags,
      ...tags.take(_maxTags - themeTags.length),
    ];
  }

  List<String> _extractThemeTags({
    required String fileName,
    required String bucketKey,
    required String previewText,
    required String analysisText,
    required String extension,
  }) {
    final fileCorpus = _normalizeForMatching(fileName);
    final previewCorpus = _normalizeForMatching(previewText);
    final analysisCorpus = _normalizeForMatching(analysisText);
    final scores = <String, int>{};

    void addScore(String theme, int points) {
      scores.update(theme, (value) => value + points, ifAbsent: () => points);
    }

    switch (bucketKey) {
      case 'openings':
        addScore('opening', 8);
        break;
      case 'middlegame':
        addScore('middlegame', 8);
        break;
      case 'endgames':
        addScore('endgame', 8);
        break;
      case 'tactics':
        addScore('tactics', 8);
        break;
      case 'annotated_games':
        addScore('strategy', 2);
        addScore('calculation', 2);
        break;
      case 'player_profile':
        addScore('decision_making', 2);
        break;
      case 'master_commentaries':
        addScore('strategy', 1);
        addScore('decision_making', 1);
        break;
    }

    if (extension == '.pgn') {
      addScore('calculation', 1);
      addScore('strategy', 1);
    }

    for (final entry in _themeKeywords.entries) {
      for (final keyword in entry.value) {
        final normalizedKeyword = _normalizeForMatching(keyword);
        if (normalizedKeyword.isEmpty) {
          continue;
        }
        if (_corpusContains(fileCorpus, normalizedKeyword)) {
          addScore(entry.key, 5);
        }
        if (_corpusContains(previewCorpus, normalizedKeyword)) {
          addScore(entry.key, 3);
        }
        if (_corpusContains(analysisCorpus, normalizedKeyword)) {
          addScore(entry.key, 2);
        }
      }
    }

    final ranked = scores.entries.where((entry) => entry.value >= 3).toList()
      ..sort((a, b) {
        final scoreCompare = b.value.compareTo(a.value);
        if (scoreCompare != 0) {
          return scoreCompare;
        }
        return a.key.compareTo(b.key);
      });

    return ranked.take(_maxThemeTags).map((entry) => entry.key).toList();
  }

  String _normalizeForMatching(String input) {
    final normalized = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (normalized.isEmpty) {
      return '';
    }
    return ' $normalized ';
  }

  bool _corpusContains(String corpus, String normalizedKeyword) {
    if (corpus.isEmpty || normalizedKeyword.isEmpty) {
      return false;
    }
    return corpus.contains(normalizedKeyword);
  }

  List<TrainingDataTagSummary> _buildTopTags(
    List<TrainingDataDocumentSummary> documents,
  ) {
    final counts = <String, int>{};
    for (final document in documents) {
      for (final tag in document.tags) {
        counts.update(tag, (value) => value + 1, ifAbsent: () => 1);
      }
    }

    final entries = counts.entries.toList()
      ..sort((a, b) {
        final hitCompare = b.value.compareTo(a.value);
        if (hitCompare != 0) {
          return hitCompare;
        }
        return a.key.compareTo(b.key);
      });

    return entries
        .take(10)
        .map((entry) =>
            TrainingDataTagSummary(tag: entry.key, hits: entry.value))
        .toList();
  }

  Future<void> _writeManifest(
    File manifestFile,
    TrainingDataIndexSnapshot snapshot,
  ) async {
    await manifestFile.parent.create(recursive: true);
    final manifest = JsonEncoder.withIndent('  ').convert(snapshot.toJson());
    await manifestFile.writeAsString(manifest);
  }

  bool _isIgnoredIndexFile(File file, Directory rootDirectory) {
    final lowerPath = file.path.toLowerCase();
    if (lowerPath.endsWith('readme.md')) {
      return true;
    }
    return lowerPath ==
        '${rootDirectory.path.toLowerCase()}${Platform.pathSeparator}index_manifest.json';
  }

  bool _isTextLikeExtension(String extension) {
    return const <String>{
      '.md',
      '.txt',
      '.json',
      '.csv',
      '.pgn',
    }.contains(extension);
  }

  String _extensionForFile(File file) {
    final path = file.path;
    final dotIndex = path.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == path.length - 1) {
      return 'dosya';
    }
    return path.substring(dotIndex).toLowerCase();
  }

  String _relativeToRoot(String fullPath, String rootPath) {
    if (fullPath.startsWith(rootPath)) {
      return fullPath.substring(rootPath.length + 1);
    }
    return fullPath;
  }

  String _sanitizeProfileKey(String value) {
    final normalized = value.trim().toLowerCase().replaceAll(' ', '_');
    final safe = normalized.replaceAll(RegExp(r'[^a-z0-9_\\-]'), '');
    return safe.isEmpty ? 'default_profile' : safe;
  }
}

class _BucketGroupSnapshot {
  const _BucketGroupSnapshot({
    required this.totalFiles,
    required this.buckets,
    required this.documents,
  });

  final int totalFiles;
  final List<TrainingDataBucketSummary> buckets;
  final List<TrainingDataDocumentSummary> documents;
}

class _ExtractedDocumentText {
  const _ExtractedDocumentText({
    required this.preview,
    required this.analysisText,
  });

  final String preview;
  final String analysisText;
}
