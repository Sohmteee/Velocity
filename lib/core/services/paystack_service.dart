import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class PaystackService {
  static const String _baseUrl = 'https://api.paystack.co';

  /// Initialize a subscription transaction using the Paystack Plan
  Future<Map<String, dynamic>> initializeTransaction({
    required String email,
    required String amount,
    bool isYearly = false,
  }) async {
    final secretKey = dotenv.env['PAYSTACK_SECRET_KEY'];
    final planCode = isYearly
        ? dotenv.env['PAYSTACK_ANNUAL_PLAN_CODE']
        : dotenv.env['PAYSTACK_MONTHLY_PLAN_CODE'];

    if (secretKey == null) {
      throw Exception('Paystack secret key not found in .env');
    }
    if (planCode == null) {
      throw Exception(
        'Paystack ${isYearly ? 'annual' : 'monthly'} plan code not found in .env',
      );
    }

    try {
      debugPrint(
        'Paystack: Initializing subscription with plan: $planCode (${isYearly ? 'yearly' : 'monthly'})',
      );

      final response = await http.post(
        Uri.parse('$_baseUrl/transaction/initialize'),
        headers: {
          'Authorization': 'Bearer $secretKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': email,
          'amount': amount,
          'plan': planCode, // Use plan for recurring subscription
          'callback_url': 'https://google.com', // Success redirect
          'channels': ['card'], // Card only for subscriptions
        }),
      );

      final data = jsonDecode(response.body);
      debugPrint('Paystack: Init response: ${response.body}');

      if (response.statusCode == 200 && data['status'] == true) {
        return data['data'];
      } else {
        throw Exception(data['message'] ?? 'Failed to initialize subscription');
      }
    } catch (e) {
      debugPrint('Paystack Init Error: $e');
      rethrow;
    }
  }

  Future<bool> verifyTransaction(String reference) async {
    debugPrint('Paystack: Starting verification for reference: $reference');

    final secretKey = dotenv.env['PAYSTACK_SECRET_KEY'];
    if (secretKey == null) {
      debugPrint('Paystack: ERROR - Secret key not found!');
      throw Exception('Paystack secret key not found in .env');
    }

    try {
      debugPrint('Paystack: Making verification API call...');
      final response = await http.get(
        Uri.parse('$_baseUrl/transaction/verify/$reference'),
        headers: {'Authorization': 'Bearer $secretKey'},
      );

      debugPrint('Paystack: Response status code: ${response.statusCode}');
      debugPrint('Paystack: Response body: ${response.body}');

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['status'] == true) {
        final transactionStatus = data['data']['status'];
        final gatewayResponse = data['data']['gateway_response'];
        debugPrint('Paystack: Transaction status: $transactionStatus');
        debugPrint('Paystack: Gateway response: $gatewayResponse');

        if (gatewayResponse == 'Successful' || gatewayResponse == 'Approved') {
          debugPrint('Paystack: VERIFIED via gateway_response!');
          return true;
        }
        if (transactionStatus == 'success') {
          debugPrint('Paystack: VERIFIED via status field!');
          return true;
        }
        debugPrint(
          'Paystack: NOT VERIFIED - status: $transactionStatus, gateway: $gatewayResponse',
        );
      } else {
        debugPrint('Paystack: API call failed or status is false');
      }
      return false;
    } catch (e) {
      debugPrint('Paystack Verify Error: $e');
      return false;
    }
  }

  /// Cancel/disable a subscription using Paystack API
  /// Requires subscription code and email token
  Future<Map<String, dynamic>> cancelSubscription({
    required String subscriptionCode,
    required String emailToken,
  }) async {
    final secretKey = dotenv.env['PAYSTACK_SECRET_KEY'];

    if (secretKey == null) {
      throw Exception('Paystack secret key not found in .env');
    }

    if (subscriptionCode.isEmpty) {
      throw Exception('Subscription code is required');
    }

    try {
      debugPrint('Paystack: Cancelling subscription: $subscriptionCode');

      final response = await http.post(
        Uri.parse('$_baseUrl/subscription/disable'),
        headers: {
          'Authorization': 'Bearer $secretKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'code': subscriptionCode,
          'token': emailToken.isNotEmpty ? emailToken : subscriptionCode,
        }),
      );

      final data = jsonDecode(response.body);
      debugPrint('Paystack: Cancel response: ${response.body}');

      if (response.statusCode == 200 && data['status'] == true) {
        return {
          'success': true,
          'message': data['message'] ?? 'Subscription cancelled successfully',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to cancel subscription',
        };
      }
    } catch (e) {
      debugPrint('Paystack Cancel Error: $e');
      return {'success': false, 'message': e.toString()};
    }
  }
}
