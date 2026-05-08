/// A single git stash entry. Wraps the raw `Map<String, String>` produced by
/// [GitService.stashList] (which uses `git stash list --format=%gd|%s|%cr`).
///
/// We keep the parsing here so widgets don't have to remember the column order
/// and so we can lazily parse the branch name out of the subject line.
class StashEntry {
  /// Reflog selector — `stash@{0}`, `stash@{1}`, …
  final String selector;

  /// Subject line — typically `WIP on <branch>: <sha> <commit subject>` or
  /// `On <branch>: <user message>` when the user provided one.
  final String message;

  /// Relative time string from `%cr`, e.g. "2 hours ago".
  final String timeAgo;

  const StashEntry({
    required this.selector,
    required this.message,
    required this.timeAgo,
  });

  /// Numeric index — used by [GitService.stashPop] / `stashApply` / `stashDrop`.
  /// Falls back to 0 when the selector is malformed (defensive — git always
  /// emits the canonical format).
  int get index {
    final m = RegExp(r'stash@\{(\d+)\}').firstMatch(selector);
    if (m == null) return 0;
    return int.tryParse(m.group(1) ?? '0') ?? 0;
  }

  /// Pulls the branch name out of the subject when the format matches one of
  /// `WIP on <branch>:`, `On <branch>:`, or `<branch>:`. Returns null when
  /// the format doesn't match (caller should hide the chip rather than show
  /// a blank one).
  String? get branch {
    final wipMatch = RegExp(r'^WIP on ([^:]+):').firstMatch(message);
    if (wipMatch != null) return wipMatch.group(1);
    final onMatch = RegExp(r'^On ([^:]+):').firstMatch(message);
    if (onMatch != null) return onMatch.group(1);
    return null;
  }

  /// User-facing message — strips the `WIP on <branch>: <sha>` /
  /// `On <branch>:` prefix so the row doesn't show the branch twice.
  String get displayMessage {
    final wipMatch = RegExp(r'^WIP on [^:]+:\s*[a-f0-9]+\s*').firstMatch(message);
    if (wipMatch != null) return message.substring(wipMatch.end);
    final onMatch = RegExp(r'^On [^:]+:\s*').firstMatch(message);
    if (onMatch != null) return message.substring(onMatch.end);
    return message;
  }

  factory StashEntry.fromMap(Map<String, String> raw) => StashEntry(
        selector: raw['index'] ?? '',
        message: raw['message'] ?? '',
        timeAgo: raw['timeAgo'] ?? '',
      );
}
