import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:velocity/core/services/firestore_service.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';

final usageTrackerServiceProvider = Provider<UsageTrackerService>((ref) {
  final authService = ref.watch(authServiceProvider);
  final firestoreService = ref.watch(firestoreServiceProvider);
  return UsageTrackerService(authService, firestoreService);
});

/// Tracks user sessions with minimal Firestore writes.
/// Only writes on session start and session stop (2 writes per session).
class UsageTrackerService with WidgetsBindingObserver {
  final AuthService _authService;
  final FirestoreService _firestore;
  final Uuid _uuid = const Uuid();

  String? _currentSessionId;
  DateTime? _sessionStartTime;
  StreamSubscription? _authSubscription;

  UsageTrackerService(this._authService, this._firestore);

  void init() {
    WidgetsBinding.instance.addObserver(this);

    // Try to start session immediately if user is already logged in
    _startSession();

    // Also listen for auth state changes to start session when user logs in
    _authSubscription = _authService.authStateChanges.listen((user) {
      if (user != null && _currentSessionId == null) {
        debugPrint('UsageTracker: User logged in, starting session');
        _startSession();
      } else if (user == null && _currentSessionId != null) {
        debugPrint('UsageTracker: User logged out, stopping session');
        _stopSession();
      }
    });
  }

  void dispose() {
    _authSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _stopSession();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startSession();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _stopSession();
    }
  }

  /// Start a new session - writes once to Firestore
  Future<void> _startSession() async {
    final user = _authService.currentUser;
    if (user == null) return;

    if (_currentSessionId != null) return; // Session already active

    _currentSessionId = _uuid.v4();
    _sessionStartTime = DateTime.now();

    debugPrint('UsageTracker: Starting session $_currentSessionId');

    try {
      // Single write: Create session document
      await _firestore
          .setSubDocument('users', user.uid, 'sessions', _currentSessionId!, {
            'startTime': _firestore.serverTimestamp,
            'platform': 'desktop',
            'status': 'active',
          });
    } catch (e) {
      debugPrint('UsageTracker: Error starting session: $e');
    }
  }

  /// Stop the current session - writes once to Firestore
  Future<void> _stopSession() async {
    final user = _authService.currentUser;
    if (user == null ||
        _currentSessionId == null ||
        _sessionStartTime == null) {
      return;
    }

    debugPrint('UsageTracker: Stopping session $_currentSessionId');

    try {
      final now = DateTime.now();
      final durationSeconds = now.difference(_sessionStartTime!).inSeconds;
      final today = DateTime(
        now.year,
        now.month,
        now.day,
      ).toIso8601String().split('T')[0];

      // Write 1: Update session with end time and duration
      await _firestore
          .setSubDocument('users', user.uid, 'sessions', _currentSessionId!, {
            'endTime': _firestore.serverTimestamp,
            'durationSeconds': durationSeconds,
            'status': 'completed',
          }, merge: true);

      // Write 2: Update daily activity log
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

      // Write 3: Update user's last active
      await _firestore.setDocument('users', user.uid, {
        'lastActive': _firestore.serverTimestamp,
      }, merge: true);
    } catch (e) {
      debugPrint('UsageTracker: Error stopping session: $e');
    }

    _currentSessionId = null;
    _sessionStartTime = null;
  }
}
