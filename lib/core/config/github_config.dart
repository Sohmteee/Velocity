class GitHubConfig {
  static const String clientId = String.fromEnvironment('GITHUB_CLIENT_ID');
  static const String scope = 'repo read:user read:org';
}
