/// Severity of a code review finding.
enum ReviewSeverity { critical, warning, suggestion, praise }

/// A single code review finding tied to a file and optional line range.
class ReviewItem {
  final ReviewSeverity severity;
  final String file;
  final int? lineStart;
  final int? lineEnd;
  final String title;
  final String message;

  const ReviewItem({
    required this.severity,
    required this.file,
    this.lineStart,
    this.lineEnd,
    required this.title,
    required this.message,
  });

  String get severityLabel => switch (severity) {
        ReviewSeverity.critical => 'Critical',
        ReviewSeverity.warning => 'Warning',
        ReviewSeverity.suggestion => 'Suggestion',
        ReviewSeverity.praise => 'Good',
      };

  /// Parse a single JSON-like map into a ReviewItem.
  factory ReviewItem.fromMap(Map<String, dynamic> map) {
    final rawSeverity = (map['severity'] as String? ?? 'suggestion').toLowerCase();
    final severity = switch (rawSeverity) {
      'critical' || 'error' || 'bug' => ReviewSeverity.critical,
      'warning' || 'warn' => ReviewSeverity.warning,
      'praise' || 'good' || 'positive' => ReviewSeverity.praise,
      _ => ReviewSeverity.suggestion,
    };

    return ReviewItem(
      severity: severity,
      file: map['file'] as String? ?? '',
      lineStart: _parseInt(map['line_start'] ?? map['line']),
      lineEnd: _parseInt(map['line_end']),
      title: map['title'] as String? ?? 'Review item',
      message: map['message'] as String? ?? '',
    );
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }
}

/// Overall review result for a set of changes.
class CodeReviewResult {
  final String summary;
  final List<ReviewItem> items;
  final DateTime timestamp;

  const CodeReviewResult({
    required this.summary,
    required this.items,
    required this.timestamp,
  });

  int get criticalCount =>
      items.where((i) => i.severity == ReviewSeverity.critical).length;
  int get warningCount =>
      items.where((i) => i.severity == ReviewSeverity.warning).length;
  int get suggestionCount =>
      items.where((i) => i.severity == ReviewSeverity.suggestion).length;
  int get praiseCount =>
      items.where((i) => i.severity == ReviewSeverity.praise).length;
}
