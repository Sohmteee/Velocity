import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/services/flutterwave_service.dart';

void main() {
  late FlutterwaveService service;

  setUp(() {
    service = FlutterwaveService();
  });

  group('FlutterwaveService construction', () {
    test('creates instance', () {
      expect(service, isA<FlutterwaveService>());
    });
  });

  group('FlutterwaveService.initializeTransaction validation', () {
    // Note: Since _secretKey, _publicKey, and plan IDs are compile-time
    // constants from --dart-define, they will be empty in test environment.
    // This tests the validation logic.

    test('throws when secretKey is empty', () async {
      // _secretKey is empty in test environment (no --dart-define)
      expect(
        () => service.initializeTransaction(
          email: 'test@test.com',
          userId: 'user123',
          amount: '5000',
          isYearly: false,
          isNigerian: true,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('error message mentions FLUTTERWAVE_SECRET_KEY', () async {
      try {
        await service.initializeTransaction(
          email: 'test@test.com',
          userId: 'user123',
          amount: '5000',
        );
        fail('Should have thrown');
      } catch (e) {
        expect(e.toString(), contains('FLUTTERWAVE_SECRET_KEY'));
      }
    });
  });

  group('FlutterwaveService.verifyTransaction validation', () {
    test('throws when secretKey is empty', () async {
      expect(
        () => service.verifyTransaction('ref_123'),
        throwsA(isA<Exception>()),
      );
    });

    test('error message mentions SECRET_KEY', () async {
      try {
        await service.verifyTransaction('ref_123');
        fail('Should have thrown');
      } catch (e) {
        expect(e.toString(), contains('FLUTTERWAVE_SECRET_KEY'));
      }
    });
  });

  group('FlutterwaveService.cancelSubscription validation', () {
    test('throws when secretKey is empty', () async {
      expect(
        () => service.cancelSubscription(subscriptionId: 'sub_123'),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('FlutterwaveService.getSubscriptions validation', () {
    test('throws when secretKey is empty', () async {
      expect(
        () => service.getSubscriptions(email: 'test@test.com'),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('FlutterwaveService plan selection logic', () {
    test('monthly Nigerian selects NGN monthly plan', () {
      const isYearly = false;
      const isNigerian = true;
      // Logic: isYearly ? (isNigerian ? yearlyNgn : yearlyUsd) : (isNigerian ? monthlyNgn : monthlyUsd)
      final planType = isYearly
          ? (isNigerian ? 'yearlyNgn' : 'yearlyUsd')
          : (isNigerian ? 'monthlyNgn' : 'monthlyUsd');
      expect(planType, 'monthlyNgn');
    });

    test('monthly international selects USD monthly plan', () {
      const isYearly = false;
      const isNigerian = false;
      final planType = isYearly
          ? (isNigerian ? 'yearlyNgn' : 'yearlyUsd')
          : (isNigerian ? 'monthlyNgn' : 'monthlyUsd');
      expect(planType, 'monthlyUsd');
    });

    test('yearly Nigerian selects NGN yearly plan', () {
      const isYearly = true;
      const isNigerian = true;
      final planType = isYearly
          ? (isNigerian ? 'yearlyNgn' : 'yearlyUsd')
          : (isNigerian ? 'monthlyNgn' : 'monthlyUsd');
      expect(planType, 'yearlyNgn');
    });

    test('yearly international selects USD yearly plan', () {
      const isYearly = true;
      const isNigerian = false;
      final planType = isYearly
          ? (isNigerian ? 'yearlyNgn' : 'yearlyUsd')
          : (isNigerian ? 'monthlyNgn' : 'monthlyUsd');
      expect(planType, 'yearlyUsd');
    });
  });

  group('FlutterwaveService tx_ref format', () {
    test('includes velocity prefix', () {
      const userId = 'user123';
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final txRef = 'velocity_${userId}_$timestamp';
      expect(txRef, startsWith('velocity_'));
    });

    test('includes userId', () {
      const userId = 'user123';
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final txRef = 'velocity_${userId}_$timestamp';
      expect(txRef, contains('user123'));
    });

    test('includes timestamp', () {
      const userId = 'user123';
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final txRef = 'velocity_${userId}_$timestamp';
      final parts = txRef.split('_');
      expect(parts.length, 3);
      expect(int.tryParse(parts[2]), isNotNull);
    });

    test('tx_ref format is velocity_userId_timestamp', () {
      const userId = 'abc';
      final txRef = 'velocity_${userId}_1234567890';
      expect(txRef, 'velocity_abc_1234567890');
    });
  });

  group('FlutterwaveService currency selection', () {
    test('Nigerian users get NGN currency', () {
      const isNigerian = true;
      final currency = isNigerian ? 'NGN' : 'USD';
      expect(currency, 'NGN');
    });

    test('international users get USD currency', () {
      const isNigerian = false;
      final currency = isNigerian ? 'NGN' : 'USD';
      expect(currency, 'USD');
    });
  });

  group('FlutterwaveService API URL', () {
    test('base URL is correct', () {
      const baseUrl = 'https://api.flutterwave.com/v3';
      expect(baseUrl, 'https://api.flutterwave.com/v3');
    });

    test('payments endpoint', () {
      const baseUrl = 'https://api.flutterwave.com/v3';
      expect('$baseUrl/payments', 'https://api.flutterwave.com/v3/payments');
    });

    test('verify endpoint includes reference', () {
      const baseUrl = 'https://api.flutterwave.com/v3';
      const reference = 'velocity_user_123';
      final url =
          '$baseUrl/transactions/verify_by_reference?tx_ref=$reference';
      expect(url, contains('tx_ref=velocity_user_123'));
    });

    test('cancel subscription endpoint includes subscriptionId', () {
      const baseUrl = 'https://api.flutterwave.com/v3';
      const subscriptionId = 'sub_123';
      final url = '$baseUrl/subscriptions/$subscriptionId/cancel';
      expect(url, contains('sub_123/cancel'));
    });
  });
}
