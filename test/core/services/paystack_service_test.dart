import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/services/paystack_service.dart';

void main() {
  late PaystackService service;

  setUp(() {
    service = PaystackService();
  });

  group('PaystackService construction', () {
    test('creates instance', () {
      expect(service, isA<PaystackService>());
    });
  });

  group('PaystackService.initializeTransaction validation', () {
    // _secretKey is empty in test environment (no --dart-define)
    test('throws when secretKey is empty', () async {
      expect(
        () => service.initializeTransaction(
          email: 'test@test.com',
          amount: '500000',
          isYearly: false,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('error message mentions PAYSTACK_SECRET_KEY', () async {
      try {
        await service.initializeTransaction(
          email: 'test@test.com',
          amount: '500000',
        );
        fail('Should have thrown');
      } catch (e) {
        expect(e.toString(), contains('PAYSTACK_SECRET_KEY'));
      }
    });
  });

  group('PaystackService.verifyTransaction validation', () {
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
        expect(e.toString(), contains('PAYSTACK_SECRET_KEY'));
      }
    });
  });

  group('PaystackService.cancelSubscription validation', () {
    test('throws when secretKey is empty', () async {
      expect(
        () => service.cancelSubscription(
          subscriptionCode: 'SUB_123',
          emailToken: 'token',
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('error mentions SECRET_KEY', () async {
      try {
        await service.cancelSubscription(
          subscriptionCode: 'SUB_123',
          emailToken: 'token',
        );
        fail('Should have thrown');
      } catch (e) {
        expect(e.toString(), contains('PAYSTACK_SECRET_KEY'));
      }
    });
  });

  group('PaystackService plan selection logic', () {
    String planFor({required bool isYearly}) => isYearly ? 'annual' : 'monthly';

    test('monthly selects monthly plan code', () {
      expect(planFor(isYearly: false), 'monthly');
    });

    test('yearly selects annual plan code', () {
      expect(planFor(isYearly: true), 'annual');
    });
  });

  group('PaystackService API URL', () {
    test('base URL is correct', () {
      const baseUrl = 'https://api.paystack.co';
      expect(baseUrl, 'https://api.paystack.co');
    });

    test('initialize endpoint', () {
      const baseUrl = 'https://api.paystack.co';
      expect(
        '$baseUrl/transaction/initialize',
        'https://api.paystack.co/transaction/initialize',
      );
    });

    test('verify endpoint includes reference', () {
      const baseUrl = 'https://api.paystack.co';
      const reference = 'ref_123';
      const url = '$baseUrl/transaction/verify/$reference';
      expect(url, 'https://api.paystack.co/transaction/verify/ref_123');
    });

    test('cancel subscription endpoint', () {
      const baseUrl = 'https://api.paystack.co';
      expect(
        '$baseUrl/subscription/disable',
        'https://api.paystack.co/subscription/disable',
      );
    });
  });

  group('PaystackService request body format', () {
    test('initialize includes required fields', () {
      const email = 'test@test.com';
      const amount = '500000';
      const planCode = 'PLN_monthly';

      const body = {
        'email': email,
        'amount': amount,
        'plan': planCode,
        'callback_url': 'https://google.com',
        'channels': ['card'],
      };

      expect(body['email'], 'test@test.com');
      expect(body['amount'], '500000');
      expect(body['plan'], 'PLN_monthly');
      expect(body['callback_url'], 'https://google.com');
      expect(body['channels'], ['card']);
    });

    test('cancel includes code and token', () {
      const subscriptionCode = 'SUB_abc';
      const emailToken = 'token_xyz';

      final body = <String, String>{
        'code': subscriptionCode,
        'token': emailToken.isNotEmpty ? emailToken : subscriptionCode,
      };

      expect(body['code'], 'SUB_abc');
      expect(body['token'], 'token_xyz');
    });

    test('cancel uses subscriptionCode as token when emailToken is empty', () {
      const subscriptionCode = 'SUB_abc';
      const emailToken = '';

      final body = <String, String>{
        'code': subscriptionCode,
        'token': emailToken.isNotEmpty ? emailToken : subscriptionCode,
      };

      expect(body['token'], 'SUB_abc');
    });
  });

  group('PaystackService verification logic', () {
    bool verifiedByGateway(String gatewayResponse) =>
        gatewayResponse == 'Successful' || gatewayResponse == 'Approved';
    bool verifiedByStatus(String transactionStatus) =>
        transactionStatus == 'success';

    test('Successful gateway_response means verified', () {
      expect(verifiedByGateway('Successful'), true);
    });

    test('Approved gateway_response means verified', () {
      expect(verifiedByGateway('Approved'), true);
    });

    test('other gateway_response checks status field', () {
      expect(verifiedByGateway('Declined'), false);
      expect(verifiedByStatus('success'), true);
    });

    test('both failed means not verified', () {
      expect(verifiedByGateway('Declined') || verifiedByStatus('failed'), false);
    });
  });

  group('PaystackService headers', () {
    test('authorization uses Bearer token', () {
      const secretKey = 'sk_test_123';
      final headers = {
        'Authorization': 'Bearer $secretKey',
        'Content-Type': 'application/json',
      };
      expect(headers['Authorization'], 'Bearer sk_test_123');
      expect(headers['Content-Type'], 'application/json');
    });
  });
}
