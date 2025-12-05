class User {
  final String uid;
  final String? email;
  final String? displayName;
  final String? photoURL;
  final bool isPremium;

  User({
    required this.uid,
    this.email,
    this.displayName,
    this.photoURL,
    this.isPremium = false,
  });
}
