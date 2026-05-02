import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class FlutterwaveService {
  static const String _baseUrl = 'https://api.flutterwave.com/v3';

  // Compile-time constants injected via --dart-define-from-file
  static const String _secretKey =
      String.fromEnvironment('FLUTTERWAVE_SECRET_KEY');
  static const String _publicKey =
      String.fromEnvironment('FLUTTERWAVE_PUBLIC_KEY');
  static const String _monthlyNgnPlanId =
      String.fromEnvironment('FLUTTERWAVE_MONTHLY_NGN_PLAN_ID');
  static const String _monthlyUsdPlanId =
      String.fromEnvironment('FLUTTERWAVE_MONTHLY_USD_PLAN_ID');
  static const String _yearlyNgnPlanId =
      String.fromEnvironment('FLUTTERWAVE_YEARLY_NGN_PLAN_ID');
  static const String _yearlyUsdPlanId =
      String.fromEnvironment('FLUTTERWAVE_YEARLY_USD_PLAN_ID');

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
    // Select plan based on billing period and currency
    final planId = isYearly
        ? (isNigerian ? _yearlyNgnPlanId : _yearlyUsdPlanId)
        : (isNigerian ? _monthlyNgnPlanId : _monthlyUsdPlanId);

    if (_secretKey.isEmpty) {
      throw Exception('FLUTTERWAVE_SECRET_KEY not configured');
    }
    if (_publicKey.isEmpty) {
      throw Exception('FLUTTERWAVE_PUBLIC_KEY not configured');
    }
    if (planId.isEmpty) {
      throw Exception(
        'Flutterwave ${isYearly ? 'yearly' : 'monthly'} ${isNigerian ? 'NGN' : 'USD'} plan ID not configured',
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
          'Authorization': 'Bearer $_secretKey',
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

    if (_secretKey.isEmpty) {
      debugPrint('Flutterwave: ERROR - Secret key not configured!');
      throw Exception('FLUTTERWAVE_SECRET_KEY not configured');
    }

    try {
      debugPrint('Flutterwave: Making verification API call...');

      // Flutterwave verification endpoint uses transaction ID, but we can query by tx_ref
      final response = await http.get(
        Uri.parse(
          '$_baseUrl/transactions/verify_by_reference?tx_ref=$reference',
        ),
        headers: {'Authorization': 'Bearer $_secretKey'},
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
    if (_secretKey.isEmpty) {
      throw Exception('FLUTTERWAVE_SECRET_KEY not configured');
    }

    if (subscriptionId.isEmpty) {
      throw Exception('Subscription ID is required');
    }

    try {
      debugPrint('Flutterwave: Cancelling subscription: $subscriptionId');

      final response = await http.put(
        Uri.parse('$_baseUrl/subscriptions/$subscriptionId/cancel'),
        headers: {
          'Authorization': 'Bearer $_secretKey',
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
    if (_secretKey.isEmpty) {
      throw Exception('FLUTTERWAVE_SECRET_KEY not configured');
    }

    try {
      debugPrint('Flutterwave: Fetching subscriptions for: $email');

      final response = await http.get(
        Uri.parse('$_baseUrl/subscriptions?email=$email'),
        headers: {'Authorization': 'Bearer $_secretKey'},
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
