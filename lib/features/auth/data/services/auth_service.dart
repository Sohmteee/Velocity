import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/features/auth/domain/models/user_model.dart';

class AuthService {
  // Mock user for testing
  User? _currentUser;

  Stream<User?> get authStateChanges async* {
    yield _currentUser;
  }

  User? get currentUser => _currentUser;

  Future<void> signInWithGithub() async {
    // Simulate a successful login
    await Future.delayed(const Duration(seconds: 1));
    _currentUser = User(
      uid: 'mock_user_123',
      email: 'test@example.com',
      displayName: 'Test User',
      photoURL: '', // Empty for now, or use a placeholder URL
    );
  }

  Future<void> signOut() async {
    _currentUser = null;
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});
