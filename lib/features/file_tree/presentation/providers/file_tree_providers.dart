import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/features/file_tree/domain/models/file_tree_node.dart';

/// Builds a [FileTreeNode] tree from tracked files + git status.
final fileTreeProvider =
    FutureProvider.family<FileTreeNode, String>((ref, path) async {
  final trackedFiles = await ref.watch(trackedFilesProvider(path).future);
  final statusLines = await ref.watch(projectStatusProvider(path).future);

  // Parse status into a map: filePath → (stagedStatus, unstagedStatus)
  final statusMap = <String, (GitFileStatus, GitFileStatus)>{};
  for (final line in statusLines) {
    if (line.length < 3) continue;
    final x = line[0]; // staged indicator
    final y = line[1]; // unstaged indicator
    final filePath = line.substring(3);

    statusMap[filePath] = (_parseStatusChar(x), _parseStatusChar(y));
  }

  // Build tree from tracked files
  final root = FileTreeNode(
    name: '',
    path: '',
    isDirectory: true,
    isExpanded: true,
  );

  // Add tracked files
  for (final file in trackedFiles) {
    final status = statusMap[file];
    _insertPath(
      root,
      file,
      stagedStatus: status?.$1 ?? GitFileStatus.clean,
      unstagedStatus: status?.$2 ?? GitFileStatus.clean,
    );
    // Remove from statusMap so we know what's left (untracked)
    statusMap.remove(file);
  }

  // Add remaining untracked files (those in statusMap but not in tracked files)
  for (final entry in statusMap.entries) {
    _insertPath(
      root,
      entry.key,
      stagedStatus: entry.value.$1,
      unstagedStatus: entry.value.$2,
    );
  }

  // Sort the tree
  root.sortRecursive();

  return root;
});

/// Insert a file path into the tree, creating intermediate directory nodes.
void _insertPath(
  FileTreeNode root,
  String filePath, {
  required GitFileStatus stagedStatus,
  required GitFileStatus unstagedStatus,
}) {
  final parts = filePath.split('/');
  var current = root;
  var currentPath = '';

  for (int i = 0; i < parts.length; i++) {
    final part = parts[i];
    currentPath = currentPath.isEmpty ? part : '$currentPath/$part';
    final isLast = i == parts.length - 1;

    if (isLast) {
      // Leaf node (file)
      // Check if it already exists (shouldn't normally, but be safe)
      final existingIndex = current.children.indexWhere((c) => c.name == part && !c.isDirectory);
      if (existingIndex == -1) {
        current.children.add(FileTreeNode(
          name: part,
          path: currentPath,
          isDirectory: false,
          stagedStatus: stagedStatus,
          unstagedStatus: unstagedStatus,
        ));
      }
    } else {
      // Directory node — find or create
      var dirIndex = current.children.indexWhere((c) => c.name == part && c.isDirectory);
      if (dirIndex == -1) {
        current.children.add(FileTreeNode(
          name: part,
          path: currentPath,
          isDirectory: true,
          isExpanded: false,
        ));
        dirIndex = current.children.length - 1;
      }
      current = current.children[dirIndex];
    }
  }
}

GitFileStatus _parseStatusChar(String char) {
  return switch (char) {
    'M' => GitFileStatus.modified,
    'A' => GitFileStatus.added,
    'D' => GitFileStatus.deleted,
    'R' => GitFileStatus.renamed,
    '?' => GitFileStatus.untracked,
    _ => GitFileStatus.clean,
  };
}
