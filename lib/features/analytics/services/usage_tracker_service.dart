import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';

final usageTrackerServiceProvider = Provider<UsageTrackerService>((ref) {
  final authService = ref.watch(authServiceProvider);
  return UsageTrackerService(authService);
});

class UsageTrackerService with WidgetsBindingObserver {
  final AuthService _authService;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final Uuid _uuid = const Uuid();

  String? _currentSessionId;
  DateTime? _sessionStartTime;
  DateTime? _lastSyncTime;
  Timer? _heartbeatTimer;

  // Sync interval: 5 minutes
  static const Duration _syncInterval = Duration(minutes: 5);

  UsageTrackerService(this._authService);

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
      // 1. Create Session Document
      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('sessions')
          .doc(_currentSessionId)
          .set({
            'startTime': FieldValue.serverTimestamp(),
            'endTime': FieldValue.serverTimestamp(), // Initially same as start
            'platform': 'desktop',
            'durationSeconds': 0,
          });

      // 2. Start Heartbeat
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

      final batch = _firestore.batch();

      // 1. Update Session
      final sessionRef = _firestore
          .collection('users')
          .doc(user.uid)
          .collection('sessions')
          .doc(_currentSessionId);

      batch.update(sessionRef, {
        'endTime': FieldValue.serverTimestamp(),
        'durationSeconds': secondsSinceStart,
      });

      // 2. Update User Last Active
      final userRef = _firestore.collection('users').doc(user.uid);
      batch.update(userRef, {'lastActive': FieldValue.serverTimestamp()});

      // 3. Update Daily Activity Log
      final activityRef = userRef.collection('activity_log').doc(today);

      batch.set(activityRef, {
        'date': today,
        'lastUpdated': FieldValue.serverTimestamp(),
        'durationSeconds': FieldValue.increment(secondsSinceLastSync),
        'platform': 'desktop',
      }, SetOptions(merge: true));

      await batch.commit();
    } catch (e) {
      debugPrint('Error sending analytics heartbeat: $e');
    }
  }
}
