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
  });

  factory GitHubRepo.fromJson(Map<String, dynamic> json) {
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
    );
  }
}
