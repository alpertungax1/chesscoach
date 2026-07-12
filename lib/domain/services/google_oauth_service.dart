import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:chesscoach/ui/platform/platform_utils.dart';

class GoogleOAuthService {
  GoogleOAuthService();

  static Future<void>? _mobileInitializeFuture;
  static String? _initializedServerClientId;
  GoogleSignInAccount? _nativeAccount;
  String? _browserAccessToken;

  Future<GoogleOAuthProfile> authenticate() async {
    if (isMobilePlatform) {
      return _authenticateNative();
    }

    return _authenticateBrowser();
  }

  Future<void> signOut() async {
    _nativeAccount = null;
    _browserAccessToken = null;
    if (!isMobilePlatform) {
      return;
    }

    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // The local profile session is the source of truth; best-effort only.
    }
  }

  Future<GoogleOAuthProfile> _authenticateNative() async {
    final config = await _loadConfig();
    final serverClientId = config.serverClientId;
    if (serverClientId == null || serverClientId.isEmpty) {
      throw const GoogleOAuthException(
        'Android Google girisi icin web OAuth client bilgisi gerekiyor. '
        'google_oauth_client.json icine "server_client_id" veya "web.client_id" ekleyin.',
      );
    }

    await _ensureMobileInitialized(serverClientId);

    try {
      final account = await GoogleSignIn.instance.authenticate();
      _nativeAccount = account;
      return GoogleOAuthProfile(
        email: account.email,
        displayName: account.displayName?.trim().isNotEmpty == true
            ? account.displayName!.trim()
            : account.email,
      );
    } on GoogleSignInException catch (error) {
      throw GoogleOAuthException(_mapGoogleSignInException(error));
    }
  }

  Future<void> _ensureMobileInitialized(String serverClientId) {
    final existing = _mobileInitializeFuture;
    if (existing != null) {
      if (_initializedServerClientId != serverClientId) {
        throw const GoogleOAuthException(
          'Google girisi farkli bir server client id ile tekrar baslatilamaz.',
        );
      }
      return existing;
    }

    _initializedServerClientId = serverClientId;
    _mobileInitializeFuture =
        GoogleSignIn.instance.initialize(serverClientId: serverClientId);
    return _mobileInitializeFuture!;
  }

  String _mapGoogleSignInException(GoogleSignInException error) {
    switch (error.code) {
      case GoogleSignInExceptionCode.canceled:
        return 'Google girisi iptal edildi.';
      case GoogleSignInExceptionCode.clientConfigurationError:
        return 'Android Google girisi ayarlari eksik veya hatali. Paket adi, SHA-1 ve server client id bilgisini kontrol edin.';
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Google Sign-In saglayici ayarlari eksik. Android istemci yapilandirmasini kontrol edin.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Google hesap secici su anda kullanilamiyor.';
      case GoogleSignInExceptionCode.userMismatch:
        return 'Secilen Google hesabi beklenen oturumla eslesmedi.';
      case GoogleSignInExceptionCode.interrupted:
        return 'Google girisi yarida kesildi. Lutfen tekrar deneyin.';
      case GoogleSignInExceptionCode.unknownError:
        return error.description?.trim().isNotEmpty == true
            ? 'Google girisi basarisiz oldu: ${error.description}'
            : 'Google girisi basarisiz oldu.';
    }
  }

  Future<GoogleOAuthProfile> _authenticateBrowser() async {
    final config = await _loadConfig();
    final clientId = config.clientId;
    final authUriString = config.authUri;
    if (clientId == null || authUriString == null) {
      throw const GoogleOAuthException(
        'Masaustu Google girisi icin installed OAuth bilgileri eksik.',
      );
    }
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final redirectUri = Uri.parse(
      'http://127.0.0.1:${server.port}/google-oauth-callback',
    );
    final state = _createRandomToken();
    final verifier = _createRandomToken(length: 64);
    final challenge = base64Url
        .encode(sha256.convert(utf8.encode(verifier)).bytes)
        .replaceAll('=', '');

    final authUri = Uri.parse(authUriString).replace(
      queryParameters: <String, String>{
        'client_id': clientId,
        'redirect_uri': redirectUri.toString(),
        'response_type': 'code',
        'scope':
            'openid email profile https://www.googleapis.com/auth/drive.appdata',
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
      _browserAccessToken = accessToken;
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

    final serverClientId = json['server_client_id'] as String? ??
        json['web_client_id'] as String? ??
        ((json['web'] is Map<String, dynamic>)
            ? (json['web'] as Map<String, dynamic>)['client_id'] as String?
            : null);

    final installed = json['installed'];
    if (installed is! Map<String, dynamic>) {
      if (isMobilePlatform) {
        return GoogleOAuthConfig(serverClientId: serverClientId);
      }
      throw const GoogleOAuthException(
        'google_oauth_client.json icinde "installed" alani bulunamadi.',
      );
    }

    final clientId = installed['client_id'] as String?;
    // client_secret is optional with PKCE; never require packaging secrets in assets.
    final clientSecret = (installed['client_secret'] as String?)?.trim();
    final authUri = installed['auth_uri'] as String?;
    final tokenUri = installed['token_uri'] as String?;
    if (clientId == null ||
        clientId.isEmpty ||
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
      clientSecret:
          (clientSecret == null || clientSecret.isEmpty) ? null : clientSecret,
      authUri: authUri,
      tokenUri: tokenUri,
      serverClientId: serverClientId,
    );
  }

  Future<String> _loadConfigRaw() async {
    // Prefer on-disk config so secrets are not baked into APK/exe assets.
    final configFile = await _findConfigFile();
    if (await configFile.exists()) {
      return configFile.readAsString();
    }

    try {
      // Asset fallback should only hold public client ids (no client_secret).
      return await rootBundle.loadString('google_oauth_client.json');
    } catch (_) {
      throw const GoogleOAuthException(
        'Google girisi icin google_oauth_client.json dosyasini proje kokune ekleyin (ornek: google_oauth_client.example.json).',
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
    final tokenUri = config.tokenUri;
    final clientId = config.clientId;
    if (tokenUri == null || clientId == null) {
      throw const GoogleOAuthException(
        'Masaustu Google token istegi icin OAuth bilgileri eksik.',
      );
    }
    final client = HttpClient();
    try {
      final request = await client.postUrl(Uri.parse(tokenUri));
      request.headers.contentType = ContentType(
        'application',
        'x-www-form-urlencoded',
        charset: 'utf-8',
      );
      final params = <String, String>{
        'client_id': clientId,
        'code': code,
        'code_verifier': codeVerifier,
        'grant_type': 'authorization_code',
        'redirect_uri': redirectUri.toString(),
      };
      // Optional secret for legacy installed clients; PKCE works without it.
      final clientSecret = config.clientSecret;
      if (clientSecret != null && clientSecret.isNotEmpty) {
        params['client_secret'] = clientSecret;
      }
      request.write(Uri(queryParameters: params).query);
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

  Future<Map<String, String>?> authorizationHeadersForScopes(
    List<String> scopes, {
    bool promptIfNecessary = false,
  }) async {
    if (isMobilePlatform) {
      final account = _nativeAccount ??
          await GoogleSignIn.instance.attemptLightweightAuthentication(
            reportAllExceptions: false,
          );
      if (account == null) {
        return null;
      }
      _nativeAccount = account;
      return account.authorizationClient.authorizationHeaders(
        scopes,
        promptIfNecessary: promptIfNecessary,
      );
    }

    final accessToken = _browserAccessToken;
    if (accessToken == null || accessToken.isEmpty) {
      return null;
    }
    return <String, String>{
      HttpHeaders.authorizationHeader: 'Bearer $accessToken',
    };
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
    this.clientId,
    this.clientSecret,
    this.authUri,
    this.tokenUri,
    this.serverClientId,
  });

  final String? clientId;
  final String? clientSecret;
  final String? authUri;
  final String? tokenUri;
  final String? serverClientId;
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
