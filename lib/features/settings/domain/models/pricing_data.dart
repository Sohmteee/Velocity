class PricingData {
  final double ngnPrice;
  final double usdPrice;

  PricingData({this.ngnPrice = 5000, this.usdPrice = 10});

  factory PricingData.fromMap(Map<String, dynamic>? map) {
    if (map == null) return PricingData();
    return PricingData(
      ngnPrice: (map['ngn_price'] as num?)?.toDouble() ?? 5000,
      usdPrice: (map['usd_price'] as num?)?.toDouble() ?? 10,
    );
  }
}
