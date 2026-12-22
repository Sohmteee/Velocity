import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:velocity/core/services/cloud_functions_client.dart';
import 'package:velocity/core/services/firebase_auth_service.dart';
import 'package:velocity/core/services/flutterwave_service.dart';

class MockCloudFunctionsClient extends Mock implements CloudFunctionsClient {}

class MockFirebaseAuthService extends Mock implements FirebaseAuthService {}

void main() {
  late MockCloudFunctionsClient mockFunctions;
  late MockFirebaseAuthService mockAuth;
  late FlutterwaveService service;

  setUp(() {
    mockFunctions = MockCloudFunctionsClient();
    mockAuth = MockFirebaseAuthService();
    service = FlutterwaveService(functions: mockFunctions, auth: mockAuth);
  });

  group('FlutterwaveService construction', () {
    test('creates instance', () {
      expect(service, isA<FlutterwaveService>());
    });
  });

  group('FlutterwaveService requires sign-in', () {
    test('initializeTransaction throws without an ID token', () async {
      when(() => mockAuth.getIdToken()).thenAnswer((_) async => null);

      await expectLater(
        service.initializeTransaction(),
        throwsA(isA<Exception>()),
      );
    });

    test('cancelSubscription throws without an ID token', () async {
      when(() => mockAuth.getIdToken()).thenAnswer((_) async => null);

      await expectLater(
        service.cancelSubscription(),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('FlutterwaveService.initializeTransaction', () {
    test('calls createSubscriptionCheckout with plan options', () async {
      when(() => mockAuth.getIdToken()).thenAnswer((_) async => 'id-token');
      when(
        () => mockFunctions.call(
          'createSubscriptionCheckout',
          data: {'isYearly': true, 'isNigerian': false},
          idToken: 'id-token',
        ),
      ).thenAnswer(
        (_) async => {
          'authorization_url': 'https://checkout.flutterwave.com/abc',
          'reference': 'velocity_123_456',
        },
      );

      final result = await service.initializeTransaction(
        isYearly: true,
        isNigerian: false,
      );

      expect(result['authorization_url'], contains('flutterwave'));
      expect(result['reference'], startsWith('velocity_'));
      verify(
        () => mockFunctions.call(
          'createSubscriptionCheckout',
          data: {'isYearly': true, 'isNigerian': false},
          idToken: 'id-token',
        ),
      ).called(1);
    });
  });

  group('FlutterwaveService.cancelSubscription', () {
    test('maps a successful function result', () async {
      when(() => mockAuth.getIdToken()).thenAnswer((_) async => 'id-token');
      when(
        () => mockFunctions.call('cancelSubscription', idToken: 'id-token'),
      ).thenAnswer(
        (_) async => {'success': true, 'message': 'Subscription cancelled'},
      );

      final result = await service.cancelSubscription();

      expect(result['success'], true);
      expect(result['message'], 'Subscription cancelled');
    });

    test('maps a failed function result', () async {
      when(() => mockAuth.getIdToken()).thenAnswer((_) async => 'id-token');
      when(
        () => mockFunctions.call('cancelSubscription', idToken: 'id-token'),
      ).thenAnswer(
        (_) async => {'success': false, 'message': 'No subscription found'},
      );

      final result = await service.cancelSubscription();

      expect(result['success'], false);
      expect(result['message'], 'No subscription found');
    });
  });
}
