import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/config/github_config.dart';
import 'package:window_manager/window_manager.dart';

import 'package:velocity/core/services/secure_storage_service.dart';

final gitHubAuthServiceProvider = Provider<GitHubAuthService>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return GitHubAuthService(storage);
});

class GitHubAuthService {
  final FlutterSecureStorage _storage;
  static const _tokenKey = 'github_access_token';
  String? _tokenCache;

  GitHubAuthService(this._storage);

  Future<String?> getAccessToken() async {
    if (_tokenCache != null) return _tokenCache;
    try {
      _tokenCache = await _storage.read(key: _tokenKey);
      return _tokenCache;
    } catch (e) {
      developer.log('Error reading access token from secure storage: $e');
      try {
        await _storage.deleteAll();
      } catch (_) {}
      return null;
    }
  }

  Future<void> signOut() async {
    _tokenCache = null;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (e) {
      developer.log('Error deleting access token: $e');
      try {
        await _storage.deleteAll();
      } catch (_) {}
    }
  }

  Future<bool> isAuthenticated() async {
    try {
      final token = await getAccessToken();
      return token != null;
    } catch (e) {
      return false;
    }
  }

  /// Authenticate with GitHub OAuth
  /// Flow: App opens GitHub auth -> GitHub redirects to web callback page
  /// -> Web callback page sends code to localhost:4321 -> App receives code
  Future<String?> authenticate() async {
    HttpServer? server;
    final completer = Completer<String?>();
    Timer? timeoutTimer;

    try {
      // Start a local server to receive the code from the web callback page
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 4321);
      developer.log('Listening on localhost:${server.port}');

      // Construct the authorization URL
      final authUrl = Uri.https('github.com', '/login/oauth/authorize', {
        'client_id': GitHubConfig.clientId,
        'redirect_uri': GitHubConfig.redirectUri,
        'scope': GitHubConfig.scope,
      });

      developer.log('Opening GitHub auth URL: $authUrl');

      // Launch the URL in the system browser
      if (await canLaunchUrl(authUrl)) {
        await launchUrl(authUrl, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $authUrl';
      }

      // Add a timeout of 5 minutes to prevent infinite loading
      timeoutTimer = Timer(const Duration(minutes: 5), () {
        if (!completer.isCompleted) {
          developer.log('GitHub Auth timed out after 5 minutes');
          completer.completeError('Authentication timed out');
        }
      });

      // Listen for the redirect
      final subscription = server.listen((HttpRequest request) async {
        final code = request.uri.queryParameters['code'];
        if (code != null) {
          developer.log('Received authorization code from web callback');

          try {
            // Respond to the browser first to allow it to close/show success
            request.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.html
              ..write(_successHtml);
            await request.response.close();

            // Exchange the code for an access token
            final token = await _exchangeCodeForToken(code);

            if (!completer.isCompleted) {
              completer.complete(token);
            }
          } catch (e) {
            if (!completer.isCompleted) {
              completer.completeError(e);
            }
          }
        } else {
          request.response
            ..statusCode = HttpStatus.badRequest
            ..write('Authorization code not found.');
          await request.response.close();
        }
      });

      final result = await completer.future;
      await subscription.cancel();

      // Bring the app to the foreground after successful auth
      // Small delay helps on Windows to ensure focus transition
      Future.delayed(const Duration(milliseconds: 500), () async {
        try {
          if (await windowManager.isMinimized()) {
            await windowManager.restore();
          }
          await windowManager.show();
          await windowManager.focus();
        } catch (e) {
          developer.log('Error bringing app to foreground: $e');
        }
      });

      return result;
    } catch (e) {
      developer.log('GitHub Auth Error: $e');
      rethrow;
    } finally {
      timeoutTimer?.cancel();
      await server?.close(force: true);
    }
  }

  Future<String?> _exchangeCodeForToken(String code) async {
    final response = await http.post(
      Uri.https('github.com', '/login/oauth/access_token'),
      headers: {'Accept': 'application/json'},
      body: {
        'client_id': GitHubConfig.clientId,
        'client_secret': GitHubConfig.clientSecret,
        'code': code,
        'redirect_uri': GitHubConfig.redirectUri,
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final accessToken = data['access_token'];
      if (accessToken != null) {
        _tokenCache = accessToken;
        try {
          await _storage.write(key: _tokenKey, value: accessToken);
        } catch (e) {
          developer.log('Error writing token to secure storage: $e');
          // We don't try deleteAll here because it often fails with OS Error 32 on Windows
          // if the read failed earlier. The in-memory cache will keep us authenticated
          // for this session.
        }
        return accessToken;
      }
    } else {
      developer.log('Failed to exchange code for token: ${response.body}');
    }
    return null;
  }

  static const _successHtml = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Authentication Successful</title>
  <style>
    body {
      background-color: #0D1117;
      color: #C9D1D9;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Helvetica, Arial, sans-serif;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      height: 100vh;
      margin: 0;
      text-align: center;
    }
    .container {
      background-color: #161B22;
      padding: 40px;
      border-radius: 12px;
      border: 1px solid #30363D;
      box-shadow: 0 8px 24px rgba(0,0,0,0.2);
      max-width: 400px;
      width: 90%;
    }
    h1 { color: #FFFFFF; margin-bottom: 16px; font-size: 24px; }
    p { color: #8B949E; margin-bottom: 24px; line-height: 1.5; }
    .icon { width: 64px; height: 64px; margin-bottom: 24px; color: #238636; }
  </style>
  <script>
    window.onload = function() { setTimeout(function() { window.close(); }, 3000); };
  </script>
</head>
<body>
  <div class="container">
    <svg class="icon" fill="currentColor" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
      <path d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm-2 15l-5-5 1.41-1.41L10 14.17l7.59-7.59L19 8l-9 9z"/>
    </svg>
    <h1>Authentication Successful!</h1>
    <p>You have successfully signed in. This window will close automatically.</p>
  </div>
</body>
</html>
''';
}
