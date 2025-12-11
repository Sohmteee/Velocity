import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/config/github_config.dart';
import 'package:window_manager/window_manager.dart';

final gitHubAuthServiceProvider = Provider<GitHubAuthService>((ref) {
  return GitHubAuthService();
});

class GitHubAuthService {
  final _storage = const FlutterSecureStorage();
  static const _tokenKey = 'github_access_token';

  AppLinks? _appLinks;
  StreamSubscription? _linkSubscription;

  Future<String?> getAccessToken() async {
    return await _storage.read(key: _tokenKey);
  }

  Future<void> signOut() async {
    await _storage.delete(key: _tokenKey);
  }

  Future<bool> isAuthenticated() async {
    final token = await getAccessToken();
    return token != null;
  }

  Future<String?> authenticate() async {
    // Check if redirect URI is web-based (https) or localhost
    final isWebCallback = GitHubConfig.redirectUri.startsWith('https://');

    if (isWebCallback) {
      return _authenticateWithDeepLink();
    } else {
      return _authenticateWithLocalServer();
    }
  }

  /// New approach: Use deep links with web callback
  /// Flow: GitHub -> Web callback page -> velocity:// deep link -> App
  Future<String?> _authenticateWithDeepLink() async {
    try {
      _appLinks = AppLinks();
      final completer = Completer<String?>();

      // Listen for incoming deep links
      _linkSubscription = _appLinks!.uriLinkStream.listen((Uri uri) async {
        developer.log('Received deep link: $uri');

        // Handle velocity://auth/callback?code=xxx
        if (uri.scheme == 'velocity' && uri.host == 'auth') {
          final code = uri.queryParameters['code'];
          if (code != null && !completer.isCompleted) {
            developer.log('Got authorization code from deep link');

            // Exchange the code for an access token
            final token = await _exchangeCodeForToken(code);

            // Bring the app to the foreground
            await windowManager.show();
            await windowManager.focus();

            completer.complete(token);
          }
        }
      });

      // Construct the authorization URL (GitHub redirects to web callback)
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

      // Also start a local server as fallback (for web page redirect)
      _startFallbackServer(completer);

      // Wait for the deep link or timeout after 5 minutes
      final token = await completer.future.timeout(
        const Duration(minutes: 5),
        onTimeout: () {
          developer.log('GitHub auth timed out');
          return null;
        },
      );

      // Clean up
      await _linkSubscription?.cancel();
      _linkSubscription = null;

      return token;
    } catch (e) {
      developer.log('GitHub Auth Error: $e');
      await _linkSubscription?.cancel();
      rethrow;
    }
  }

  /// Start a fallback localhost server in case deep links don't work
  Future<void> _startFallbackServer(Completer<String?> completer) async {
    HttpServer? server;
    try {
      server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        4321,
        shared: true,
      );
      developer.log('Fallback server listening on localhost:${server.port}');

      server.listen((request) async {
        final code = request.uri.queryParameters['code'];
        if (code != null && !completer.isCompleted) {
          developer.log('Got authorization code from localhost fallback');

          // Exchange the code for an access token
          final token = await _exchangeCodeForToken(code);

          // Respond to the browser
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.html
            ..write(_successHtml);
          await request.response.close();
          await server?.close();

          // Bring the app to the foreground
          await windowManager.show();
          await windowManager.focus();

          completer.complete(token);
        } else {
          request.response
            ..statusCode = HttpStatus.badRequest
            ..write('Authorization code not found.');
          await request.response.close();
        }
      });

      // Close server after 5 minutes
      Future.delayed(const Duration(minutes: 5), () {
        if (!completer.isCompleted) {
          server?.close();
        }
      });
    } catch (e) {
      developer.log('Fallback server error: $e');
    }
  }

  /// Old approach: Use local HTTP server only
  Future<String?> _authenticateWithLocalServer() async {
    HttpServer? server;
    try {
      server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        4321,
        shared: true,
      );
      developer.log('Listening on localhost:${server.port}');

      final authUrl = Uri.https('github.com', '/login/oauth/authorize', {
        'client_id': GitHubConfig.clientId,
        'redirect_uri': GitHubConfig.redirectUri,
        'scope': GitHubConfig.scope,
      });

      if (await canLaunchUrl(authUrl)) {
        await launchUrl(authUrl, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $authUrl';
      }

      await for (final request in server) {
        final code = request.uri.queryParameters['code'];
        if (code != null) {
          final token = await _exchangeCodeForToken(code);

          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.html
            ..write(_successHtml);
          await request.response.close();

          await server.close();
          await windowManager.show();
          await windowManager.focus();
          return token;
        } else {
          request.response
            ..statusCode = HttpStatus.badRequest
            ..write('Authorization code not found.');
          await request.response.close();
        }
      }
    } catch (e) {
      developer.log('GitHub Auth Error: $e');
      await server?.close();
      rethrow;
    }
    return null;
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
        await _storage.write(key: _tokenKey, value: accessToken);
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
