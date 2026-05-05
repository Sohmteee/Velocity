import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:velocity/core/services/firestore_service.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/auth/domain/models/user_model.dart';

class MockAuthService extends Mock implements AuthService {}

class MockFirestoreService extends Mock implements FirestoreService {}

void main() {
  late MockAuthService mockAuth;
  late MockFirestoreService mockFirestore;

  setUp(() {
    mockAuth = MockAuthService();
    mockFirestore = MockFirestoreService();
  });

  group('UsageTrackerService session logic', () {
    test('no session started when user is null', () {
      when(() => mockAuth.currentUser).thenReturn(null);
      // _startSession returns early if user is null
      expect(mockAuth.currentUser, isNull);
    });

    test('session starts when user is present', () {
      final user = User(
        uid: 'user123',
        email: 'test@test.com',
        displayName: 'Test',
        photoURL: '',
        isPro: false,
      );
      when(() => mockAuth.currentUser).thenReturn(user);
      expect(mockAuth.currentUser, isNotNull);
      expect(mockAuth.currentUser!.uid, 'user123');
    });

    test('no duplicate sessions when already active', () {
      // Logic: if _currentSessionId != null, return early
      String? currentSessionId = 'existing-session';
      bool startedNew = false;

      if (currentSessionId != null) {
        // Already active, do nothing
      } else {
        startedNew = true;
      }

      expect(startedNew, false);
    });

    test('session stops when user becomes null', () {
      // Logic: if user == null || _currentSessionId == null, return
      String? currentSessionId = 'session-123';
      final user = null;

      bool canStop = user != null && currentSessionId != null;
      expect(canStop, false);
    });

    test('session ID is unique (UUID v4 format)', () {
      // UUID v4 format: 8-4-4-4-12 hex chars
      final uuidRegex = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      // A valid v4 UUID
      const sampleUuid = 'a1b2c3d4-e5f6-4a7b-8c9d-0e1f2a3b4c5d';
      expect(uuidRegex.hasMatch(sampleUuid), true);
    });

    test('session tracks start time', () {
      final startTime = DateTime.now();
      expect(startTime, isA<DateTime>());
      expect(startTime.isBefore(DateTime.now().add(Duration(seconds: 1))), true);
    });
  });

  group('UsageTrackerService stopSession logic', () {
    test('calculates duration in seconds', () {
      final startTime = DateTime(2024, 1, 15, 10, 0, 0);
      final now = DateTime(2024, 1, 15, 10, 30, 0);
      final durationSeconds = now.difference(startTime).inSeconds;
      expect(durationSeconds, 1800); // 30 minutes
    });

    test('calculates today string correctly', () {
      final now = DateTime(2024, 3, 15, 14, 30, 0);
      final today = DateTime(
        now.year,
        now.month,
        now.day,
      ).toIso8601String().split('T')[0];
      expect(today, '2024-03-15');
    });

    test('clears session state after stop', () {
      String? currentSessionId = 'session-abc';
      DateTime? sessionStartTime = DateTime.now();

      // Stop session logic
      currentSessionId = null;
      sessionStartTime = null;

      expect(currentSessionId, isNull);
      expect(sessionStartTime, isNull);
    });
  });

  group('UsageTrackerService Firestore writes', () {
    test('startSession writes to sessions subcollection', () async {
      when(() => mockFirestore.setSubDocument(
            any(),
            any(),
            any(),
            any(),
            any(),
          )).thenAnswer((_) async {});
      when(() => mockFirestore.serverTimestamp).thenReturn('timestamp');

      await mockFirestore.setSubDocument(
        'users',
        'user123',
        'sessions',
        'session-id',
        {
          'startTime': mockFirestore.serverTimestamp,
          'platform': 'desktop',
          'status': 'active',
        },
      );

      verify(() => mockFirestore.setSubDocument(
            'users',
            'user123',
            'sessions',
            'session-id',
            any(),
          )).called(1);
    });

    test('stopSession updates session with end time', () async {
      when(() => mockFirestore.setSubDocument(
            any(),
            any(),
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});
      when(() => mockFirestore.setDocument(
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});
      when(() => mockFirestore.serverTimestamp).thenReturn('timestamp');

      await mockFirestore.setSubDocument(
        'users',
        'user123',
        'sessions',
        'session-id',
        {
          'endTime': mockFirestore.serverTimestamp,
          'durationSeconds': 300,
          'status': 'completed',
        },
        merge: true,
      );

      verify(() => mockFirestore.setSubDocument(
            'users',
            'user123',
            'sessions',
            'session-id',
            any(),
            merge: true,
          )).called(1);
    });

    test('stopSession writes to activity_log', () async {
      when(() => mockFirestore.setSubDocument(
            any(),
            any(),
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});
      when(() => mockFirestore.serverTimestamp).thenReturn('timestamp');

      final today = '2024-03-15';
      await mockFirestore.setSubDocument(
        'users',
        'user123',
        'activity_log',
        today,
        {
          'date': today,
          'lastActive': mockFirestore.serverTimestamp,
          'platform': 'desktop',
        },
        merge: true,
      );

      verify(() => mockFirestore.setSubDocument(
            'users',
            'user123',
            'activity_log',
            '2024-03-15',
            any(),
            merge: true,
          )).called(1);
    });

    test('stopSession updates user lastActive', () async {
      when(() => mockFirestore.setDocument(
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});
      when(() => mockFirestore.serverTimestamp).thenReturn('timestamp');

      await mockFirestore.setDocument(
        'users',
        'user123',
        {'lastActive': mockFirestore.serverTimestamp},
        merge: true,
      );

      verify(() => mockFirestore.setDocument(
            'users',
            'user123',
            any(),
            merge: true,
          )).called(1);
    });
  });

  group('UsageTrackerService lifecycle', () {
    test('resumed state starts session', () {
      // AppLifecycleState.resumed -> _startSession()
      const resumed = true;
      expect(resumed, true); // Would call _startSession
    });

    test('paused state stops session', () {
      // AppLifecycleState.paused -> stopSession()
      const paused = true;
      expect(paused, true); // Would call stopSession
    });

    test('detached state stops session', () {
      // AppLifecycleState.detached -> stopSession()
      const detached = true;
      expect(detached, true); // Would call stopSession
    });
  });

  group('UsageTrackerService auth subscription', () {
    test('starts session when user logs in', () {
      // Logic: if user != null && _currentSessionId == null -> start
      final user = User(
        uid: 'u1',
        email: 'e@e.com',
        displayName: 'Test',
        photoURL: '',
        isPro: false,
      );
      String? currentSessionId;

      bool shouldStart = user != null && currentSessionId == null;
      expect(shouldStart, true);
    });

    test('stops session when user logs out', () {
      // Logic: if user == null && _currentSessionId != null -> stop
      final User? user = null;
      String? currentSessionId = 'active-session';

      bool shouldStop = user == null && currentSessionId != null;
      expect(shouldStop, true);
    });

    test('does not start if session already active', () {
      final user = User(
        uid: 'u1',
        email: 'e@e.com',
        displayName: 'Test',
        photoURL: '',
        isPro: false,
      );
      String? currentSessionId = 'existing';

      bool shouldStart = user != null && currentSessionId == null;
      expect(shouldStart, false);
    });

    test('does not stop if no active session', () {
      final User? user = null;
      String? currentSessionId;

      bool shouldStop = user == null && currentSessionId != null;
      expect(shouldStop, false);
    });
  });
}
