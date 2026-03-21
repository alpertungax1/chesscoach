import 'dart:io';

import 'package:chesscoach/domain/services/training_data_index_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TrainingDataIndexService theme tagging', () {
    late Directory tempRoot;
    const service = TrainingDataIndexService();

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp(
        'training_data_index_service_test_',
      );
      await Directory(
        '${tempRoot.path}${Platform.pathSeparator}shared${Platform.pathSeparator}master_commentaries',
      ).create(recursive: true);
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('extracts strong themes from master commentary text files', () async {
      final file = File(
        '${tempRoot.path}${Platform.pathSeparator}shared${Platform.pathSeparator}master_commentaries${Platform.pathSeparator}kramnik_decision_notes.md',
      );
      await file.writeAsString('''
# Critical decisions in rook endings

Candidate moves matter most in critical moments.
This commentary focuses on practical decision making, calculation,
rook ending technique, and psychology under time trouble.
''');

      final snapshot = await service.buildSnapshot(rootPath: tempRoot.path);
      final document = snapshot.documents.single;

      expect(document.bucketKey, 'master_commentaries');
      expect(document.tags, contains('decision_making'));
      expect(document.tags, contains('endgame'));
      expect(document.tags, contains('calculation'));
      expect(document.tags, contains('psychology'));
    });

    test('extracts filename based themes for pdf master commentaries',
        () async {
      final file = File(
        '${tempRoot.path}${Platform.pathSeparator}shared${Platform.pathSeparator}master_commentaries${Platform.pathSeparator}carlsen_attack_psychology_endgame.pdf',
      );
      await file.writeAsBytes(const <int>[37, 80, 68, 70]);

      final snapshot = await service.buildSnapshot(rootPath: tempRoot.path);
      final document = snapshot.documents.single;

      expect(document.tags, contains('attack'));
      expect(document.tags, contains('psychology'));
      expect(document.tags, contains('endgame'));
    });
  });
}
