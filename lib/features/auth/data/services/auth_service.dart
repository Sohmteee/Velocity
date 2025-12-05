import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide User;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/features/auth/domain/models/user_model.dart';

class AuthService {
  final GitHubAuthService _authService;
  final GitHubApiService _apiService;
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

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
        // 1. Get GitHub Profile
        final profile = await _apiService.getUserProfile();

        // Wait for Firebase to restore auth state
        await _firebaseAuth.authStateChanges().first;

        // 2. Ensure Firebase is signed in
        if (_firebaseAuth.currentUser == null) {
          final token = await _authService.getAccessToken();
          if (token != null) {
            final credential = GithubAuthProvider.credential(token);
            await _firebaseAuth.signInWithCredential(credential);
          }
        }

        if (profile != null) {
          final user = User(
            uid: profile['id'].toString(),
            email: profile['email'] ?? '',
            displayName: profile['name'] ?? profile['login'] ?? 'User',
            photoURL: profile['avatar_url'] ?? '',
          );

          _updateUser(user);

          // 3. Sync to Firestore
          await _syncUserToFirestore(user, profile);
        }
      } catch (e) {
        // Token might be invalid or Firebase error
        print('Auth Check Error: $e');
        // Don't sign out immediately on error to avoid bad UX if offline
        if (_currentUser == null) {
          await _authService.signOut();
          await _firebaseAuth.signOut();
          _updateUser(null);
        }
      }
    } else {
      _updateUser(null);
    }
  }

  Future<void> signInWithGithub() async {
    try {
      final token = await _authService.authenticate();
      if (token != null) {
        // Sign in to Firebase with the token
        final credential = GithubAuthProvider.credential(token);
        await _firebaseAuth.signInWithCredential(credential);

        await _checkAuthStatus();
        if (_currentUser == null) {
          throw Exception('Failed to retrieve user profile');
        }
      }
    } catch (e) {
      print('Sign In Error: $e');
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    await _firebaseAuth.signOut();
    _updateUser(null);
  }

  Future<void> _syncUserToFirestore(
    User user,
    Map<String, dynamic> profile,
  ) async {
    try {
      final userDoc = _firestore.collection('users').doc(user.uid);
      final docSnapshot = await userDoc.get();
      final now = DateTime.now();
      final today = DateTime(
        now.year,
        now.month,
        now.day,
      ).toIso8601String().split('T')[0];

      final Map<String, dynamic> userData = {
        'uid': user.uid,
        'email': user.email,
        'displayName': user.displayName,
        'photoURL': user.photoURL,
        'lastSeen': FieldValue.serverTimestamp(),
        'githubProfileUrl': profile['html_url'],
        'publicRepos': profile['public_repos'],
        'followers': profile['followers'],
        'following': profile['following'],
      };

      if (!docSnapshot.exists) {
        // New user: Initialize isPremium to false
        userData['isPremium'] = false;
      }
      // If user exists, we don't include 'isPremium' in userData, so it won't be overwritten.

      // Update User Profile
      await userDoc.set(userData, SetOptions(merge: true));

      // Track Daily Retention
      final activityDoc = userDoc.collection('activity_log').doc(today);
      await activityDoc.set({
        'date': today,
        'lastActive': FieldValue.serverTimestamp(),
        'platform': 'desktop', // Since this is a desktop app
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore Sync Error: $e');
      // Non-blocking error, don't crash app
    }
  }

  Future<void> updatePremiumStatus(bool isPremium) async {
    if (_currentUser == null) return;
    try {
      await _firestore.collection('users').doc(_currentUser!.uid).set({
        'isPremium': isPremium,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error updating premium status: $e');
    }
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  final authService = ref.watch(gitHubAuthServiceProvider);
  final apiService = ref.watch(gitHubApiServiceProvider);
  return AuthService(authService, apiService);
});
