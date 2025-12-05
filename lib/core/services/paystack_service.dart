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
        headers: {
          'Authorization': 'Bearer $secretKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': email,
          'amount': (amount * 100).toInt(), // Convert to kobo/cents
          'callback_url':
              dotenv.env['GITHUB_REDIRECT_URI'] ??
              'http://localhost:4321', // Use existing redirect or default
          'currency': 'USD',
          'channels': [
            'card',
            'bank',
            'ussd',
            'qr',
            'mobile_money',
            'bank_transfer',
          ],
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['status'] == true) {
        return data['data'];
      } else {
        throw Exception(data['message'] ?? 'Failed to initialize transaction');
      }
    } catch (e) {
      debugPrint('Paystack Init Error: $e');
      rethrow;
    }
  }

  Future<bool> verifyTransaction(String reference) async {
    final secretKey = dotenv.env['PAYSTACK_SECRET_KEY'];
    if (secretKey == null) {
      throw Exception('Paystack secret key not found in .env');
    }

    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/transaction/verify/$reference'),
        headers: {'Authorization': 'Bearer $secretKey'},
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['status'] == true) {
        final gatewayResponse = data['data']['gateway_response'];
        if (gatewayResponse == 'Successful' || gatewayResponse == 'Approved') {
          return true;
        }
        // Additional check on 'status' field in data object
        if (data['data']['status'] == 'success') {
          return true;
        }
      }
      return false;
    } catch (e) {
      debugPrint('Paystack Verify Error: $e');
      return false;
    }
  }
}
