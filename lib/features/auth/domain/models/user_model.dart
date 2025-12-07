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
    this.nextChargeDate,
    this.subscriptionStatus,
  });

  /// Determine billing period from plan code
  String get planType {
    if (planCode == null) return 'Monthly';
    // Assuming yearly plans have 'yearly' or 'annual' in their code
    final code = planCode!.toLowerCase();
    if (code.contains('year') || code.contains('annual')) {
      return 'Yearly';
    }
    return 'Monthly';
  }
}
