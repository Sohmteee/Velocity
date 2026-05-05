import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/settings/domain/models/pricing_data.dart';

void main() {
  group('PricingData.fromMap', () {
    test('parses map with all prices', () {
      final data = PricingData.fromMap({
        'ngn_price': 5000.0,
        'usd_price': 10.0,
        'yearly_ngn_price': 50000.0,
        'yearly_usd_price': 100.0,
      });
      expect(data.ngnPrice, 5000.0);
      expect(data.usdPrice, 10.0);
      expect(data.yearlyNgnPrice, 50000.0);
      expect(data.yearlyUsdPrice, 100.0);
    });

    test('handles null map (returns empty PricingData)', () {
      final data = PricingData.fromMap(null);
      expect(data.ngnPrice, isNull);
      expect(data.usdPrice, isNull);
      expect(data.yearlyNgnPrice, isNull);
      expect(data.yearlyUsdPrice, isNull);
    });

    test('handles map with only monthly prices', () {
      final data = PricingData.fromMap({
        'ngn_price': 3000.0,
        'usd_price': 5.0,
      });
      expect(data.ngnPrice, 3000.0);
      expect(data.usdPrice, 5.0);
      expect(data.yearlyNgnPrice, isNull);
      expect(data.yearlyUsdPrice, isNull);
    });

    test('handles map with only yearly prices', () {
      final data = PricingData.fromMap({
        'yearly_ngn_price': 30000.0,
        'yearly_usd_price': 50.0,
      });
      expect(data.ngnPrice, isNull);
      expect(data.usdPrice, isNull);
      expect(data.yearlyNgnPrice, 30000.0);
      expect(data.yearlyUsdPrice, 50.0);
    });

    test('handles int values (converts to double)', () {
      final data = PricingData.fromMap({
        'ngn_price': 5000,
        'usd_price': 10,
        'yearly_ngn_price': 50000,
        'yearly_usd_price': 100,
      });
      expect(data.ngnPrice, 5000.0);
      expect(data.usdPrice, 10.0);
      expect(data.yearlyNgnPrice, 50000.0);
      expect(data.yearlyUsdPrice, 100.0);
    });

    test('handles null price values', () {
      final data = PricingData.fromMap({
        'ngn_price': null,
        'usd_price': null,
        'yearly_ngn_price': null,
        'yearly_usd_price': null,
      });
      expect(data.ngnPrice, isNull);
      expect(data.usdPrice, isNull);
      expect(data.yearlyNgnPrice, isNull);
      expect(data.yearlyUsdPrice, isNull);
    });

    test('returns null fields when map keys are missing', () {
      final data = PricingData.fromMap({});
      expect(data.ngnPrice, isNull);
      expect(data.usdPrice, isNull);
      expect(data.yearlyNgnPrice, isNull);
      expect(data.yearlyUsdPrice, isNull);
    });
  });
}
