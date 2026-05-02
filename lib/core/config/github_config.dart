class GitHubConfig {
  static const String clientId = String.fromEnvironment('GITHUB_CLIENT_ID');
  static const String clientSecret =
      String.fromEnvironment('GITHUB_CLIENT_SECRET');
  static const String redirectUri =
      String.fromEnvironment('GITHUB_REDIRECT_URI');
  static const String scope = 'repo read:user read:org';
}
