/// Status of a GitHub Actions workflow run.
enum RunStatus { queued, inProgress, completed }

/// Conclusion of a completed workflow run.
enum RunConclusion {
  success,
  failure,
  cancelled,
  skipped,
  timedOut,
  actionRequired,
  neutral,
  unknown,
}

/// A single GitHub Actions workflow run.
class WorkflowRun {
  final int id;
  final String name;
  final String headBranch;
  final String event;
  final RunStatus status;
  final RunConclusion? conclusion;
  final String htmlUrl;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final int runNumber;
  final String? headCommitMessage;
  final String? headSha;

  const WorkflowRun({
    required this.id,
    required this.name,
    required this.headBranch,
    required this.event,
    required this.status,
    this.conclusion,
    required this.htmlUrl,
    required this.createdAt,
    this.updatedAt,
    required this.runNumber,
    this.headCommitMessage,
    this.headSha,
  });

  factory WorkflowRun.fromJson(Map<String, dynamic> json) {
    return WorkflowRun(
      id: json['id'] as int,
      name: json['name'] as String? ?? 'Workflow',
      headBranch: json['head_branch'] as String? ?? '',
      event: json['event'] as String? ?? '',
      status: _parseStatus(json['status'] as String?),
      conclusion: _parseConclusion(json['conclusion'] as String?),
      htmlUrl: json['html_url'] as String? ?? '',
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : null,
      runNumber: json['run_number'] as int? ?? 0,
      headCommitMessage:
          (json['head_commit'] as Map<String, dynamic>?)?['message'] as String?,
      headSha: json['head_sha'] as String?,
    );
  }

  /// Short (7-char) commit SHA.
  String get shortSha => headSha != null && headSha!.length >= 7
      ? headSha!.substring(0, 7)
      : headSha ?? '';

  /// A human-readable label for the run conclusion/status.
  String get statusLabel {
    if (status == RunStatus.queued) return 'Queued';
    if (status == RunStatus.inProgress) return 'In Progress';
    return switch (conclusion) {
      RunConclusion.success => 'Passed',
      RunConclusion.failure => 'Failed',
      RunConclusion.cancelled => 'Cancelled',
      RunConclusion.skipped => 'Skipped',
      RunConclusion.timedOut => 'Timed Out',
      RunConclusion.actionRequired => 'Action Required',
      RunConclusion.neutral => 'Neutral',
      _ => 'Unknown',
    };
  }

  static RunStatus _parseStatus(String? raw) {
    return switch (raw) {
      'queued' || 'waiting' || 'pending' || 'requested' => RunStatus.queued,
      'in_progress' => RunStatus.inProgress,
      _ => RunStatus.completed,
    };
  }

  static RunConclusion? _parseConclusion(String? raw) {
    if (raw == null) return null;
    return switch (raw) {
      'success' => RunConclusion.success,
      'failure' => RunConclusion.failure,
      'cancelled' => RunConclusion.cancelled,
      'skipped' => RunConclusion.skipped,
      'timed_out' => RunConclusion.timedOut,
      'action_required' => RunConclusion.actionRequired,
      'neutral' => RunConclusion.neutral,
      _ => RunConclusion.unknown,
    };
  }
}
