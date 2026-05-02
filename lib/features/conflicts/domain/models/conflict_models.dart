/// A single conflict section within a file.
///
/// Each conflict section represents one `<<<<<<<` / `=======` / `>>>>>>>`
/// block, with the content from each side.
class ConflictSection {
  /// Lines from the current branch ("ours").
  final String ours;

  /// Lines from the incoming branch ("theirs").
  final String theirs;

  /// The starting line number (1-based) in the raw file.
  final int startLine;

  const ConflictSection({
    required this.ours,
    required this.theirs,
    required this.startLine,
  });
}

/// A file that has one or more merge conflicts.
class ConflictFile {
  /// Path relative to the repo root.
  final String path;

  /// Raw file content including conflict markers.
  final String rawContent;

  /// Parsed conflict sections.
  final List<ConflictSection> sections;

  const ConflictFile({
    required this.path,
    required this.rawContent,
    required this.sections,
  });

  /// File name (last path segment).
  String get fileName => path.split('/').last;

  /// Number of conflicts in this file.
  int get conflictCount => sections.length;

  /// Builds the full "ours" version of the file (accept all ours).
  String buildOursVersion() => _buildVersion(useOurs: true);

  /// Builds the full "theirs" version of the file (accept all theirs).
  String buildTheirsVersion() => _buildVersion(useOurs: false);

  String _buildVersion({required bool useOurs}) {
    final lines = rawContent.split('\n');
    final result = <String>[];
    var i = 0;

    while (i < lines.length) {
      if (lines[i].startsWith('<<<<<<<')) {
        // Skip the marker line
        i++;
        // Collect "ours" lines
        final oursLines = <String>[];
        while (i < lines.length && !lines[i].startsWith('=======')) {
          oursLines.add(lines[i]);
          i++;
        }
        // Skip =======
        if (i < lines.length) i++;
        // Collect "theirs" lines
        final theirsLines = <String>[];
        while (i < lines.length && !lines[i].startsWith('>>>>>>>')) {
          theirsLines.add(lines[i]);
          i++;
        }
        // Skip >>>>>>>
        if (i < lines.length) i++;

        result.addAll(useOurs ? oursLines : theirsLines);
      } else {
        result.add(lines[i]);
        i++;
      }
    }
    return result.join('\n');
  }

  /// Parses conflict markers from raw file content.
  static ConflictFile parse(String filePath, String content) {
    final lines = content.split('\n');
    final sections = <ConflictSection>[];
    var i = 0;

    while (i < lines.length) {
      if (lines[i].startsWith('<<<<<<<')) {
        final startLine = i + 1; // 1-based
        i++;
        // Collect "ours" lines
        final oursLines = <String>[];
        while (i < lines.length && !lines[i].startsWith('=======')) {
          oursLines.add(lines[i]);
          i++;
        }
        // Skip =======
        if (i < lines.length) i++;
        // Collect "theirs" lines
        final theirsLines = <String>[];
        while (i < lines.length && !lines[i].startsWith('>>>>>>>')) {
          theirsLines.add(lines[i]);
          i++;
        }
        // Skip >>>>>>>
        if (i < lines.length) i++;

        sections.add(ConflictSection(
          ours: oursLines.join('\n'),
          theirs: theirsLines.join('\n'),
          startLine: startLine,
        ));
      } else {
        i++;
      }
    }

    return ConflictFile(
      path: filePath,
      rawContent: content,
      sections: sections,
    );
  }
}
