import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:chesscoach/domain/models/analysis_models.dart';
import 'package:chesscoach/domain/services/google_oauth_service.dart';

class CloudBackupUploadResult {
  const CloudBackupUploadResult({
    required this.fileId,
    required this.created,
    required this.completedAt,
  });

  final String fileId;
  final bool created;
  final DateTime completedAt;
}

class GoogleDriveCloudSyncService {
  static const String _backupFileName = 'chesscoach_profile_bundle_v1.json';
  static const List<String> _driveScopes = <String>[
    'https://www.googleapis.com/auth/drive.appdata',
  ];

  Future<DeviceSyncBundle?> downloadBundle(
    GoogleOAuthService oauthService, {
    bool promptIfNecessary = false,
  }) async {
    final headers = await oauthService.authorizationHeadersForScopes(
      _driveScopes,
      promptIfNecessary: promptIfNecessary,
    );
    if (headers == null) {
      return null;
    }

    final metadata = await _lookupBackup(headers);
    if (metadata == null) {
      return null;
    }

    final client = HttpClient();
    try {
      final request = await client.getUrl(
        Uri.parse(
          'https://www.googleapis.com/drive/v3/files/${metadata.id}?alt=media',
        ),
      );
      headers.forEach(request.headers.set);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw StateError(
          'Google Drive yedegi okunamadi (${response.statusCode}).',
        );
      }
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) {
        throw StateError('Google Drive yedegi beklenen bicimde degil.');
      }
      return DeviceSyncBundle.fromJson(json);
    } finally {
      client.close(force: true);
    }
  }

  Future<CloudBackupUploadResult?> uploadBundle(
    GoogleOAuthService oauthService,
    DeviceSyncBundle bundle,
  ) async {
    final headers = await oauthService.authorizationHeadersForScopes(
      _driveScopes,
      promptIfNecessary: true,
    );
    if (headers == null) {
      return null;
    }

    final existing = await _lookupBackup(headers);
    final payload = utf8.encode(jsonEncode(bundle.toJson()));

    if (existing != null) {
      await _updateExistingBackup(
        fileId: existing.id,
        headers: headers,
        payload: payload,
      );
      return CloudBackupUploadResult(
        fileId: existing.id,
        created: false,
        completedAt: DateTime.now().toUtc(),
      );
    }

    final createdId = await _createBackup(headers: headers, payload: payload);
    return CloudBackupUploadResult(
      fileId: createdId,
      created: true,
      completedAt: DateTime.now().toUtc(),
    );
  }

  Future<_DriveBackupMetadata?> _lookupBackup(Map<String, String> headers) async {
    final client = HttpClient();
    try {
      final query = Uri.https(
        'www.googleapis.com',
        '/drive/v3/files',
        <String, String>{
          'spaces': 'appDataFolder',
          'fields': 'files(id,name,modifiedTime)',
          'pageSize': '10',
          'q':
              "name='$_backupFileName' and 'appDataFolder' in parents and trashed=false",
          'orderBy': 'modifiedTime desc',
        },
      );
      final request = await client.getUrl(query);
      headers.forEach(request.headers.set);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw StateError(
          'Google Drive yedek listesi alinamadi (${response.statusCode}).',
        );
      }
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) {
        return null;
      }
      final files = json['files'];
      if (files is! List || files.isEmpty) {
        return null;
      }
      final first = files.first;
      if (first is! Map) {
        return null;
      }
      final id = first['id'] as String?;
      if (id == null || id.isEmpty) {
        return null;
      }
      return _DriveBackupMetadata(id: id);
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _updateExistingBackup({
    required String fileId,
    required Map<String, String> headers,
    required List<int> payload,
  }) async {
    final client = HttpClient();
    try {
      final request = await client.patchUrl(
        Uri.parse(
          'https://www.googleapis.com/upload/drive/v3/files/$fileId?uploadType=media',
        ),
      );
      headers.forEach(request.headers.set);
      request.headers.contentType = ContentType.json;
      request.add(payload);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw StateError(
          'Google Drive yedegi guncellenemedi (${response.statusCode}): $body',
        );
      }
    } finally {
      client.close(force: true);
    }
  }

  Future<String> _createBackup({
    required Map<String, String> headers,
    required List<int> payload,
  }) async {
    final boundary = 'chesscoach-${Random.secure().nextInt(1 << 32)}';
    final metadata = jsonEncode(<String, dynamic>{
      'name': _backupFileName,
      'parents': <String>['appDataFolder'],
      'mimeType': 'application/json',
    });

    final multipart = <int>[
      ...utf8.encode('--$boundary\r\n'),
      ...utf8.encode('Content-Type: application/json; charset=UTF-8\r\n\r\n'),
      ...utf8.encode(metadata),
      ...utf8.encode('\r\n--$boundary\r\n'),
      ...utf8.encode('Content-Type: application/json\r\n\r\n'),
      ...payload,
      ...utf8.encode('\r\n--$boundary--\r\n'),
    ];

    final client = HttpClient();
    try {
      final request = await client.postUrl(
        Uri.parse(
          'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart',
        ),
      );
      headers.forEach(request.headers.set);
      request.headers.contentType =
          ContentType('multipart', 'related', parameters: <String, String>{
        'boundary': boundary,
      });
      request.add(multipart);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw StateError(
          'Google Drive yedegi olusturulamadi (${response.statusCode}): $body',
        );
      }
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) {
        throw StateError('Google Drive yedek cevabi gecersiz.');
      }
      final id = json['id'] as String?;
      if (id == null || id.isEmpty) {
        throw StateError('Google Drive yedek dosya kimligi alinamadi.');
      }
      return id;
    } finally {
      client.close(force: true);
    }
  }
}

class _DriveBackupMetadata {
  const _DriveBackupMetadata({
    required this.id,
  });

  final String id;
}
