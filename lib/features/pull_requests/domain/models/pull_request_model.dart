/// State of a pull request.
enum PrState { open, closed, merged }

/// A label on a pull request.
class PrLabel {
  final String name;
  final String color;

  const PrLabel({required this.name, required this.color});

  factory PrLabel.fromJson(Map<String, dynamic> json) {
    return PrLabel(
      name: json['name'] as String? ?? '',
      color: json['color'] as String? ?? '888888',
    );
  }
}

/// A user involved in a pull request (author, reviewer, assignee).
class PrUser {
  final String login;
  final String avatarUrl;

  const PrUser({required this.login, required this.avatarUrl});

  factory PrUser.fromJson(Map<String, dynamic> json) {
    return PrUser(
      login: json['login'] as String? ?? '',
      avatarUrl: json['avatar_url'] as String? ?? '',
    );
  }
}

/// A single GitHub pull request.
class PullRequestModel {
  final int number;
  final String title;
  final PrState state;
  final PrUser author;
  final String htmlUrl;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? mergedAt;
  final DateTime? closedAt;
  final String headBranch;
  final String baseBranch;
  final List<PrLabel> labels;
  final List<PrUser> reviewers;
  final List<PrUser> assignees;
  final int comments;
  final int additions;
  final int deletions;
  final int changedFiles;
  final bool draft;
  final String? body;

  const PullRequestModel({
    required this.number,
    required this.title,
    required this.state,
    required this.author,
    required this.htmlUrl,
    required this.createdAt,
    this.updatedAt,
    this.mergedAt,
    this.closedAt,
    required this.headBranch,
    required this.baseBranch,
    required this.labels,
    required this.reviewers,
    required this.assignees,
    required this.comments,
    this.additions = 0,
    this.deletions = 0,
    this.changedFiles = 0,
    this.draft = false,
    this.body,
  });

  factory PullRequestModel.fromJson(Map<String, dynamic> json) {
    final merged = json['merged_at'] != null;
    final rawState = json['state'] as String? ?? 'open';

    final state = merged
        ? PrState.merged
        : rawState == 'closed'
            ? PrState.closed
            : PrState.open;

    return PullRequestModel(
      number: json['number'] as int,
      title: json['title'] as String? ?? '',
      state: state,
      author: PrUser.fromJson(
          json['user'] as Map<String, dynamic>? ?? const {}),
      htmlUrl: json['html_url'] as String? ?? '',
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : null,
      mergedAt: json['merged_at'] != null
          ? DateTime.parse(json['merged_at'] as String)
          : null,
      closedAt: json['closed_at'] != null
          ? DateTime.parse(json['closed_at'] as String)
          : null,
      headBranch: (json['head'] as Map<String, dynamic>?)?['ref'] as String? ?? '',
      baseBranch: (json['base'] as Map<String, dynamic>?)?['ref'] as String? ?? '',
      labels: ((json['labels'] as List<dynamic>?) ?? [])
          .map((l) => PrLabel.fromJson(l as Map<String, dynamic>))
          .toList(),
      reviewers: ((json['requested_reviewers'] as List<dynamic>?) ?? [])
          .map((r) => PrUser.fromJson(r as Map<String, dynamic>))
          .toList(),
      assignees: ((json['assignees'] as List<dynamic>?) ?? [])
          .map((a) => PrUser.fromJson(a as Map<String, dynamic>))
          .toList(),
      comments: json['comments'] as int? ?? 0,
      additions: json['additions'] as int? ?? 0,
      deletions: json['deletions'] as int? ?? 0,
      changedFiles: json['changed_files'] as int? ?? 0,
      draft: json['draft'] as bool? ?? false,
      body: json['body'] as String?,
    );
  }

  String get stateLabel => switch (state) {
        PrState.open => draft ? 'Draft' : 'Open',
        PrState.closed => 'Closed',
        PrState.merged => 'Merged',
      };
}
