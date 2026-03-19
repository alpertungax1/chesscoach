import 'dart:io';

import 'package:chesscoach/domain/models/analysis_models.dart';

class TrainingDataIndexService {
  const TrainingDataIndexService();

  static const List<(String, String)> _bucketSpecs = <(String, String)>[
    ('annotated_games', 'Aciklamali oyunlar'),
    ('openings', 'Acilisler'),
    ('middlegame', 'Orta oyun'),
    ('endgames', 'Oyun sonlari'),
    ('tactics', 'Taktikler'),
    ('coaching_style', 'Antrenor uslubu'),
    ('player_profile', 'Oyuncu profili'),
    ('reports', 'Raporlar'),
  ];

  Future<TrainingDataIndexSnapshot> buildSnapshot({
    String? rootPath,
  }) async {
    final rootDirectory = Directory(
      rootPath ??
          '${Directory.current.path}${Platform.pathSeparator}training_data',
    );

    final buckets = <TrainingDataBucketSummary>[];
    var totalFiles = 0;

    for (final spec in _bucketSpecs) {
      final directory =
          Directory('${rootDirectory.path}${Platform.pathSeparator}${spec.$1}');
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

    return TrainingDataIndexSnapshot(
      rootPath: rootDirectory.path,
      totalFiles: totalFiles,
      buckets: buckets,
    );
  }
}
