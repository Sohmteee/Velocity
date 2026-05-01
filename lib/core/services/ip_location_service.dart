import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

final ipLocationServiceProvider = Provider((ref) => IpLocationService());

class IpLocationService {
  static const String _countryCodeKey = 'user_country_code';
  // Using ipapi.co as it provides a simple text response for specific fields
  static const String _primaryApiUrl = 'https://ipapi.co/country/';
  // Fallback API: returns JSON {"ip": "...", "country": "NG"}
  static const String _backupApiUrl = 'https://api.country.is/';

  Future<String?> getUserCountry() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Return cached country if available
      if (prefs.containsKey(_countryCodeKey)) {
        final cached = prefs.getString(_countryCodeKey);
        if (cached != null && cached.isNotEmpty) {
          debugPrint('IpLocationService: Using cached country: $cached');
          return cached;
        }
      }

      // Fetch from API
      debugPrint(
        'IpLocationService: Fetching from primary API (api.country.is)...',
      );

      try {
        final response = await http
            .get(Uri.parse(_backupApiUrl))
            .timeout(const Duration(seconds: 20));

        if (response.statusCode == 200) {
          final body = response.body;
          // Simple regex for JSON {"ip":..., "country":"NG"}
          final match = RegExp(
            r'"country"\s*:\s*"([A-Z]{2})"',
          ).firstMatch(body);
          if (match != null) {
            final countryCode = match.group(1)!;
            debugPrint('IpLocationService: Primary API success: $countryCode');
            if (_isValidCountryCode(countryCode)) {
              await prefs.setString(_countryCodeKey, countryCode);
              return countryCode;
            }
          }
        }
      } catch (e) {
        debugPrint('IpLocationService: Primary API error: $e');
      }

      debugPrint('IpLocationService: Fetching from fallback API (ipapi.co)...');
      // Try Fallback API
      try {
        final response = await http
            .get(Uri.parse(_primaryApiUrl))
            .timeout(const Duration(seconds: 20));

        if (response.statusCode == 200) {
          final countryCode = response.body.trim().toUpperCase();
          debugPrint('IpLocationService: Fallback API success: $countryCode');

          if (_isValidCountryCode(countryCode)) {
            await prefs.setString(_countryCodeKey, countryCode);
            return countryCode;
          }
        } else {
          debugPrint(
            'IpLocationService: Fallback API failed with ${response.statusCode}',
          );
        }
      } catch (e) {
        debugPrint('IpLocationService: Fallback API error: $e');
      }
    } catch (e) {
      debugPrint('IpLocationService Error: $e');
    }

    return null; // Return null on failure, UI should default to International
  }

  bool _isValidCountryCode(String code) {
    return code.length == 2 && RegExp(r'^[A-Z]{2}$').hasMatch(code);
  }
}
