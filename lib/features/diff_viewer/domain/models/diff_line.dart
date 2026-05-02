/// Represents the type of a diff line.
enum DiffLineType {
  /// Unchanged context line
  context,

  /// Added line (only in new file)
  addition,

  /// Removed line (only in old file)
  deletion,

  /// Hunk header (e.g. @@ -1,5 +1,7 @@)
  hunkHeader,

  /// File header (diff --git, index, ---, +++)
  fileHeader,
}

/// A single line in a parsed diff.
class DiffLine {
  final DiffLineType type;
  final String content;
  final int? oldLineNumber;
  final int? newLineNumber;

  const DiffLine({
    required this.type,
    required this.content,
    this.oldLineNumber,
    this.newLineNumber,
  });
}

/// A hunk (section) of a diff, containing consecutive changes.
class DiffHunk {
  final String header;
  final int oldStart;
  final int oldCount;
  final int newStart;
  final int newCount;
  final List<DiffLine> lines;

  const DiffHunk({
    required this.header,
    required this.oldStart,
    required this.oldCount,
    required this.newStart,
    required this.newCount,
    required this.lines,
  });
}

/// Parsed diff for a single file.
class FileDiff {
  final String filePath;
  final List<DiffHunk> hunks;
  final int additions;
  final int deletions;
  final bool isNewFile;
  final bool isDeletedFile;
  final bool isBinary;

  const FileDiff({
    required this.filePath,
    required this.hunks,
    required this.additions,
    required this.deletions,
    this.isNewFile = false,
    this.isDeletedFile = false,
    this.isBinary = false,
  });
}
