import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/config/github_config.dart';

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
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 4321);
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
            ..write(
              '<h1>Authentication Successful!</h1><p>You can close this window and return to the app.</p>',
            );
          await request.response.close();

          await server.close();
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
