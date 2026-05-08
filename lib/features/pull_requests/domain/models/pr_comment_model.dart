/// A top-level conversation comment on a pull request (issue comment).
class PrIssueComment {
  final int id;
  final String userLogin;
  final String userAvatarUrl;
  final String body;
  final DateTime createdAt;
  final String htmlUrl;

  const PrIssueComment({
    required this.id,
    required this.userLogin,
    required this.userAvatarUrl,
    required this.body,
    required this.createdAt,
    required this.htmlUrl,
  });

  factory PrIssueComment.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>? ?? const {};
    return PrIssueComment(
      id: json['id'] as int? ?? 0,
      userLogin: user['login'] as String? ?? '',
      userAvatarUrl: user['avatar_url'] as String? ?? '',
      body: json['body'] as String? ?? '',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      htmlUrl: json['html_url'] as String? ?? '',
    );
  }
}

/// An inline review comment threaded into a PR diff.
class PrReviewComment {
  final int id;
  final String userLogin;
  final String userAvatarUrl;
  final String body;
  final String path;

  /// Line number on the new side of the diff. Null when the comment is on
  /// the old side or has been outdated by subsequent pushes.
  final int? line;

  /// Line number on the old side. Used as a fallback label when [line] is null.
  final int? originalLine;

  /// The diff hunk excerpt that precedes the line being commented on.
  final String diffHunk;

  final DateTime createdAt;
  final String htmlUrl;

  const PrReviewComment({
    required this.id,
    required this.userLogin,
    required this.userAvatarUrl,
    required this.body,
    required this.path,
    this.line,
    this.originalLine,
    required this.diffHunk,
    required this.createdAt,
    required this.htmlUrl,
  });

  factory PrReviewComment.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>? ?? const {};
    return PrReviewComment(
      id: json['id'] as int? ?? 0,
      userLogin: user['login'] as String? ?? '',
      userAvatarUrl: user['avatar_url'] as String? ?? '',
      body: json['body'] as String? ?? '',
      path: json['path'] as String? ?? '',
      line: json['line'] as int?,
      originalLine: json['original_line'] as int?,
      diffHunk: json['diff_hunk'] as String? ?? '',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      htmlUrl: json['html_url'] as String? ?? '',
    );
  }

  /// User-facing label for the line position ("Line 42" / "Line 17 (outdated)" / "General").
  String get lineLabel {
    if (line != null) return 'Line $line';
    if (originalLine != null) return 'Line $originalLine (outdated)';
    return 'General';
  }
}
