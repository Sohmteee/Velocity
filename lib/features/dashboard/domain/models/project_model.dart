class Project {
  final String path;
  final String name;
  bool isActive;
  bool isGitRepo;
  bool hasCommits;

  Project({
    required this.path,
    required this.name,
    this.isActive = false,
    this.isGitRepo = false,
    this.hasCommits = false,
  });

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      path: json['path'],
      name: json['name'],
      isActive: json['isActive'] ?? false,
      isGitRepo: json['isGitRepo'] ?? false,
      hasCommits: json['hasCommits'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'path': path,
      'name': name,
      'isActive': isActive,
      'isGitRepo': isGitRepo,
      'hasCommits': hasCommits,
    };
  }
}
