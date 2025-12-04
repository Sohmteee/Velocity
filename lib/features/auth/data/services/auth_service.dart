import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/features/auth/domain/models/user_model.dart';

class AuthService {
  final GitHubAuthService _authService;
  final GitHubApiService _apiService;
  User? _currentUser;
  final _authStateController = StreamController<User?>.broadcast();

  AuthService(this._authService, this._apiService) {
    _checkAuthStatus();
  }

  Stream<User?> get authStateChanges => _authStateController.stream;

  User? get currentUser => _currentUser;

  void _updateUser(User? user) {
    _currentUser = user;
    _authStateController.add(user);
  }

  Future<void> _checkAuthStatus() async {
    final isAuthenticated = await _authService.isAuthenticated();
    if (isAuthenticated) {
      try {
        final profile = await _apiService.getUserProfile();
        if (profile != null) {
          _updateUser(
            User(
              uid: profile['id'].toString(),
              email: profile['email'] ?? '',
              displayName: profile['name'] ?? profile['login'] ?? 'User',
              photoURL: profile['avatar_url'] ?? '',
            ),
          );
        }
      } catch (e) {
        // Token might be invalid
        await _authService.signOut();
        _updateUser(null);
      }
    } else {
      _updateUser(null);
    }
  }

  Future<void> signInWithGithub() async {
    final token = await _authService.authenticate();
    if (token != null) {
      await _checkAuthStatus();
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _updateUser(null);
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  final authService = ref.watch(gitHubAuthServiceProvider);
  final apiService = ref.watch(gitHubApiServiceProvider);
  return AuthService(authService, apiService);
});
