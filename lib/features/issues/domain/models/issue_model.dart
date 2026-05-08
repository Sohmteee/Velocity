import 'package:velocity/features/pull_requests/domain/models/pull_request_model.dart'
    show PrLabel, PrUser;

/// State of an issue.
enum IssueState { open, closed }

/// A single GitHub issue. Mirrors `PullRequestModel` but drops PR-specific
/// fields (head/base branch, merged-at, additions/deletions). We reuse
/// [PrUser] and [PrLabel] from the PR feature since those types are
/// identical and there's no value in duplicating them.
class IssueModel {
  final int number;
  final String title;
  final IssueState state;
  final PrUser author;
  final String htmlUrl;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? closedAt;
  final List<PrLabel> labels;
  final List<PrUser> assignees;
  final int comments;
  final String? body;

  const IssueModel({
    required this.number,
    required this.title,
    required this.state,
    required this.author,
    required this.htmlUrl,
    required this.createdAt,
    this.updatedAt,
    this.closedAt,
    required this.labels,
    required this.assignees,
    required this.comments,
    this.body,
  });

  /// Parses GitHub's `/repos/{owner}/{repo}/issues` payload.
  ///
  /// **NB:** the `/issues` endpoint returns *both* issues and PRs. Callers
  /// must filter out anything where `pull_request != null` before mapping.
  factory IssueModel.fromJson(Map<String, dynamic> json) {
    final rawState = json['state'] as String? ?? 'open';
    final state = rawState == 'closed' ? IssueState.closed : IssueState.open;
    return IssueModel(
      number: json['number'] as int,
      title: json['title'] as String? ?? '',
      state: state,
      author: PrUser.fromJson(
        json['user'] as Map<String, dynamic>? ?? const {},
      ),
      htmlUrl: json['html_url'] as String? ?? '',
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : null,
      closedAt: json['closed_at'] != null
          ? DateTime.parse(json['closed_at'] as String)
          : null,
      labels: ((json['labels'] as List<dynamic>?) ?? [])
          .map((l) => PrLabel.fromJson(l as Map<String, dynamic>))
          .toList(),
      assignees: ((json['assignees'] as List<dynamic>?) ?? [])
          .map((a) => PrUser.fromJson(a as Map<String, dynamic>))
          .toList(),
      comments: json['comments'] as int? ?? 0,
      body: json['body'] as String?,
    );
  }

  String get stateLabel => switch (state) {
        IssueState.open => 'Open',
        IssueState.closed => 'Closed',
      };
}
