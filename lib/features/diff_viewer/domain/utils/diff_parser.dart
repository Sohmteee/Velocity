import 'package:velocity/features/diff_viewer/domain/models/diff_line.dart';

/// Parses a unified diff string into a structured [FileDiff].
class DiffParser {
  static final _hunkHeaderRegex = RegExp(r'^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@(.*)$');

  /// Parse a unified diff string for a single file.
  static FileDiff parse(String diffText, String filePath) {
    final lines = diffText.split('\n');
    final hunks = <DiffHunk>[];
    int additions = 0;
    int deletions = 0;
    bool isNewFile = false;
    bool isDeletedFile = false;
    bool isBinary = false;

    List<DiffLine> currentLines = [];
    String currentHeader = '';
    int oldStart = 0;
    int oldCount = 0;
    int newStart = 0;
    int newCount = 0;
    int oldLine = 0;
    int newLine = 0;

    for (final line in lines) {
      // Check for binary files
      if (line.startsWith('Binary files')) {
        isBinary = true;
        continue;
      }

      // Check for new/deleted file markers
      if (line.startsWith('new file mode')) {
        isNewFile = true;
        continue;
      }
      if (line.startsWith('deleted file mode')) {
        isDeletedFile = true;
        continue;
      }

      // File headers — skip
      if (line.startsWith('diff --git') ||
          line.startsWith('index ') ||
          line.startsWith('--- ') ||
          line.startsWith('+++ ')) {
        continue;
      }

      // Hunk header
      final hunkMatch = _hunkHeaderRegex.firstMatch(line);
      if (hunkMatch != null) {
        // Save previous hunk if any
        if (currentLines.isNotEmpty) {
          hunks.add(DiffHunk(
            header: currentHeader,
            oldStart: oldStart,
            oldCount: oldCount,
            newStart: newStart,
            newCount: newCount,
            lines: List.unmodifiable(currentLines),
          ));
        }

        oldStart = int.parse(hunkMatch.group(1)!);
        oldCount = int.tryParse(hunkMatch.group(2) ?? '1') ?? 1;
        newStart = int.parse(hunkMatch.group(3)!);
        newCount = int.tryParse(hunkMatch.group(4) ?? '1') ?? 1;
        currentHeader = line;
        currentLines = [];
        oldLine = oldStart;
        newLine = newStart;

        currentLines.add(DiffLine(
          type: DiffLineType.hunkHeader,
          content: line,
        ));
        continue;
      }

      // Content lines (only inside a hunk)
      if (oldLine == 0 && newLine == 0) continue;

      if (line.startsWith('+')) {
        additions++;
        currentLines.add(DiffLine(
          type: DiffLineType.addition,
          content: line.substring(1),
          newLineNumber: newLine,
        ));
        newLine++;
      } else if (line.startsWith('-')) {
        deletions++;
        currentLines.add(DiffLine(
          type: DiffLineType.deletion,
          content: line.substring(1),
          oldLineNumber: oldLine,
        ));
        oldLine++;
      } else if (line.startsWith(' ')) {
        currentLines.add(DiffLine(
          type: DiffLineType.context,
          content: line.substring(1),
          oldLineNumber: oldLine,
          newLineNumber: newLine,
        ));
        oldLine++;
        newLine++;
      } else if (line == r'\ No newline at end of file') {
        // Skip this marker
        continue;
      }
    }

    // Save last hunk
    if (currentLines.isNotEmpty) {
      hunks.add(DiffHunk(
        header: currentHeader,
        oldStart: oldStart,
        oldCount: oldCount,
        newStart: newStart,
        newCount: newCount,
        lines: List.unmodifiable(currentLines),
      ));
    }

    return FileDiff(
      filePath: filePath,
      hunks: hunks,
      additions: additions,
      deletions: deletions,
      isNewFile: isNewFile,
      isDeletedFile: isDeletedFile,
      isBinary: isBinary,
    );
  }

  /// Parse a full commit diff (may contain multiple files) into a list of [FileDiff].
  static List<FileDiff> parseCommitDiff(String rawDiff) {
    final fileDiffs = <FileDiff>[];
    // Split by "diff --git" boundaries (lookahead so we keep the marker)
    final sections = rawDiff.split(RegExp(r'(?=diff --git )'));

    for (final section in sections) {
      if (section.trim().isEmpty) continue;

      // Extract file path from "diff --git a/path b/path"
      final headerMatch = RegExp(
        r'^diff --git a/(.*?) b/(.*)$',
        multiLine: true,
      ).firstMatch(section);
      if (headerMatch == null) continue;

      final filePath = headerMatch.group(2) ?? headerMatch.group(1) ?? 'unknown';
      final fileDiff = parse(section, filePath);
      fileDiffs.add(fileDiff);
    }

    return fileDiffs;
  }

  /// Produce paired rows for side-by-side display.
  /// Each row is a (left, right) pair where either side can be null.
  static List<(DiffLine?, DiffLine?)> toSideBySide(DiffHunk hunk) {
    final rows = <(DiffLine?, DiffLine?)>[];
    final lines = hunk.lines;
    int i = 0;

    while (i < lines.length) {
      final line = lines[i];

      if (line.type == DiffLineType.hunkHeader) {
        // Hunk header spans both sides
        rows.add((line, line));
        i++;
        continue;
      }

      if (line.type == DiffLineType.context) {
        rows.add((line, line));
        i++;
        continue;
      }

      // Collect consecutive deletions and additions to pair them
      final deletions = <DiffLine>[];
      final additions = <DiffLine>[];

      while (i < lines.length && lines[i].type == DiffLineType.deletion) {
        deletions.add(lines[i]);
        i++;
      }
      while (i < lines.length && lines[i].type == DiffLineType.addition) {
        additions.add(lines[i]);
        i++;
      }

      // Pair them up
      final maxLen = deletions.length > additions.length
          ? deletions.length
          : additions.length;
      for (int j = 0; j < maxLen; j++) {
        rows.add((
          j < deletions.length ? deletions[j] : null,
          j < additions.length ? additions[j] : null,
        ));
      }
    }

    return rows;
  }
}
