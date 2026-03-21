import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class GoogleOAuthService {
  const GoogleOAuthService();

  Future<GoogleOAuthProfile> authenticate() async {
    final config = await _loadConfig();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final redirectUri = Uri.parse(
      'http://127.0.0.1:${server.port}/google-oauth-callback',
    );
    final state = _createRandomToken();
    final verifier = _createRandomToken(length: 64);
    final challenge = base64Url
        .encode(sha256.convert(utf8.encode(verifier)).bytes)
        .replaceAll('=', '');

    final authUri = Uri.parse(config.authUri).replace(
      queryParameters: <String, String>{
        'client_id': config.clientId,
        'redirect_uri': redirectUri.toString(),
        'response_type': 'code',
        'scope': 'openid email profile',
        'access_type': 'offline',
        'prompt': 'select_account',
        'state': state,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
      },
    );

    final callbackFuture = _waitForAuthorizationResponse(
      server: server,
      expectedState: state,
    );

    try {
      await _openBrowser(authUri);
      final authCode = await callbackFuture.timeout(
        const Duration(minutes: 3),
        onTimeout: () {
          throw const GoogleOAuthException(
            'Google girisi zaman asimina ugradi. Tarayicidaki pencereyi kapatip tekrar deneyin.',
          );
        },
      );
      final accessToken = await _exchangeCodeForToken(
        config: config,
        code: authCode,
        redirectUri: redirectUri,
        codeVerifier: verifier,
      );
      return _fetchProfile(accessToken);
    } on SocketException {
      throw const GoogleOAuthException(
        'Google baglantisi kurulurken ag hatasi olustu.',
      );
    } finally {
      await server.close(force: true);
    }
  }

  Future<GoogleOAuthConfig> _loadConfig() async {
    final raw = await _loadConfigRaw();
    final json = jsonDecode(raw);
    if (json is! Map<String, dynamic>) {
      throw const GoogleOAuthException(
        'google_oauth_client.json gecersiz bicimde.',
      );
    }

    final installed = json['installed'];
    if (installed is! Map<String, dynamic>) {
      throw const GoogleOAuthException(
        'google_oauth_client.json icinde "installed" alani bulunamadi.',
      );
    }

    final clientId = installed['client_id'] as String?;
    final clientSecret = installed['client_secret'] as String?;
    final authUri = installed['auth_uri'] as String?;
    final tokenUri = installed['token_uri'] as String?;
    if (clientId == null ||
        clientId.isEmpty ||
        clientSecret == null ||
        clientSecret.isEmpty ||
        authUri == null ||
        authUri.isEmpty ||
        tokenUri == null ||
        tokenUri.isEmpty) {
      throw const GoogleOAuthException(
        'google_oauth_client.json eksik OAuth istemci bilgileri iceriyor.',
      );
    }

    return GoogleOAuthConfig(
      clientId: clientId,
      clientSecret: clientSecret,
      authUri: authUri,
      tokenUri: tokenUri,
    );
  }

  Future<String> _loadConfigRaw() async {
    final configFile = await _findConfigFile();
    if (await configFile.exists()) {
      return configFile.readAsString();
    }

    try {
      return await rootBundle.loadString('google_oauth_client.json');
    } catch (_) {
      throw const GoogleOAuthException(
        'Google girisi icin google_oauth_client.json dosyasini proje kokune ekleyin veya asset olarak paketleyin.',
      );
    }
  }

  Future<File> _findConfigFile() async {
    final candidatePaths = <String>{
      '${Directory.current.path}${Platform.pathSeparator}google_oauth_client.json',
      '${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}google_oauth_client.json',
    };

    for (final path in candidatePaths) {
      final file = File(path);
      if (await file.exists()) {
        return file;
      }
    }

    return File(candidatePaths.first);
  }

  Future<String> _waitForAuthorizationResponse({
    required HttpServer server,
    required String expectedState,
  }) async {
    final request = await server.first;
    final state = request.uri.queryParameters['state'];
    final error = request.uri.queryParameters['error'];
    final code = request.uri.queryParameters['code'];

    if (error != null) {
      await _sendBrowserResponse(
        request.response,
        title: 'Giris iptal edildi',
        message:
            'Google girisi tamamlanmadi. Bu pencereyi kapatip uygulamaya donebilirsiniz.',
      );
      throw GoogleOAuthException('Google girisi iptal edildi: $error');
    }

    if (state != expectedState || code == null || code.isEmpty) {
      await _sendBrowserResponse(
        request.response,
        title: 'Giris basarisiz',
        message:
            'Google girisi dogrulanamadi. Bu pencereyi kapatip tekrar deneyin.',
      );
      throw const GoogleOAuthException(
        'Google girisi dogrulanamadi. Lutfen tekrar deneyin.',
      );
    }

    await _sendBrowserResponse(
      request.response,
      title: 'Giris basarili',
      message:
          'Google girisi tamamlandi. Bu sekmeyi kapatip ChessCoach uygulamasina donebilirsiniz.',
    );
    return code;
  }

  Future<void> _sendBrowserResponse(
    HttpResponse response, {
    required String title,
    required String message,
  }) async {
    response.statusCode = HttpStatus.ok;
    response.headers.contentType = ContentType.html;
    response.write('''
<!doctype html>
<html lang="tr">
  <head>
    <meta charset="utf-8">
    <title>$title</title>
    <style>
      body { font-family: Segoe UI, sans-serif; background: #111827; color: #f3f4f6; display: grid; place-items: center; min-height: 100vh; margin: 0; }
      main { max-width: 540px; padding: 32px; border-radius: 18px; background: #1f2937; box-shadow: 0 24px 48px rgba(0,0,0,.35); }
      h1 { margin-top: 0; font-size: 28px; }
      p { font-size: 16px; line-height: 1.6; color: #d1d5db; }
    </style>
  </head>
  <body>
    <main>
      <h1>$title</h1>
      <p>$message</p>
    </main>
  </body>
</html>
''');
    await response.close();
  }

  Future<void> _openBrowser(Uri uri) async {
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      throw GoogleOAuthException(
        'Tarayici otomatik acilamadi. Su baglantiyi acin: ${uri.toString()}',
      );
    }
  }

  Future<String> _exchangeCodeForToken({
    required GoogleOAuthConfig config,
    required String code,
    required Uri redirectUri,
    required String codeVerifier,
  }) async {
    final client = HttpClient();
    try {
      final request = await client.postUrl(Uri.parse(config.tokenUri));
      request.headers.contentType = ContentType(
        'application',
        'x-www-form-urlencoded',
        charset: 'utf-8',
      );
      request.write(
        Uri(
          queryParameters: <String, String>{
            'client_id': config.clientId,
            'client_secret': config.clientSecret,
            'code': code,
            'code_verifier': codeVerifier,
            'grant_type': 'authorization_code',
            'redirect_uri': redirectUri.toString(),
          },
        ).query,
      );
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        throw GoogleOAuthException(
          'Google token istegi basarisiz oldu. Kod: ${response.statusCode}',
        );
      }
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) {
        throw const GoogleOAuthException(
          'Google token yaniti beklenen bicimde degil.',
        );
      }
      final accessToken = json['access_token'] as String?;
      if (accessToken == null || accessToken.isEmpty) {
        throw const GoogleOAuthException(
          'Google token yaniti access_token icermiyor.',
        );
      }
      return accessToken;
    } finally {
      client.close(force: true);
    }
  }

  Future<GoogleOAuthProfile> _fetchProfile(String accessToken) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(
        Uri.https('openidconnect.googleapis.com', '/v1/userinfo'),
      );
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer $accessToken',
      );
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        throw GoogleOAuthException(
          'Google kullanici bilgisi alinamadi. Kod: ${response.statusCode}',
        );
      }
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) {
        throw const GoogleOAuthException(
          'Google kullanici bilgisi beklenen bicimde degil.',
        );
      }

      final email = json['email'] as String?;
      final name = json['name'] as String?;
      if (email == null || email.isEmpty) {
        throw const GoogleOAuthException(
          'Google hesabi icin e-posta bilgisi alinamadi.',
        );
      }

      return GoogleOAuthProfile(
        email: email,
        displayName:
            (name != null && name.trim().isNotEmpty) ? name.trim() : email,
      );
    } finally {
      client.close(force: true);
    }
  }

  String _createRandomToken({int length = 48}) {
    const alphabet =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final random = Random.secure();
    return List<String>.generate(
      length,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
  }
}

class GoogleOAuthConfig {
  const GoogleOAuthConfig({
    required this.clientId,
    required this.clientSecret,
    required this.authUri,
    required this.tokenUri,
  });

  final String clientId;
  final String clientSecret;
  final String authUri;
  final String tokenUri;
}

class GoogleOAuthProfile {
  const GoogleOAuthProfile({
    required this.email,
    required this.displayName,
  });

  final String email;
  final String displayName;
}

class GoogleOAuthException implements Exception {
  const GoogleOAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}
