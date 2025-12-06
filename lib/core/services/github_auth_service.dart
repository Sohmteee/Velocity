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

final gitHubAuthServiceProvider = Provider<GitHubAuthService>((ref) {
  return GitHubAuthService();
});

class GitHubAuthService {
  final _storage = const FlutterSecureStorage();
  static const _tokenKey = 'github_access_token';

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
    HttpServer? server;
    try {
      // 1. Start a local server to listen for the redirect
      server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        4321,
        shared: true,
      );
      developer.log('Listening on localhost:${server.port}');

      // 2. Construct the authorization URL
      final authUrl = Uri.https('github.com', '/login/oauth/authorize', {
        'client_id': GitHubConfig.clientId,
        'redirect_uri': GitHubConfig.redirectUri,
        'scope': GitHubConfig.scope,
      });

      // 3. Launch the URL in the system browser
      if (await canLaunchUrl(authUrl)) {
        await launchUrl(authUrl, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $authUrl';
      }

      // 4. Wait for the redirect
      await for (final request in server) {
        final code = request.uri.queryParameters['code'];
        if (code != null) {
          // 5. Exchange the code for an access token
          final token = await _exchangeCodeForToken(code);

          // Respond to the browser
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.html
            ..write('''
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
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Helvetica, Arial, sans-serif, "Apple Color Emoji", "Segoe UI Emoji";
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
    h1 {
      color: #FFFFFF;
      margin-bottom: 16px;
      font-size: 24px;
    }
    p {
      color: #8B949E;
      margin-bottom: 24px;
      line-height: 1.5;
    }
    .icon {
      width: 64px;
      height: 64px;
      margin-bottom: 24px;
      color: #238636;
    }
    .button {
      background-color: #238636;
      color: #ffffff;
      padding: 12px 24px;
      border-radius: 6px;
      text-decoration: none;
      font-weight: 600;
      display: inline-block;
      transition: background-color 0.2s;
      cursor: pointer;
      border: none;
      font-size: 16px;
    }
    .button:hover {
      background-color: #2ea043;
    }
  </style>
  <script>
    function closeWindow() {
      // Try multiple ways to close the window
      window.open('','_self').close();
      window.close();
      // If closing fails (common in modern browsers if not opened by script),
      // show a message
      setTimeout(function() {
        document.getElementById('instructions').innerText = "If the window didn't close, please close it manually to return to Velocity.";
      }, 1000);
    }
    // Auto-close after 3 seconds as a convenience
    window.onload = function() {
        setTimeout(closeWindow, 3000);
    };
  </script>
</head>
<body>
  <div class="container">
    <svg class="icon" fill="currentColor" viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg">
      <path d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm-2 15l-5-5 1.41-1.41L10 14.17l7.59-7.59L19 8l-9 9z"/>
    </svg>
    <h1>Authentication Successful!</h1>
    <p id="instructions">You have successfully signed in. This window should close automatically.</p>
    <button onclick="closeWindow()" class="button">Return to Velocity</button>
  </div>
</body>
</html>
''');
          await request.response.close();

          await server.close();
          // Bring the app to the foreground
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
}
