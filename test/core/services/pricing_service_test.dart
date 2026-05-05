import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:velocity/core/services/firestore_service.dart';
import 'package:velocity/core/services/pricing_service.dart';
import 'package:velocity/features/settings/domain/models/pricing_data.dart';

class MockFirestoreService extends Mock implements FirestoreService {}

void main() {
  late MockFirestoreService mockFirestore;
  late PricingService service;

  setUp(() {
    mockFirestore = MockFirestoreService();
    service = PricingService(mockFirestore);
  });

  group('PricingService construction', () {
    test('creates instance with FirestoreService', () {
      expect(service, isA<PricingService>());
    });
  });

  group('PricingService.getPricing', () {
    test('returns PricingData when document exists', () async {
      when(() => mockFirestore.getDocument('settings', 'pricing'))
          .thenAnswer((_) async => {
                'ngn_price': 2000,
                'usd_price': 5,
                'yearly_ngn_price': 20000,
                'yearly_usd_price': 50,
              });

      final result = await service.getPricing();
      expect(result, isA<PricingData>());
      expect(result.ngnPrice, 2000);
      expect(result.usdPrice, 5);
      expect(result.yearlyNgnPrice, 20000);
      expect(result.yearlyUsdPrice, 50);
    });

    test('throws when document is null', () async {
      when(() => mockFirestore.getDocument('settings', 'pricing'))
          .thenAnswer((_) async => null);

      expect(
        () => service.getPricing(),
        throwsA(isA<Exception>()),
      );
    });

    test('exception message mentions pricing not found', () async {
      when(() => mockFirestore.getDocument('settings', 'pricing'))
          .thenAnswer((_) async => null);

      try {
        await service.getPricing();
        fail('Should have thrown');
      } catch (e) {
        expect(e.toString(), contains('Pricing data not found'));
      }
    });

    test('rethrows errors from Firestore', () async {
      when(() => mockFirestore.getDocument('settings', 'pricing'))
          .thenThrow(Exception('Network error'));

      expect(
        () => service.getPricing(),
        throwsA(isA<Exception>()),
      );
    });

    test('rethrows with original error message', () async {
      when(() => mockFirestore.getDocument('settings', 'pricing'))
          .thenThrow(Exception('Connection timeout'));

      try {
        await service.getPricing();
        fail('Should have thrown');
      } catch (e) {
        expect(e.toString(), contains('Connection timeout'));
      }
    });

    test('calls getDocument with correct collection and docId', () async {
      when(() => mockFirestore.getDocument('settings', 'pricing'))
          .thenAnswer((_) async => {
                'ngn_price': 1000,
                'usd_price': 3,
                'yearly_ngn_price': 10000,
                'yearly_usd_price': 30,
              });

      await service.getPricing();
      verify(() => mockFirestore.getDocument('settings', 'pricing')).called(1);
    });

    test('handles partial pricing data', () async {
      when(() => mockFirestore.getDocument('settings', 'pricing'))
          .thenAnswer((_) async => {
                'ngn_price': 2000,
                // Missing other fields
              });

      final result = await service.getPricing();
      expect(result, isA<PricingData>());
      expect(result.ngnPrice, 2000);
    });
  });
}
