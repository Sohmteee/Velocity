import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:velocity/core/services/firebase_auth_service.dart';
import 'package:velocity/core/services/firestore_service.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';

class MockGitHubAuthService extends Mock implements GitHubAuthService {}

class MockGitHubApiService extends Mock implements GitHubApiService {}

class MockFirestoreService extends Mock implements FirestoreService {}

class MockFirebaseAuthService extends Mock implements FirebaseAuthService {}

void main() {
  late MockGitHubAuthService mockAuth;
  late MockGitHubApiService mockApi;
  late MockFirestoreService mockFirestore;
  late MockFirebaseAuthService mockFirebaseAuth;

  setUp(() {
    mockAuth = MockGitHubAuthService();
    mockApi = MockGitHubApiService();
    mockFirestore = MockFirestoreService();
    mockFirebaseAuth = MockFirebaseAuthService();
    when(() => mockAuth.getAccessToken()).thenAnswer((_) async => null);
  });

  /// Helper: create an AuthService and wait for its async constructor
  /// (_checkAuthStatus) to settle before returning.
  Future<AuthService> createService() async {
    final service = AuthService(
      mockAuth,
      mockApi,
      mockFirestore,
      mockFirebaseAuth,
    );
    // Give the fire-and-forget _checkAuthStatus() time to finish.
    await Future.delayed(const Duration(milliseconds: 150));
    return service;
  }

  group('AuthService construction', () {
    test('creates instance and checks auth status', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => false);

      final service = await createService();
      expect(service, isA<AuthService>());
      service.dispose();
    });

    test('initial currentUser is null before auth resolves', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => false);

      final service = await createService();
      expect(service.currentUser, isNull);
      service.dispose();
    });
  });

  group('AuthService.authStateChanges', () {
    test('emits null when not authenticated', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => false);

      final service = AuthService(
        mockAuth,
        mockApi,
        mockFirestore,
        mockFirebaseAuth,
      );

      final user = await service.authStateChanges.first;
      expect(user, isNull);
      service.dispose();
    });

    test('emits User when authenticated with profile', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => true);
      when(() => mockApi.getUserProfile()).thenAnswer((_) async => {
            'id': 12345,
            'login': 'testuser',
            'name': 'Test User',
            'email': 'test@example.com',
            'avatar_url': 'https://avatar.url',
            'html_url': 'https://github.com/testuser',
            'public_repos': 10,
            'followers': 5,
            'following': 3,
          });
      when(() => mockFirestore.getDocument('users', '12345'))
          .thenAnswer((_) async => {'isPro': false});
      when(() => mockFirestore.getDocument('subscriptions', '12345'))
          .thenAnswer((_) async => null);
      when(() => mockFirestore.setDocument(
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});
      when(() => mockFirestore.setSubDocument(
            any(),
            any(),
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});

      final service = AuthService(
        mockAuth,
        mockApi,
        mockFirestore,
        mockFirebaseAuth,
      );

      final user = await service.authStateChanges.first;
      expect(user, isNotNull);
      expect(user!.uid, '12345');
      expect(user.displayName, 'Test User');
      expect(user.email, 'test@example.com');
      service.dispose();
    });
  });

  group('AuthService._checkAuthStatus', () {
    test('sets user to null when not authenticated', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => false);

      final service = await createService();
      expect(service.currentUser, isNull);
      service.dispose();
    });

    test('creates User from GitHub profile', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => true);
      when(() => mockApi.getUserProfile()).thenAnswer((_) async => {
            'id': 999,
            'login': 'dev',
            'name': 'Developer',
            'email': 'dev@code.com',
            'avatar_url': 'https://img.com/avatar',
            'html_url': 'https://github.com/dev',
            'public_repos': 20,
            'followers': 100,
            'following': 50,
          });
      when(() => mockFirestore.getDocument('users', '999'))
          .thenAnswer((_) async => {'isPro': true});
      when(() => mockFirestore.getDocument('subscriptions', '999'))
          .thenAnswer((_) async => {
                'planCode': 'PLN_monthly',
                'paystackSubscriptionCode': 'SUB_abc',
                'planType': 'monthly',
                'status': 'active',
                'nextChargeDate': '2025-02-01T00:00:00Z',
              });
      when(() => mockFirestore.setDocument(
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});
      when(() => mockFirestore.setSubDocument(
            any(),
            any(),
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});

      final service = await createService();

      final user = service.currentUser;
      expect(user, isNotNull);
      expect(user!.uid, '999');
      expect(user.displayName, 'Developer');
      expect(user.isPro, true);
      expect(user.planCode, 'PLN_monthly');
      expect(user.paystackSubscriptionCode, 'SUB_abc');
      expect(user.storedPlanType, 'monthly');
      expect(user.subscriptionStatus, 'active');
      service.dispose();
    });

    test('handles missing subscription document', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => true);
      when(() => mockApi.getUserProfile()).thenAnswer((_) async => {
            'id': 123,
            'login': 'user',
            'name': null,
            'email': null,
            'avatar_url': '',
            'html_url': '',
            'public_repos': 0,
            'followers': 0,
            'following': 0,
          });
      when(() => mockFirestore.getDocument('users', '123'))
          .thenAnswer((_) async => null);
      when(() => mockFirestore.getDocument('subscriptions', '123'))
          .thenAnswer((_) async => null);
      when(() => mockFirestore.setDocument(
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});
      when(() => mockFirestore.setSubDocument(
            any(),
            any(),
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});

      final service = await createService();

      final user = service.currentUser;
      expect(user, isNotNull);
      expect(user!.isPro, false);
      expect(user.planCode, isNull);
      service.dispose();
    });

    test('handles error in subscription fetch', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => true);
      when(() => mockApi.getUserProfile()).thenAnswer((_) async => {
            'id': 123,
            'login': 'user',
            'name': 'User',
            'email': 'user@test.com',
            'avatar_url': '',
            'html_url': '',
            'public_repos': 0,
            'followers': 0,
            'following': 0,
          });
      when(() => mockFirestore.getDocument('users', '123'))
          .thenAnswer((_) async => {'isPro': false});
      when(() => mockFirestore.getDocument('subscriptions', '123'))
          .thenThrow(Exception('Network error'));
      when(() => mockFirestore.setDocument(
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});
      when(() => mockFirestore.setSubDocument(
            any(),
            any(),
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});

      final service = await createService();

      // Should still have user, just without subscription info
      final user = service.currentUser;
      expect(user, isNotNull);
      expect(user!.uid, '123');
      expect(user.planCode, isNull);
      service.dispose();
    });

    test('uses isPremium as fallback for isPro', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => true);
      when(() => mockApi.getUserProfile()).thenAnswer((_) async => {
            'id': 100,
            'login': 'legacy',
            'name': 'Legacy User',
            'email': 'legacy@test.com',
            'avatar_url': '',
            'html_url': '',
            'public_repos': 0,
            'followers': 0,
            'following': 0,
          });
      when(() => mockFirestore.getDocument('users', '100'))
          .thenAnswer((_) async => {'isPremium': true}); // Legacy field
      when(() => mockFirestore.getDocument('subscriptions', '100'))
          .thenAnswer((_) async => null);
      when(() => mockFirestore.setDocument(
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});
      when(() => mockFirestore.setSubDocument(
            any(),
            any(),
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});

      final service = await createService();

      expect(service.currentUser!.isPro, true);
      service.dispose();
    });

    test('falls back to login when name is null', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => true);
      when(() => mockApi.getUserProfile()).thenAnswer((_) async => {
            'id': 200,
            'login': 'mylogin',
            'name': null,
            'email': null,
            'avatar_url': '',
            'html_url': '',
            'public_repos': 0,
            'followers': 0,
            'following': 0,
          });
      when(() => mockFirestore.getDocument('users', '200'))
          .thenAnswer((_) async => null);
      when(() => mockFirestore.getDocument('subscriptions', '200'))
          .thenAnswer((_) async => null);
      when(() => mockFirestore.setDocument(
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});
      when(() => mockFirestore.setSubDocument(
            any(),
            any(),
            any(),
            any(),
            any(),
            merge: any(named: 'merge'),
          )).thenAnswer((_) async {});

      final service = await createService();

      expect(service.currentUser!.displayName, 'mylogin');
      service.dispose();
    });
  });

  group('AuthService.signOut', () {
    test('clears current user and calls auth signOut', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => false);
      when(() => mockAuth.signOut()).thenAnswer((_) async {});

      final service = await createService();

      await service.signOut();
      expect(service.currentUser, isNull);
      verify(() => mockAuth.signOut()).called(1);
      service.dispose();
    });
  });

  group('AuthService.dispose', () {
    test('disposes without error', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => false);

      final service = await createService();
      expect(() => service.dispose(), returnsNormally);
    });
  });

  group('AuthService.signInWithGithub', () {
    test('throws when token acquisition succeeds but profile check fails', () async {
      // First call (constructor) returns false, then signIn re-checks
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => false);

      final service = await createService();

      // After the token is acquired, _checkAuthStatus is called again
      // but isAuthenticated still returns false → user remains null → throws
      await expectLater(
        service.signInWithGithub(acquireToken: () async => 'token123'),
        throwsA(isA<Exception>()),
      );
      service.dispose();
    });

    test('does nothing when token acquisition returns null', () async {
      when(() => mockAuth.isAuthenticated()).thenAnswer((_) async => false);

      final service = await createService();

      await service.signInWithGithub(acquireToken: () async => null);
      expect(service.currentUser, isNull);
      service.dispose();
    });
  });
}
