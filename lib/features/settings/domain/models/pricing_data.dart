class PricingData {
  final double? ngnPrice;
  final double? usdPrice;
  final double? yearlyNgnPrice;
  final double? yearlyUsdPrice;

  PricingData({
    this.ngnPrice,
    this.usdPrice,
    this.yearlyNgnPrice,
    this.yearlyUsdPrice,
  });

  factory PricingData.fromMap(Map<String, dynamic>? map) {
    if (map == null) return PricingData();

    final monthlyNgn = (map['ngn_price'] as num?)?.toDouble();
    final monthlyUsd = (map['usd_price'] as num?)?.toDouble();

    return PricingData(
      ngnPrice: monthlyNgn,
      usdPrice: monthlyUsd,
      yearlyNgnPrice: (map['yearly_ngn_price'] as num?)?.toDouble(),
      yearlyUsdPrice: (map['yearly_usd_price'] as num?)?.toDouble(),
    );
  }
}
