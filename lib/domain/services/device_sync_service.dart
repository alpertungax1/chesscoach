import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:chesscoach/data/database/app_database.dart';
import 'package:chesscoach/domain/models/analysis_models.dart';

class DesktopSyncHostStatus {
  const DesktopSyncHostStatus({
    required this.running,
    required this.port,
    this.token,
    this.bindLoopbackOnly = true,
    this.error,
  });

  final bool running;
  final int port;
  final String? token;
  final bool bindLoopbackOnly;
  final String? error;

  String get localUrl {
    final base = 'http://127.0.0.1:$port/profile-sync';
    final auth = token;
    if (auth == null || auth.isEmpty) {
      return base;
    }
    return '$base?token=$auth';
  }

  String get emulatorUrl {
    final base = 'http://10.0.2.2:$port/profile-sync';
    final auth = token;
    if (auth == null || auth.isEmpty) {
      return base;
    }
    return '$base?token=$auth';
  }
}

class DeviceSyncService {
  HttpServer? _server;
  String? _syncToken;
  DesktopSyncHostStatus _status = const DesktopSyncHostStatus(
    running: false,
    port: 8787,
  );

  DesktopSyncHostStatus get status => _status;

  /// Desktop host binds to loopback only and requires a per-session token.
  Future<DesktopSyncHostStatus> ensureDesktopHost(AppDatabase database) async {
    if (_server != null) {
      return _status;
    }

    try {
      _syncToken = _createToken();
      // Loopback only — LAN exposure requires an explicit future opt-in.
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 8787);
      _server = server;
      _status = DesktopSyncHostStatus(
        running: true,
        port: 8787,
        token: _syncToken,
        bindLoopbackOnly: true,
      );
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
    _syncToken = null;
    _status = const DesktopSyncHostStatus(running: false, port: 8787);
  }

  Future<DeviceSyncResult> syncFromEndpoint(
    AppDatabase database, {
    required String endpoint,
  }) async {
    final normalized = _normalizeEndpoint(endpoint);
    final client = HttpClient();
    try {
      final uri = Uri.parse(normalized);
      final request = await client.getUrl(uri);
      final token = uri.queryParameters['token'];
      if (token != null && token.isNotEmpty) {
        request.headers.set('X-Sync-Token', token);
      }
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
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
      final path = uri.path.isEmpty || uri.path == '/'
          ? '/profile-sync'
          : (uri.path.endsWith('/profile-sync')
              ? uri.path
              : (uri.path.endsWith('/')
                  ? '${uri.path}profile-sync'
                  : '${uri.path}/profile-sync'));
      return uri.replace(path: path).toString();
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
            'authRequired': true,
          }),
        );
        await request.response.close();
        return;
      case '/profile-sync':
        if (!_isAuthorized(request)) {
          request.response.statusCode = HttpStatus.unauthorized;
          request.response.write(
            jsonEncode(<String, dynamic>{
              'error': 'Gecersiz veya eksik senkron tokeni.',
            }),
          );
          await request.response.close();
          return;
        }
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

  bool _isAuthorized(HttpRequest request) {
    final expected = _syncToken;
    if (expected == null || expected.isEmpty) {
      return false;
    }
    final header = request.headers.value('X-Sync-Token') ??
        request.headers.value(HttpHeaders.authorizationHeader);
    if (header != null) {
      final token = header.startsWith('Bearer ')
          ? header.substring(7).trim()
          : header.trim();
      if (token == expected) {
        return true;
      }
    }
    final queryToken = request.uri.queryParameters['token'];
    return queryToken != null && queryToken == expected;
  }

  String _createToken() {
    const alphabet =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random.secure();
    return List<String>.generate(
      32,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
  }
}
