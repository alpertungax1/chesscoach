import 'dart:convert';
import 'dart:io';

import 'package:chesscoach/domain/models/analysis_models.dart';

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

  Future<TrainingDataIndexSnapshot> buildSnapshot({
    String? rootPath,
    String? profileKey,
  }) async {
    final rootDirectory = Directory(
      rootPath ??
          '${Directory.current.path}${Platform.pathSeparator}training_data',
    );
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

    await _writeManifest(manifestFile, snapshot);
    return snapshot;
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

      final formats = contentFiles
          .map(_extensionForFile)
          .toSet()
          .toList()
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
    final previewText = await _extractPreview(file, extension);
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

  Future<String> _extractPreview(File file, String extension) async {
    if (extension == '.pdf') {
      return 'PDF kaynagi. Baslik, bolum ve aciklama notlari bu dosyadan okunacak.';
    }

    if (!_isTextLikeExtension(extension)) {
      return 'Ikili veya ozel formatli kaynak.';
    }

    try {
      final text = await file.readAsString();
      final normalized = text
          .replaceAll('\r\n', '\n')
          .replaceAll('\r', '\n')
          .trim();
      if (normalized.isEmpty) {
        return 'Icerik bos gorunuyor.';
      }

      if (extension == '.pgn') {
        final preview = _buildPgnPreview(normalized);
        return preview.length > _previewCharLimit
            ? '${preview.substring(0, _previewCharLimit)}...'
            : preview;
      }

      final lines = normalized
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .take(4)
          .join(' ');
      return lines.length > _previewCharLimit
          ? '${lines.substring(0, _previewCharLimit)}...'
          : lines;
    } catch (_) {
      return 'Icerik okunamadi. Dosya var ama onizleme cikartilamadi.';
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
      final firstLine = previewText
          .split(' ')
          .join(' ')
          .trim();
      if (firstLine.isNotEmpty &&
          firstLine != 'Icerik bos gorunuyor.' &&
          firstLine != 'Icerik okunamadi. Dosya var ama onizleme cikartilamadi.') {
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
    required String extension,
  }) {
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
    };

    final tags = rawParts
        .map((part) => part.trim())
        .where((part) => part.length >= 3 && !stopWords.contains(part))
        .toSet()
        .toList()
      ..sort();
    return tags.take(8).toList();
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
        .map((entry) => TrainingDataTagSummary(tag: entry.key, hits: entry.value))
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
    return lowerPath == '${rootDirectory.path.toLowerCase()}${Platform.pathSeparator}index_manifest.json';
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
