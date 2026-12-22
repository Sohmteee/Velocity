import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:velocity/core/config/github_config.dart';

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
}
