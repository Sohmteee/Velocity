import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/paystack_service.dart';

final paystackServiceProvider = Provider<PaystackService>((ref) {
  return PaystackService();
});
