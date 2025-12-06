import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/domain/models/pricing_data.dart';
import 'firestore_service.dart';

final pricingServiceProvider = Provider<PricingService>((ref) {
  final firestore = ref.watch(firestoreServiceProvider);
  return PricingService(firestore);
});

final pricingProvider = FutureProvider.autoDispose<PricingData>((ref) async {
  // Keep alive to prevent re-fetching on every dialog open
  ref.keepAlive();
  final service = ref.watch(pricingServiceProvider);
  return service.getPricing();
});

class PricingService {
  final FirestoreService _firestore;

  PricingService(this._firestore);

  Future<PricingData> getPricing() async {
    try {
      final data = await _firestore.getDocument('settings', 'pricing');
      if (data != null) {
        return PricingData.fromMap(data);
      }
    } catch (e) {
      debugPrint('PricingService: Error fetching pricing, using fallback: $e');
    }

    // Fallback to env or defaults
    return PricingData(
      ngnPrice: (int.tryParse(dotenv.env['DEFAULT_NGN_PRICE'] ?? '') ?? 5000)
          .toDouble(),
      usdPrice: (int.tryParse(dotenv.env['DEFAULT_USD_PRICE'] ?? '') ?? 10)
          .toDouble(),
    );
  }
}
