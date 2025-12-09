import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/flutterwave_service.dart';

final flutterwaveServiceProvider = Provider<FlutterwaveService>((ref) {
  return FlutterwaveService();
});
