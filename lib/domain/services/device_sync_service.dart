import 'dart:convert';
import 'dart:io';

import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

class DesktopSyncHostStatus {
  const DesktopSyncHostStatus({
    required this.running,
    required this.port,
    this.error,
  });

  final bool running;
  final int port;
  final String? error;

  String get localUrl => 'http://127.0.0.1:$port/profile-sync';
  String get emulatorUrl => 'http://10.0.2.2:$port/profile-sync';
}

class DeviceSyncService {
  HttpServer? _server;
  DesktopSyncHostStatus _status = const DesktopSyncHostStatus(
    running: false,
    port: 8787,
  );

  DesktopSyncHostStatus get status => _status;

  Future<DesktopSyncHostStatus> ensureDesktopHost(AppDatabase database) async {
    if (_server != null) {
      return _status;
    }

    try {
      final server = await HttpServer.bind(InternetAddress.anyIPv4, 8787);
      _server = server;
      _status = const DesktopSyncHostStatus(running: true, port: 8787);
      server.listen((request) async {
        try {
          await _handleRequest(request, database);
        } catch (error) {
          request.response
            ..statusCode = HttpStatus.internalServerError
            ..headers.contentType = ContentType.json
            ..write(jsonEncode(<String, dynamic>{
              'error': error.toString(),
            }));
          await request.response.close();
        }
      });
    } catch (error) {
      _status = DesktopSyncHostStatus(
        running: false,
        port: 8787,
        error: error.toString(),
      );
    }
    return _status;
  }

  Future<void> stopDesktopHost() async {
    await _server?.close(force: true);
    _server = null;
    _status = const DesktopSyncHostStatus(running: false, port: 8787);
  }

  Future<DeviceSyncResult> syncFromEndpoint(
    AppDatabase database, {
    required String endpoint,
  }) async {
    final normalized = _normalizeEndpoint(endpoint);
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(normalized));
      final response = await request.close();
      final payload = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw StateError(
          'Senkron endpoint yanit vermedi (${response.statusCode}).',
        );
      }
      final bundle = DeviceSyncBundle.fromJson(
        Map<String, dynamic>.from(jsonDecode(payload) as Map),
      );
      await database.setSyncEndpoint(normalized);
      return database.importDeviceSyncBundle(bundle, endpoint: normalized);
    } finally {
      client.close(force: true);
    }
  }

  String defaultMobileEndpoint() => 'http://10.0.2.2:8787/profile-sync';

  String _normalizeEndpoint(String endpoint) {
    final trimmed = endpoint.trim();
    if (trimmed.isEmpty) {
      throw StateError('Senkron adresi bos olamaz.');
    }
    if (trimmed.endsWith('/profile-sync')) {
      return trimmed;
    }
    if (trimmed.endsWith('/')) {
      return '${trimmed}profile-sync';
    }
    return '$trimmed/profile-sync';
  }

  Future<void> _handleRequest(
    HttpRequest request,
    AppDatabase database,
  ) async {
    request.response.headers.contentType = ContentType.json;
    if (request.method != 'GET') {
      request.response.statusCode = HttpStatus.methodNotAllowed;
      request.response.write(
        jsonEncode(<String, dynamic>{'error': 'Only GET supported'}),
      );
      await request.response.close();
      return;
    }

    switch (request.uri.path) {
      case '/health':
        request.response.write(
          jsonEncode(<String, dynamic>{
            'running': _status.running,
            'port': _status.port,
          }),
        );
        await request.response.close();
        return;
      case '/profile-sync':
        final bundle = await database.exportActiveProfileBundle();
        if (bundle == null) {
          request.response.statusCode = HttpStatus.notFound;
          request.response.write(
            jsonEncode(<String, dynamic>{
              'error': 'Aktif profil bulunamadi.',
            }),
          );
          await request.response.close();
          return;
        }
        request.response.write(jsonEncode(bundle.toJson()));
        await request.response.close();
        return;
      default:
        request.response.statusCode = HttpStatus.notFound;
        request.response.write(
          jsonEncode(<String, dynamic>{'error': 'Unknown endpoint'}),
        );
        await request.response.close();
    }
  }
}
