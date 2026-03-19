import 'dart:io';

import 'package:chesscoach/domain/models/analysis_models.dart';

class TrainingDataIndexService {
  const TrainingDataIndexService();

  static const List<(String, String)> _sharedBucketSpecs = <(String, String)>[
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

    final hasSharedTree = await sharedRoot.exists();
    final sharedSnapshot = await _buildBucketGroup(
      root: hasSharedTree ? sharedRoot : fallbackSharedRoot,
      specs: _sharedBucketSpecs,
    );
    final profileSnapshot = await _buildBucketGroup(
      root: profileRoot,
      specs: _profileBucketSpecs,
    );

    return TrainingDataIndexSnapshot(
      rootPath: rootDirectory.path,
      sharedRootPath: hasSharedTree ? sharedRoot.path : fallbackSharedRoot.path,
      profileRootPath: profileRoot.path,
      totalFiles: sharedSnapshot.totalFiles + profileSnapshot.totalFiles,
      sharedFiles: sharedSnapshot.totalFiles,
      profileFiles: profileSnapshot.totalFiles,
      sharedBuckets: sharedSnapshot.buckets,
      profileBuckets: profileSnapshot.buckets,
    );
  }

  Future<_BucketGroupSnapshot> _buildBucketGroup({
    required Directory root,
    required List<(String, String)> specs,
  }) async {
    final buckets = <TrainingDataBucketSummary>[];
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
          .list(recursive: false, followLinks: false)
          .where((entity) => entity is File)
          .cast<File>()
          .toList();

      final contentFiles = files
          .where((file) => !file.path.toLowerCase().endsWith('readme.md'))
          .toList();
      totalFiles += contentFiles.length;

      final formats = contentFiles
          .map((file) {
            final parts = file.path.split('.');
            return parts.length > 1 ? '.${parts.last.toLowerCase()}' : 'dosya';
          })
          .toSet()
          .toList()
        ..sort();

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
    );
  }

  String _sanitizeProfileKey(String value) {
    final normalized = value.trim().toLowerCase().replaceAll(' ', '_');
    final safe = normalized.replaceAll(RegExp(r'[^a-z0-9_\-]'), '');
    return safe.isEmpty ? 'default_profile' : safe;
  }
}

class _BucketGroupSnapshot {
  const _BucketGroupSnapshot({
    required this.totalFiles,
    required this.buckets,
  });

  final int totalFiles;
  final List<TrainingDataBucketSummary> buckets;
}
