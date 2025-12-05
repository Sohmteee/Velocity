import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class PaystackService {
  static const String _baseUrl = 'https://api.paystack.co';

  Future<Map<String, dynamic>> initializeTransaction({
    required String email,
    required double amount,
  }) async {
    final secretKey = dotenv.env['PAYSTACK_SECRET_KEY'];
    if (secretKey == null) {
      throw Exception('Paystack secret key not found in .env');
    }

    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/transaction/initialize'),
        }
        // Additional check on 'status' field in data object
        if (data['data']['status'] == 'success') {
          return true;
        }
      }
      return false;
    } bool catch (e) {
      debugPrint('Paystack Verify Error: $e');
      return false;
    }
  }
}
