class PricingData {
  final double ngnPrice;
  final double usdPrice;
  final double yearlyNgnPrice;
  final double yearlyUsdPrice;

  PricingData({
    this.ngnPrice = 5000,
    this.usdPrice = 10,
    this.yearlyNgnPrice = 50000,
    this.yearlyUsdPrice = 100,
  });

  factory PricingData.fromMap(Map<String, dynamic>? map) {
    if (map == null) return PricingData();

    final monthlyNgn = (map['ngn_price'] as num?)?.toDouble() ?? 5000;
    final monthlyUsd = (map['usd_price'] as num?)?.toDouble() ?? 10;

    return PricingData(
      ngnPrice: monthlyNgn,
      usdPrice: monthlyUsd,
      yearlyNgnPrice:
          (map['yearly_ngn_price'] as num?)?.toDouble() ?? (monthlyNgn * 10),
      yearlyUsdPrice:
          (map['yearly_usd_price'] as num?)?.toDouble() ?? (monthlyUsd * 10),
    );
  }
}
