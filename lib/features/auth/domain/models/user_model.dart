class User {
  final String uid;
  final String? email;
  final String? displayName;
  final String? photoURL;
  final bool isPro;
  final int? publicRepos;
  final int? followers;
  final int? following;
  final String? githubProfileUrl;
  // Subscription info
  final String? planCode;
  final String?
  paystackSubscriptionCode; // The actual subscription code for Paystack API
  final String? storedPlanType; // "Monthly" or "Yearly" from Firestore
  final DateTime? nextChargeDate;
  final String? subscriptionStatus;

  User({
    required this.uid,
    this.email,
    this.displayName,
    this.photoURL,
    this.isPro = false,
    this.publicRepos,
    this.followers,
    this.following,
    this.githubProfileUrl,
    this.planCode,
    this.paystackSubscriptionCode,
    this.storedPlanType,
    this.nextChargeDate,
    this.subscriptionStatus,
  });

  /// Get billing period - uses stored value if available, otherwise derives from planCode
  String get planType {
    if (storedPlanType != null) return storedPlanType!;
    if (planCode == null) return 'Monthly';
    // Fallback: derive from plan code if storedPlanType not available
    final code = planCode!.toLowerCase();
    if (code.contains('year') || code.contains('annual')) {
      return 'Yearly';
    }
    return 'Monthly';
  }
}
