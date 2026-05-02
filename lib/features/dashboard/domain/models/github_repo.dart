class GitHubRepo {
  final String name;
  final String fullName;
  final String? description;
  final String cloneUrl;
  final bool isPrivate;
  final String? language;
  final DateTime updatedAt;
  final int stargazersCount;
  final String defaultBranch;

  /// The login name of the owner (user or organization).
  final String ownerLogin;

  /// Whether the owner is an organization (`Organization`) or a user (`User`).
  final String ownerType;

  GitHubRepo({
    required this.name,
    required this.fullName,
    this.description,
    required this.cloneUrl,
    required this.isPrivate,
    this.language,
    required this.updatedAt,
    required this.stargazersCount,
    required this.defaultBranch,
    required this.ownerLogin,
    this.ownerType = 'User',
  });

  factory GitHubRepo.fromJson(Map<String, dynamic> json) {
    final owner = json['owner'] as Map<String, dynamic>?;
    return GitHubRepo(
      name: json['name'] as String,
      fullName: json['full_name'] as String,
      description: json['description'] as String?,
      cloneUrl: json['clone_url'] as String,
      isPrivate: json['private'] as bool,
      language: json['language'] as String?,
      updatedAt: DateTime.parse(json['updated_at'] as String),
      stargazersCount: json['stargazers_count'] as int? ?? 0,
      defaultBranch: json['default_branch'] as String? ?? 'main',
      ownerLogin: owner?['login'] as String? ?? '',
      ownerType: owner?['type'] as String? ?? 'User',
    );
  }
}

class GitHubOrg {
  final String login;
  final String? avatarUrl;
  final String? description;

  const GitHubOrg({
    required this.login,
    this.avatarUrl,
    this.description,
  });

  factory GitHubOrg.fromJson(Map<String, dynamic> json) {
    return GitHubOrg(
      login: json['login'] as String,
      avatarUrl: json['avatar_url'] as String?,
      description: json['description'] as String?,
    );
  }
}
