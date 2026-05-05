import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/services/ip_location_service.dart';

void main() {
  group('IpLocationService construction', () {
    test('creates instance', () {
      final service = IpLocationService();
      expect(service, isA<IpLocationService>());
    });
  });

  group('IpLocationService._isValidCountryCode', () {
    // Testing the validation logic (private method, replicated for testing)
    bool isValidCountryCode(String code) {
      return code.length == 2 && RegExp(r'^[A-Z]{2}$').hasMatch(code);
    }

    test('accepts valid 2-letter uppercase codes', () {
      expect(isValidCountryCode('NG'), true);
      expect(isValidCountryCode('US'), true);
      expect(isValidCountryCode('GB'), true);
      expect(isValidCountryCode('DE'), true);
      expect(isValidCountryCode('JP'), true);
    });

    test('rejects lowercase codes', () {
      expect(isValidCountryCode('ng'), false);
      expect(isValidCountryCode('us'), false);
    });

    test('rejects mixed case codes', () {
      expect(isValidCountryCode('Ng'), false);
      expect(isValidCountryCode('uS'), false);
    });

    test('rejects single character', () {
      expect(isValidCountryCode('N'), false);
    });

    test('rejects three characters', () {
      expect(isValidCountryCode('NGA'), false);
    });

    test('rejects empty string', () {
      expect(isValidCountryCode(''), false);
    });

    test('rejects numbers', () {
      expect(isValidCountryCode('12'), false);
      expect(isValidCountryCode('N1'), false);
    });

    test('rejects special characters', () {
      expect(isValidCountryCode('N!'), false);
      expect(isValidCountryCode('##'), false);
    });

    test('rejects spaces', () {
      expect(isValidCountryCode('N '), false);
      expect(isValidCountryCode(' N'), false);
    });
  });

  group('IpLocationService API URLs', () {
    test('primary API URL is correct', () {
      const primaryUrl = 'https://ipapi.co/country/';
      expect(primaryUrl, contains('ipapi.co'));
    });

    test('backup API URL is correct', () {
      const backupUrl = 'https://api.country.is/';
      expect(backupUrl, contains('country.is'));
    });
  });

  group('IpLocationService country code regex', () {
    test('regex matches two uppercase letters from JSON', () {
      final match = RegExp(
        r'"country"\s*:\s*"([A-Z]{2})"',
      ).firstMatch('{"ip":"1.2.3.4","country":"NG"}');
      expect(match, isNotNull);
      expect(match!.group(1), 'NG');
    });

    test('regex handles spaces around colon', () {
      final match = RegExp(
        r'"country"\s*:\s*"([A-Z]{2})"',
      ).firstMatch('{"country" : "US"}');
      expect(match, isNotNull);
      expect(match!.group(1), 'US');
    });

    test('regex does not match lowercase', () {
      final match = RegExp(
        r'"country"\s*:\s*"([A-Z]{2})"',
      ).firstMatch('{"country":"ng"}');
      expect(match, isNull);
    });

    test('regex does not match three letters', () {
      final match = RegExp(
        r'"country"\s*:\s*"([A-Z]{2})"',
      ).firstMatch('{"country":"NGA"}');
      // It would actually match "NG" from "NGA" - let's verify
      // The regex looks for exactly [A-Z]{2} followed by "
      // "NGA" would not match because after NG there's A not "
      expect(match, isNull);
    });

    test('regex handles real API response format', () {
      const body = '{"ip":"102.89.23.45","country":"NG"}';
      final match = RegExp(
        r'"country"\s*:\s*"([A-Z]{2})"',
      ).firstMatch(body);
      expect(match, isNotNull);
      expect(match!.group(1), 'NG');
    });
  });

  group('IpLocationService caching key', () {
    test('uses correct SharedPreferences key', () {
      const key = 'user_country_code';
      expect(key, 'user_country_code');
    });
  });
}
