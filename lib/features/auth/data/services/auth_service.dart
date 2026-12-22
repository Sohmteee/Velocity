import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/firebase_auth_service.dart';
import 'package:velocity/core/services/firestore_service.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/features/auth/domain/models/user_model.dart';

class AuthService {
  final GitHubAuthService _authService;
  final GitHubApiService _apiService;
  final FirestoreService _firestore;
  final FirebaseAuthService _firebaseAuth;

  User? _currentUser;
  final _authStateController = StreamController<User?>.broadcast();

  AuthService(
    this._authService,
    this._apiService,
    this._firestore,
    this._firebaseAuth,
  ) {
    _checkAuthStatus();
  }

  Stream<User?> get authStateChanges => _authStateController.stream;

  User? get currentUser => _currentUser;

  void _updateUser(User? user) {
    _currentUser = user;
    _authStateController.add(user);
  }

  /// Dispose resources. Call this on app shutdown.
  void dispose() {
    _authStateController.close();
  }

  Future<void> _checkAuthStatus() async {
    debugPrint('AuthService: Checking auth status...');
    final isAuthenticated = await _authService.isAuthenticated();
    debugPrint('AuthService: isAuthenticated = $isAuthenticated');
    if (isAuthenticated) {
      try {
        // Get GitHub Profile
        debugPrint('AuthService: Getting GitHub profile...');
        final profile = await _apiService.getUserProfile();
        if (profile != null) {
          debugPrint('AuthService: Got GitHub profile for ${profile['login']}');
          final uid = profile['id'].toString();

          // Sign in to Firebase Auth so Firestore security rules can identify
          // this user. The GitHub token is verified by the githubSignIn
          // cloud function, which returns a Firebase custom token for uid.
          final githubToken = await _authService.getAccessToken();
          if (githubToken != null) {
            try {
              await _firebaseAuth.signInWithGithub(githubToken);
            } catch (e) {
              debugPrint('AuthService: Firebase sign-in failed: $e');
            }
          }

          // Check Firestore for existing user data (check both isPro and legacy isPremium)
          final existingDoc = await _firestore.getDocument('users', uid);
          debugPrint(
            'AuthService: Firestore doc exists: ${existingDoc != null}',
          );
          debugPrint('AuthService: Firestore doc data: $existingDoc');

          // Support both new 'isPro' field and legacy 'isPremium' field
          // Ensure we get a boolean value
          final rawIsPro = existingDoc?['isPro'] ?? existingDoc?['isPremium'];
          final isPro = rawIsPro == true; // Explicitly convert to boolean
          debugPrint(
            'AuthService: Raw isPro value: $rawIsPro (type: ${rawIsPro.runtimeType})',
          );
          debugPrint('AuthService: Final isPro: $isPro');

          // Get subscription info from subscriptions collection (not from user doc)
          String? planCode;
          String? paystackSubscriptionCode;
          String? storedPlanType;
          DateTime? nextChargeDate;
          String? subscriptionStatus;

          try {
            final subscriptionDoc = await _firestore.getDocument(
              'subscriptions',
              uid,
            );
            if (subscriptionDoc != null) {
              // Safely convert map
              final subData = Map<String, dynamic>.from(subscriptionDoc as Map);
              planCode = subData['planCode'] as String?;
              paystackSubscriptionCode =
                  subData['paystackSubscriptionCode'] as String?;
              storedPlanType = subData['planType'] as String?;
              subscriptionStatus = subData['status'] as String?;
              final nextDateStr = subData['nextChargeDate'] as String?;
              if (nextDateStr != null) {
                nextChargeDate = DateTime.tryParse(nextDateStr);
              }
              debugPrint('AuthService: Subscription data: $subData');
            }
          } catch (e) {
            debugPrint('AuthService: Error fetching subscription: $e');
          }

          final user = User(
            uid: uid,
            email: profile['email'] ?? '',
            displayName: profile['name'] ?? profile['login'] ?? 'User',
            photoURL: profile['avatar_url'] ?? '',
            isPro: isPro,
            publicRepos: profile['public_repos'] as int?,
            followers: profile['followers'] as int?,
            following: profile['following'] as int?,
            githubProfileUrl: profile['html_url'] as String?,
            planCode: planCode,
            paystackSubscriptionCode: paystackSubscriptionCode,
            storedPlanType: storedPlanType,
            nextChargeDate: nextChargeDate,
            subscriptionStatus: subscriptionStatus,
          );

          _updateUser(user);

          // Sync to Firestore (uses HTTP on Windows, native on other platforms)
          debugPrint('AuthService: Syncing to Firestore...');
          await _syncUserToFirestore(user, profile);
          debugPrint('AuthService: Firestore sync complete');
        }
      } catch (e) {
        debugPrint('Auth Check Error: $e');
        if (_currentUser == null) {
          await _authService.signOut();
          _updateUser(null);
        }
      }
    } else {
      debugPrint('AuthService: Not authenticated, setting user to null');
      _updateUser(null);
    }
  }

  /// Sign in to GitHub.
  ///
  /// [acquireToken] is the UI-driven token acquisition (typically the device
  /// flow dialog). When omitted, falls back to the legacy localhost OAuth
  /// callback for backward compatibility — but new callers should pass it.
  Future<void> signInWithGithub({
    Future<String?> Function()? acquireToken,
  }) async {
    try {
      final token = await acquireToken?.call();
      if (token != null) {
        debugPrint('AuthService: token acquired, checking auth status...');
        await _checkAuthStatus();
        if (_currentUser == null) {
          debugPrint('AuthService: _currentUser is still null after _checkAuthStatus()');
          throw Exception('Failed to retrieve user profile after successful authentication');
        }
      } else {
        debugPrint('AuthService: token acquisition returned null (cancelled?)');
      }
    } catch (e) {
      debugPrint('Sign In Error: $e');
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _firebaseAuth.signOut();
    _updateUser(null);
  }

  Future<void> _syncUserToFirestore(
    User user,
    Map<String, dynamic> profile,
  ) async {
    try {
      final now = DateTime.now();
      final today = DateTime(
        now.year,
        now.month,
        now.day,
      ).toIso8601String().split('T')[0];

      // Only store essential user data (no GitHub stats like followers/following/publicRepos)
      // Note: isPro is NOT set here - it's only set by Cloud Functions (Admin SDK)
      // after successful payment webhook
      final Map<String, dynamic> userData = {
        'uid': user.uid,
        'email': user.email,
        'emailLower':
            user.email?.toLowerCase() ??
            '',
        'displayName': user.displayName,
        'photoURL': user.photoURL,
        'githubProfileUrl': profile['html_url'],
        'lastActive': _firestore.serverTimestamp,
      };

      // Update User Profile
      await _firestore.setDocument('users', user.uid, userData, merge: true);

      // Track Daily Retention
      await _firestore.setSubDocument(
        'users',
        user.uid,
        'activity_log',
        today,
        {
          'date': today,
          'lastActive': _firestore.serverTimestamp,
          'platform': 'desktop',
        },
        merge: true,
      );
    } catch (e) {
      debugPrint('Firestore Sync Error: $e');
    }
  }

  Future<void> updateProStatus(bool isPro) async {
    if (_currentUser == null) return;
    try {
      await _firestore.setDocument('users', _currentUser!.uid, {
        'isPro': isPro,
      }, merge: true);
    } catch (e) {
      debugPrint('Error updating pro status: $e');
    }
  }

  /// Refresh Pro status from Firestore
  /// Call this after payment to check if server has updated the status
  Future<bool> refreshProStatusFromFirestore() async {
    if (_currentUser == null) return false;

    try {
      final doc = await _firestore.getDocument('users', _currentUser!.uid);
      if (doc != null) {
        final rawIsPro = doc['isPro'] ?? doc['isPremium'] ?? false;
        final isPro = rawIsPro == true;

        debugPrint('AuthService: Refreshed Pro status from Firestore: $isPro');

        if (isPro != _currentUser!.isPro) {
          final updatedUser = User(
            uid: _currentUser!.uid,
            email: _currentUser!.email,
            displayName: _currentUser!.displayName,
            photoURL: _currentUser!.photoURL,
            isPro: isPro,
            publicRepos:
                doc['publicRepos'] as int? ?? _currentUser!.publicRepos,
            followers: doc['followers'] as int? ?? _currentUser!.followers,
            following: doc['following'] as int? ?? _currentUser!.following,
            githubProfileUrl:
                doc['githubProfileUrl'] as String? ??
                _currentUser!.githubProfileUrl,
          );
          _updateUser(updatedUser);
        }
        return isPro;
      }
    } catch (e) {
      debugPrint('Error refreshing Pro status: $e');
    }
    return _currentUser?.isPro ?? false;
  }

  /// Start polling for Pro status changes
  /// Used after payment to wait for webhook to update Firestore
  /// Returns true when Pro status becomes true, or after timeout
  Future<bool> waitForProActivation({
    Duration timeout = const Duration(seconds: 30),
    Duration pollInterval = const Duration(seconds: 2),
  }) async {
    if (_currentUser == null) return false;

    final startTime = DateTime.now();

    while (DateTime.now().difference(startTime) < timeout) {
      final isPro = await refreshProStatusFromFirestore();
      if (isPro) {
        debugPrint('AuthService: Pro status activated via webhook!');
        return true;
      }
      await Future.delayed(pollInterval);
    }

    debugPrint('AuthService: Pro activation timeout');
    return false;
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  final authService = ref.watch(gitHubAuthServiceProvider);
  final apiService = ref.watch(gitHubApiServiceProvider);
  final firestoreService = ref.watch(firestoreServiceProvider);
  final firebaseAuth = ref.watch(firebaseAuthServiceProvider);
  return AuthService(authService, apiService, firestoreService, firebaseAuth);
});
