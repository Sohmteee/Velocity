import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/cloud_functions_client.dart';
import 'package:velocity/core/services/firebase_auth_service.dart';

/// Client-side wrapper around the Flutterwave Cloud Functions.
///
/// Everything that needs the Flutterwave secret key (creating a checkout,
/// cancelling a subscription) runs on the server. The client only needs a
/// Firebase ID token to identify the user.
class FlutterwaveService {
  final CloudFunctionsClient _functions;
  final FirebaseAuthService _auth;

  FlutterwaveService({
    required CloudFunctionsClient functions,
    required FirebaseAuthService auth,
  }) : _functions = functions,
       _auth = auth;

  Future<String> _requireIdToken() async {
    final token = await _auth.getIdToken();
    if (token == null || token.isEmpty) {
      throw Exception('You must be signed in to manage a subscription');
    }
    return token;
  }

  /// Creates a Flutterwave checkout link for a subscription.
  ///
  /// The amount and plan are resolved server-side from the pricing settings,
  /// so the client cannot choose what it pays.
  Future<Map<String, dynamic>> initializeTransaction({
    bool isYearly = false,
    bool isNigerian = true,
  }) async {
    final idToken = await _requireIdToken();
    return _functions.call(
      'createSubscriptionCheckout',
      data: {'isYearly': isYearly, 'isNigerian': isNigerian},
      idToken: idToken,
    );
  }

  /// Cancels the signed-in user's subscription.
  ///
  /// The subscription id is read from Firestore by the cloud function, never
  /// trusted from the client.
  Future<Map<String, dynamic>> cancelSubscription() async {
    final idToken = await _requireIdToken();
    final result = await _functions.call(
      'cancelSubscription',
      idToken: idToken,
    );
    return {
      'success': result['success'] == true,
      'message': result['message'] ?? 'Subscription cancelled',
    };
  }
}

final flutterwaveServiceProvider = Provider<FlutterwaveService>((ref) {
  return FlutterwaveService(
    functions: ref.watch(cloudFunctionsClientProvider),
    auth: ref.watch(firebaseAuthServiceProvider),
  );
});
