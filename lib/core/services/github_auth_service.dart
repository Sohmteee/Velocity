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

/// Surface returned by `beginDeviceFlow()`. The renderer shows the user code
/// + verification URL while the auth service polls in the background.
class DeviceFlowStart {
  final String deviceCode;
  final String userCode;
  final String verificationUri;
  final int expiresIn;
  final int interval;

  const DeviceFlowStart({
    required this.deviceCode,
    required this.userCode,
    required this.verificationUri,
    required this.expiresIn,
    required this.interval,
  });
}

/// Custom exception raised by Device Flow for cleaner error UIs.
class DeviceFlowException implements Exception {
  final String code;
  final String message;
  const DeviceFlowException(this.code, this.message);

  @override
  String toString() => 'DeviceFlowException($code): $message';
}

final gitHubAuthServiceProvider = Provider<GitHubAuthService>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return GitHubAuthService(storage);
});

class GitHubAuthService {
  final FlutterSecureStorage _storage;
  static const _tokenKey = 'github_access_token';
  String? _tokenCache;

  /// Set when a poll is running, so a second call cancels the previous.
  Completer<String?>? _activePoll;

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

  // --------------------------------------------------------------------
  // Device Flow (preferred — no client_secret, no localhost server)
  // --------------------------------------------------------------------

  /// Step 1: ask GitHub for a device code + user code. The renderer shows
  /// the user code and opens [DeviceFlowStart.verificationUri] in the
  /// system browser; meanwhile we poll for the resulting access token.
  ///
  /// Throws [DeviceFlowException] on configuration errors so the UI can
  /// surface a friendly message (e.g. "device flow not enabled on this OAuth App").
  Future<DeviceFlowStart> beginDeviceFlow() async {
    if (GitHubConfig.clientId.isEmpty) {
      throw const DeviceFlowException(
        'config_missing',
        'GITHUB_CLIENT_ID is not set. Add it to your build environment.',
      );
    }

    final response = await http.post(
      Uri.https('github.com', '/login/device/code'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: {
        'client_id': GitHubConfig.clientId,
        'scope': GitHubConfig.scope,
      },
    );

    if (response.statusCode != 200) {
      // Try to surface GitHub's actual error code (e.g. "device_flow_disabled")
      // so users get an actionable message — not just "400".
      String detail = '';
      try {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final err = body['error'] as String?;
        final desc = body['error_description'] as String?;
        if (err != null) {
          detail = desc != null ? '$err: $desc' : err;
        }
      } catch (_) {}

      developer.log(
        'beginDeviceFlow failed: ${response.statusCode} ${response.body}',
      );
      throw DeviceFlowException(
        'http_${response.statusCode}',
        'GitHub device-code request failed: ${response.statusCode}.'
        '${detail.isNotEmpty ? ' $detail.' : ''}'
        ' Make sure GITHUB_CLIENT_ID belongs to an OAuth App with'
        ' "Enable Device Flow" turned on.',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return DeviceFlowStart(
      deviceCode: data['device_code'] as String,
      userCode: data['user_code'] as String,
      verificationUri: data['verification_uri'] as String,
      expiresIn: data['expires_in'] as int? ?? 900,
      interval: data['interval'] as int? ?? 5,
    );
  }

  /// Step 2: poll GitHub until the user authorises (or the device code
  /// expires). Cancels any in-flight poll. Resolves with the access token.
  ///
  /// Surfaces typed [DeviceFlowException]s for `expired_token`,
  /// `access_denied`, etc. so the UI can show specific copy.
  Future<String?> pollForToken(DeviceFlowStart flow) async {
    // Cancel any prior poll.
    _activePoll?.complete(null);

    final completer = Completer<String?>();
    _activePoll = completer;

    var interval = flow.interval < 5 ? 5 : flow.interval;
    final deadline =
        DateTime.now().add(Duration(seconds: flow.expiresIn));

    try {
      while (DateTime.now().isBefore(deadline)) {
        if (completer.isCompleted) return completer.future;

        await Future<void>.delayed(Duration(seconds: interval));
        if (completer.isCompleted) return completer.future;

        final response = await http.post(
          Uri.https('github.com', '/login/oauth/access_token'),
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/x-www-form-urlencoded',
          },
          body: {
            'client_id': GitHubConfig.clientId,
            'device_code': flow.deviceCode,
            'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
          },
        );

        if (response.statusCode != 200) {
          // Network hiccup — try again on the next tick.
          continue;
        }

        final data = jsonDecode(response.body) as Map<String, dynamic>;

        // Success: token is present.
        final token = data['access_token'] as String?;
        if (token != null) {
          await _persistToken(token);
          if (!completer.isCompleted) completer.complete(token);
          return completer.future;
        }

        // Otherwise we got an error code — handle the spec'd cases.
        final err = data['error'] as String? ?? 'unknown_error';
        switch (err) {
          case 'authorization_pending':
            // User hasn't entered the code yet — keep polling.
            break;
          case 'slow_down':
            interval += 5;
            break;
          case 'expired_token':
            throw const DeviceFlowException(
              'expired_token',
              'The authorisation code expired. Start over.',
            );
          case 'access_denied':
            throw const DeviceFlowException(
              'access_denied',
              'Authorisation was denied.',
            );
          default:
            throw DeviceFlowException(
              err,
              data['error_description'] as String? ?? err,
            );
        }
      }

      throw const DeviceFlowException(
        'timeout',
        'Authorisation timed out. Start over.',
      );
    } finally {
      if (identical(_activePoll, completer)) {
        _activePoll = null;
      }
    }
  }

  /// Cancel any in-flight `pollForToken` call.
  void cancelDeviceFlow() {
    final poll = _activePoll;
    _activePoll = null;
    if (poll != null && !poll.isCompleted) {
      poll.complete(null);
    }
  }

  /// Persist a freshly-acquired token. Shared by both auth flows.
  Future<void> _persistToken(String token) async {
    _tokenCache = token;
    try {
      await _storage.write(key: _tokenKey, value: token);
    } catch (e) {
      developer.log('Error writing token to secure storage: $e');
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
