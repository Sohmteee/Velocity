import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:velocity/core/services/cloud_functions_client.dart';
import 'package:velocity/firebase_options.dart';

/// Minimal Firebase Authentication client over the Identity Toolkit REST API.
///
/// The app deliberately avoids the firebase_core/firebase_auth plugins, so
/// this class performs the two requests it needs:
///  - exchange a custom token (minted by the `githubSignIn` function)
///  - refresh the ID token when it expires
///
/// The resulting ID token is what Firestore security rules check through
/// `request.auth`.
class FirebaseAuthService {
  final String apiKey;
  final CloudFunctionsClient _functions;

  String? _idToken;
  String? _refreshToken;
  DateTime? _expiresAt;

  FirebaseAuthService({
    required this.apiKey,
    required CloudFunctionsClient functions,
  }) : _functions = functions;

  bool get isSignedIn => _refreshToken != null || _idToken != null;

  /// Returns a valid Firebase ID token, refreshing it when necessary.
  Future<String?> getIdToken() async {
    if (_idToken != null &&
        _expiresAt != null &&
        DateTime.now().isBefore(_expiresAt!)) {
      return _idToken;
    }
    if (_refreshToken != null) {
      await _refresh();
      return _idToken;
    }
    return null;
  }

  /// Signs in to Firebase using a GitHub access token.
  ///
  /// The `githubSignIn` cloud function verifies the GitHub token and returns a
  /// Firebase custom token, which is then exchanged for an ID token.
  Future<String?> signInWithGithub(String githubToken) async {
    final result = await _functions.call(
      'githubSignIn',
      data: {'githubToken': githubToken},
    );
    final customToken = result['customToken'] as String?;
    if (customToken == null || customToken.isEmpty) {
      throw Exception('githubSignIn did not return a custom token');
    }
    return _signInWithCustomToken(customToken);
  }

  Future<String?> _signInWithCustomToken(String customToken) async {
    final response = await http.post(
      Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=$apiKey',
      ),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'token': customToken, 'returnSecureToken': true}),
    );

    if (response.statusCode != 200) {
      debugPrint('FirebaseAuth: custom token sign-in failed: ${response.body}');
      throw Exception('Firebase sign-in failed (${response.statusCode})');
    }

    _storeTokens(jsonDecode(response.body) as Map<String, dynamic>);
    return _idToken;
  }

  Future<void> _refresh() async {
    final refreshToken = _refreshToken;
    if (refreshToken == null) return;

    final response = await http.post(
      Uri.parse('https://securetoken.googleapis.com/v1/token?key=$apiKey'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {'grant_type': 'refresh_token', 'refresh_token': refreshToken},
    );

    if (response.statusCode != 200) {
      debugPrint('FirebaseAuth: token refresh failed: ${response.body}');
      signOut();
      return;
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    _idToken = data['id_token'] as String?;
    _refreshToken = data['refresh_token'] as String? ?? refreshToken;
    _expiresAt = DateTime.now().add(
      Duration(seconds: int.tryParse('${data['expires_in']}') ?? 3600),
    );
  }

  void _storeTokens(Map<String, dynamic> data) {
    _idToken = data['idToken'] as String?;
    _refreshToken = data['refreshToken'] as String?;
    final expiresIn = int.tryParse('${data['expiresIn']}') ?? 3600;
    // Refresh a minute early to avoid using an expired token.
    _expiresAt = DateTime.now().add(
      Duration(seconds: expiresIn > 60 ? expiresIn - 60 : expiresIn),
    );
  }

  void signOut() {
    _idToken = null;
    _refreshToken = null;
    _expiresAt = null;
  }
}

final firebaseAuthServiceProvider = Provider<FirebaseAuthService>((ref) {
  return FirebaseAuthService(
    apiKey: DefaultFirebaseOptions.currentPlatform.apiKey,
    functions: ref.watch(cloudFunctionsClientProvider),
  );
});
