class User {
  final String uid;
  final String? email;
  final String? displayName;
  final String? photoURL;
  final bool isPro;

  User({
    required this.uid,
    this.email,
    this.displayName,
    this.photoURL,
    this.isPro = false,
  });
}
