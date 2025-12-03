import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signInWithGitHub() async {
    try {
      GithubAuthProvider githubProvider = GithubAuthProvider();

      if (kIsWeb) {
        return await _auth.signInWithPopup(githubProvider);
      } else {
        // For desktop/mobile
        return await _auth.signInWithProvider(githubProvider);
      }
    } catch (e) {
      debugPrint('Error signing in with GitHub: $e');
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}
