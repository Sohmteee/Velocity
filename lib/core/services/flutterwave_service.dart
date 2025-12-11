import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class FlutterwaveService {
  static const String _baseUrl = 'https://api.flutterwave.com/v3';

  /// Initialize a subscription transaction using Flutterwave Payment Plan
  /// Flutterwave uses payment_plan ID instead of plan codes
  /// userId is embedded in tx_ref so webhook can find the user
  Future<Map<String, dynamic>> initializeTransaction({
    required String email,
    required String userId,
    required String amount,
    bool isYearly = false,
    bool isNigerian = true,
  }) async {
    final secretKey = dotenv.env['FLUTTERWAVE_SECRET_KEY'];
    final publicKey = dotenv.env['FLUTTERWAVE_PUBLIC_KEY'];

    // Select plan based on billing period and currency
    String? planId;
    if (isYearly) {
      planId = isNigerian
          ? dotenv.env['FLUTTERWAVE_YEARLY_NGN_PLAN_ID']
          : dotenv.env['FLUTTERWAVE_YEARLY_USD_PLAN_ID'];
    } else {
      planId = isNigerian
          ? dotenv.env['FLUTTERWAVE_MONTHLY_NGN_PLAN_ID']
          : dotenv.env['FLUTTERWAVE_MONTHLY_USD_PLAN_ID'];
    }

    if (secretKey == null) {
      throw Exception('Flutterwave secret key not found in .env');
    }
    if (publicKey == null) {
      throw Exception('Flutterwave public key not found in .env');
    }
    if (planId == null) {
      throw Exception(
        'Flutterwave ${isYearly ? 'yearly' : 'monthly'} ${isNigerian ? 'NGN' : 'USD'} plan ID not found in .env',
      );
    }

    try {
      // Include userId in tx_ref so webhook can find user even if email doesn't match
      final txRef =
          'velocity_${userId}_${DateTime.now().millisecondsSinceEpoch}';
      final currency = isNigerian ? 'NGN' : 'USD';

      debugPrint(
        'Flutterwave: Initializing subscription with plan: $planId (${isYearly ? 'yearly' : 'monthly'}, $currency), userId: $userId',
      );

      final response = await http.post(
        Uri.parse('$_baseUrl/payments'),
        headers: {
          'Authorization': 'Bearer $secretKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'tx_ref': txRef,
          'amount': amount,
          'currency': currency,
          'redirect_url':
              'https://velocity-landing.netlify.app/payment/callback', // Payment callback page
          'payment_plan': int.parse(
            planId,
          ), // Flutterwave uses numeric plan IDs
          'customer': {'email': email},
          'customizations': {
            'title':
                'Velocity Pro ${isYearly ? 'Yearly Plan' : 'Monthly Plan'}',
            'description': isYearly ? 'Yearly Pro Plan' : 'Monthly Pro Plan',
            // 'logo': 'gs://velocity-56d59.firebasestorage.app/icon.png',
          },
        }),
      );

      final data = jsonDecode(response.body);
      debugPrint('Flutterwave: Init response: ${response.body}');

      if (response.statusCode == 200 && data['status'] == 'success') {
        // Flutterwave returns the payment link in data.link
        return {'authorization_url': data['data']['link'], 'reference': txRef};
      } else {
        throw Exception(data['message'] ?? 'Failed to initialize subscription');
      }
    } catch (e) {
      debugPrint('Flutterwave Init Error: $e');
      rethrow;
    }
  }

  /// Verify a transaction by its reference
  Future<bool> verifyTransaction(String reference) async {
    debugPrint('Flutterwave: Starting verification for reference: $reference');

    final secretKey = dotenv.env['FLUTTERWAVE_SECRET_KEY'];
    if (secretKey == null) {
      debugPrint('Flutterwave: ERROR - Secret key not found!');
      throw Exception('Flutterwave secret key not found in .env');
    }

    try {
      debugPrint('Flutterwave: Making verification API call...');

      // Flutterwave verification endpoint uses transaction ID, but we can query by tx_ref
      final response = await http.get(
        Uri.parse(
          '$_baseUrl/transactions/verify_by_reference?tx_ref=$reference',
        ),
        headers: {'Authorization': 'Bearer $secretKey'},
      );

      debugPrint('Flutterwave: Response status code: ${response.statusCode}');
      debugPrint('Flutterwave: Response body: ${response.body}');

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['status'] == 'success') {
        final transactionStatus = data['data']['status'];
        debugPrint('Flutterwave: Transaction status: $transactionStatus');

        if (transactionStatus == 'successful') {
          debugPrint('Flutterwave: VERIFIED!');
          return true;
        }
        debugPrint('Flutterwave: NOT VERIFIED - status: $transactionStatus');
      } else {
        debugPrint('Flutterwave: API call failed or status is not success');
      }
      return false;
    } catch (e) {
      debugPrint('Flutterwave Verify Error: $e');
      return false;
    }
  }

  /// Cancel/deactivate a subscription using Flutterwave API
  /// Requires subscription ID
  Future<Map<String, dynamic>> cancelSubscription({
    required String subscriptionId,
  }) async {
    final secretKey = dotenv.env['FLUTTERWAVE_SECRET_KEY'];

    if (secretKey == null) {
      throw Exception('Flutterwave secret key not found in .env');
    }

    if (subscriptionId.isEmpty) {
      throw Exception('Subscription ID is required');
    }

    try {
      debugPrint('Flutterwave: Cancelling subscription: $subscriptionId');

      final response = await http.put(
        Uri.parse('$_baseUrl/subscriptions/$subscriptionId/cancel'),
        headers: {
          'Authorization': 'Bearer $secretKey',
          'Content-Type': 'application/json',
        },
      );

      final data = jsonDecode(response.body);
      debugPrint('Flutterwave: Cancel response: ${response.body}');

      if (response.statusCode == 200 && data['status'] == 'success') {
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
      debugPrint('Flutterwave Cancel Error: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  /// Get all subscriptions for a customer by email
  Future<List<Map<String, dynamic>>> getSubscriptions({
    required String email,
  }) async {
    final secretKey = dotenv.env['FLUTTERWAVE_SECRET_KEY'];

    if (secretKey == null) {
      throw Exception('Flutterwave secret key not found in .env');
    }

    try {
      debugPrint('Flutterwave: Fetching subscriptions for: $email');

      final response = await http.get(
        Uri.parse('$_baseUrl/subscriptions?email=$email'),
        headers: {'Authorization': 'Bearer $secretKey'},
      );

      final data = jsonDecode(response.body);
      debugPrint('Flutterwave: Subscriptions response: ${response.body}');

      if (response.statusCode == 200 && data['status'] == 'success') {
        return List<Map<String, dynamic>>.from(data['data'] ?? []);
      }
      return [];
    } catch (e) {
      debugPrint('Flutterwave Get Subscriptions Error: $e');
      return [];
    }
  }
}
