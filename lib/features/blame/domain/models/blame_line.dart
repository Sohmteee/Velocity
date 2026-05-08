/// One line of `git blame` output, with the commit metadata that produced it.
///
/// Multiple consecutive [BlameLine]s typically share the same [sha] when one
/// commit introduced a contiguous block — the UI uses [shouldShowCommitInfo]
/// to draw commit info only on the first line of each run.
class BlameLine {
  /// 1-based line number in the file's current contents.
  final int lineNumber;

  /// Full commit SHA.
  final String sha;

  /// First 7 chars of [sha] — the conventional short form.
  String get shortSha => sha.length >= 7 ? sha.substring(0, 7) : sha;

  /// Author of the commit that introduced this line.
  final String author;

  final String email;

  /// Author timestamp.
  final DateTime authorTime;

  /// Subject of the commit (first line of the commit message).
  final String summary;

  /// The line content as it appears in the file (no trailing newline).
  final String content;

  /// True when this line is from an uncommitted change in the working tree.
  /// `git blame` marks these with the all-zeros SHA.
  bool get isUncommitted => sha.split('').every((c) => c == '0');

  const BlameLine({
    required this.lineNumber,
    required this.sha,
    required this.author,
    required this.email,
    required this.authorTime,
    required this.summary,
    required this.content,
  });
}
