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

class UsageTrackerService with WidgetsBindingObserver {
  final AuthService _authService;
  final FirestoreService _firestore;
  final Uuid _uuid = const Uuid();

  String? _currentSessionId;
  DateTime? _sessionStartTime;
  DateTime? _lastSyncTime;
  Timer? _heartbeatTimer;

  // Sync interval: 5 minutes
  static const Duration _syncInterval = Duration(minutes: 5);

  UsageTrackerService(this._authService, this._firestore);

  void init() {
    WidgetsBinding.instance.addObserver(this);
    _startSession();
  }

  void dispose() {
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

  Future<void> _startSession() async {
    final user = _authService.currentUser;
    if (user == null) return;

    if (_currentSessionId != null) return; // Session already active

    _currentSessionId = _uuid.v4();
    _sessionStartTime = DateTime.now();
    _lastSyncTime = _sessionStartTime;

    debugPrint('Starting Analytics Session: $_currentSessionId');

    try {
      // Create Session Document
      await _firestore
          .setSubDocument('users', user.uid, 'sessions', _currentSessionId!, {
            'startTime': _firestore.serverTimestamp,
            'endTime': _firestore.serverTimestamp,
            'platform': 'desktop',
            'durationSeconds': 0,
          });

      // Start Heartbeat
      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(_syncInterval, (_) => _heartbeat());
    } catch (e) {
      debugPrint('Error starting analytics session: $e');
    }
  }

  Future<void> _stopSession() async {
    debugPrint('Stopping Analytics Session: $_currentSessionId');
    _heartbeatTimer?.cancel();
    await _heartbeat(); // Final sync
    _currentSessionId = null;
    _sessionStartTime = null;
    _lastSyncTime = null;
  }

  Future<void> _heartbeat() async {
    final user = _authService.currentUser;
    if (user == null ||
        _currentSessionId == null ||
        _sessionStartTime == null) {
      return;
    }

    try {
      final now = DateTime.now();
      final today = DateTime(
        now.year,
        now.month,
        now.day,
      ).toIso8601String().split('T')[0];

      final secondsSinceStart = now.difference(_sessionStartTime!).inSeconds;
      final secondsSinceLastSync = _lastSyncTime != null
          ? now.difference(_lastSyncTime!).inSeconds
          : 0;

      if (secondsSinceLastSync == 0) return; // Nothing to update

      _lastSyncTime = now;

      // 1. Update Session
      await _firestore.setSubDocument(
        'users',
        user.uid,
        'sessions',
        _currentSessionId!,
        {
          'endTime': _firestore.serverTimestamp,
          'durationSeconds': secondsSinceStart,
        },
        merge: true,
      );

      // 2. Update User Last Active
      await _firestore.setDocument('users', user.uid, {
        'lastActive': _firestore.serverTimestamp,
      }, merge: true);

      // 3. Update Daily Activity Log
      // Note: For HTTP, we approximate increment by fetching current value first
      final existingActivity = await _firestore.getDocument('users', user.uid);
      final currentDuration = existingActivity?['durationSeconds'] ?? 0;

      await _firestore
          .setSubDocument('users', user.uid, 'activity_log', today, {
            'date': today,
            'lastUpdated': _firestore.serverTimestamp,
            'durationSeconds': currentDuration + secondsSinceLastSync,
            'platform': 'desktop',
          }, merge: true);
    } catch (e) {
      debugPrint('Error sending analytics heartbeat: $e');
    }
  }
}
