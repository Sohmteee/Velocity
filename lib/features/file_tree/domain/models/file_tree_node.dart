/// Represents the git status of a file in the working tree.
enum GitFileStatus {
  /// No changes — file is tracked and clean
  clean,

  /// Modified (tracked file has changes)
  modified,

  /// Added / new file (staged)
  added,

  /// Deleted
  deleted,

  /// Renamed
  renamed,

  /// Untracked (not in git)
  untracked,
}

/// A node in the repository file tree.
/// Can be either a directory (with children) or a file (leaf node).
class FileTreeNode implements Comparable<FileTreeNode> {
  final String name;
  final String path;
  final bool isDirectory;
  final List<FileTreeNode> children;

  /// For files: the staged status indicator (X in porcelain format)
  final GitFileStatus stagedStatus;

  /// For files: the unstaged/working tree status indicator (Y in porcelain format)
  final GitFileStatus unstagedStatus;

  /// Whether this directory node is expanded in the UI.
  bool isExpanded;

  FileTreeNode({
    required this.name,
    required this.path,
    required this.isDirectory,
    List<FileTreeNode>? children,
    this.stagedStatus = GitFileStatus.clean,
    this.unstagedStatus = GitFileStatus.clean,
    this.isExpanded = false,
  }) : children = children ?? [];

  /// Whether this file has any changes (staged or unstaged).
  bool get hasChanges =>
      stagedStatus != GitFileStatus.clean ||
      unstagedStatus != GitFileStatus.clean;

  /// The most relevant status to display (prefers unstaged, falls back to staged).
  GitFileStatus get displayStatus =>
      unstagedStatus != GitFileStatus.clean ? unstagedStatus : stagedStatus;

  /// For directories: whether any descendant has changes.
  bool get hasDescendantChanges {
    if (!isDirectory) return hasChanges;
    return children.any((c) => c.isDirectory ? c.hasDescendantChanges : c.hasChanges);
  }

  /// Count of changed files in this directory (recursive).
  int get changedFileCount {
    if (!isDirectory) return hasChanges ? 1 : 0;
    return children.fold(0, (sum, c) => sum + c.changedFileCount);
  }

  /// Sort: directories first, then alphabetically.
  @override
  int compareTo(FileTreeNode other) {
    if (isDirectory && !other.isDirectory) return -1;
    if (!isDirectory && other.isDirectory) return 1;
    return name.toLowerCase().compareTo(other.name.toLowerCase());
  }

  /// Sort children recursively.
  void sortRecursive() {
    children.sort();
    for (final child in children) {
      if (child.isDirectory) child.sortRecursive();
    }
  }
}
