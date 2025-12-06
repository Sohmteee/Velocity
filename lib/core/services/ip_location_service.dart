import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

final ipLocationServiceProvider = Provider((ref) => IpLocationService());

class IpLocationService {
  static const String _countryCodeKey = 'user_country_code';
  // Using ipapi.co as it provides a simple text response for specific fields
  // Alternative: https://api.country.is/ (returns JSON)
  static const String _locationApiUrl = 'https://ipapi.co/country/';

  Future<String?> getUserCountry() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Return cached country if available
      if (prefs.containsKey(_countryCodeKey)) {
        final cached = prefs.getString(_countryCodeKey);
        if (cached != null && cached.isNotEmpty) {
          return cached;
        }
      }

      // Fetch from API
      // Set a short timeout to not block UI updates for too long
      final response = await http
          .get(Uri.parse(_locationApiUrl))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final countryCode = response.body.trim().toUpperCase();

        // Basic validation: 2 letter ISO code
        if (countryCode.length == 2 &&
            RegExp(r'^[A-Z]{2}$').hasMatch(countryCode)) {
          await prefs.setString(_countryCodeKey, countryCode);
          return countryCode;
        }
      }
    } catch (e) {
      debugPrint('IpLocationService Error: $e');
    }

    return null; // Return null on failure, UI should default to International
  }
}
