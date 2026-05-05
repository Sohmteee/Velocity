import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/file_tree/domain/models/file_tree_node.dart';

void main() {
  group('GitFileStatus enum', () {
    test('has 6 values', () {
      expect(GitFileStatus.values.length, 6);
    });

    test('contains all expected values', () {
      expect(GitFileStatus.values, containsAll([
        GitFileStatus.clean,
        GitFileStatus.modified,
        GitFileStatus.added,
        GitFileStatus.deleted,
        GitFileStatus.renamed,
        GitFileStatus.untracked,
      ]));
    });
  });

  group('FileTreeNode construction', () {
    test('creates file node', () {
      final node = FileTreeNode(name: 'main.dart', path: 'lib/main.dart', isDirectory: false);
      expect(node.name, 'main.dart');
      expect(node.path, 'lib/main.dart');
      expect(node.isDirectory, false);
    });

    test('creates directory node', () {
      final node = FileTreeNode(name: 'lib', path: 'lib', isDirectory: true);
      expect(node.isDirectory, true);
    });

    test('children default to empty list', () {
      final node = FileTreeNode(name: 'f', path: 'f', isDirectory: false);
      expect(node.children, isEmpty);
    });

    test('stagedStatus defaults to clean', () {
      final node = FileTreeNode(name: 'f', path: 'f', isDirectory: false);
      expect(node.stagedStatus, GitFileStatus.clean);
    });

    test('unstagedStatus defaults to clean', () {
      final node = FileTreeNode(name: 'f', path: 'f', isDirectory: false);
      expect(node.unstagedStatus, GitFileStatus.clean);
    });

    test('isExpanded defaults to false', () {
      final node = FileTreeNode(name: 'f', path: 'f', isDirectory: true);
      expect(node.isExpanded, false);
    });
  });

  group('hasChanges', () {
    test('returns false when both staged and unstaged are clean', () {
      final node = FileTreeNode(name: 'f', path: 'f', isDirectory: false);
      expect(node.hasChanges, false);
    });

    test('returns true when stagedStatus is not clean', () {
      final node = FileTreeNode(
        name: 'f',
        path: 'f',
        isDirectory: false,
        stagedStatus: GitFileStatus.added,
      );
      expect(node.hasChanges, true);
    });

    test('returns true when unstagedStatus is not clean', () {
      final node = FileTreeNode(
        name: 'f',
        path: 'f',
        isDirectory: false,
        unstagedStatus: GitFileStatus.modified,
      );
      expect(node.hasChanges, true);
    });

    test('returns true when both are not clean', () {
      final node = FileTreeNode(
        name: 'f',
        path: 'f',
        isDirectory: false,
        stagedStatus: GitFileStatus.added,
        unstagedStatus: GitFileStatus.modified,
      );
      expect(node.hasChanges, true);
    });
  });

  group('displayStatus', () {
    test('returns unstagedStatus when not clean', () {
      final node = FileTreeNode(
        name: 'f',
        path: 'f',
        isDirectory: false,
        stagedStatus: GitFileStatus.added,
        unstagedStatus: GitFileStatus.modified,
      );
      expect(node.displayStatus, GitFileStatus.modified);
    });

    test('returns stagedStatus when unstagedStatus is clean', () {
      final node = FileTreeNode(
        name: 'f',
        path: 'f',
        isDirectory: false,
        stagedStatus: GitFileStatus.added,
        unstagedStatus: GitFileStatus.clean,
      );
      expect(node.displayStatus, GitFileStatus.added);
    });

    test('returns clean when both are clean', () {
      final node = FileTreeNode(name: 'f', path: 'f', isDirectory: false);
      expect(node.displayStatus, GitFileStatus.clean);
    });
  });

  group('hasDescendantChanges', () {
    test('returns false for directory with no changed descendants', () {
      final dir = FileTreeNode(
        name: 'src',
        path: 'src',
        isDirectory: true,
        children: [
          FileTreeNode(name: 'a.dart', path: 'src/a.dart', isDirectory: false),
          FileTreeNode(name: 'b.dart', path: 'src/b.dart', isDirectory: false),
        ],
      );
      expect(dir.hasDescendantChanges, false);
    });

    test('returns true for directory with changed file child', () {
      final dir = FileTreeNode(
        name: 'src',
        path: 'src',
        isDirectory: true,
        children: [
          FileTreeNode(
            name: 'a.dart',
            path: 'src/a.dart',
            isDirectory: false,
            unstagedStatus: GitFileStatus.modified,
          ),
        ],
      );
      expect(dir.hasDescendantChanges, true);
    });

    test('returns true for directory with changed nested child', () {
      final dir = FileTreeNode(
        name: 'lib',
        path: 'lib',
        isDirectory: true,
        children: [
          FileTreeNode(
            name: 'src',
            path: 'lib/src',
            isDirectory: true,
            children: [
              FileTreeNode(
                name: 'file.dart',
                path: 'lib/src/file.dart',
                isDirectory: false,
                stagedStatus: GitFileStatus.added,
              ),
            ],
          ),
        ],
      );
      expect(dir.hasDescendantChanges, true);
    });

    test('returns hasChanges for non-directory node', () {
      final file = FileTreeNode(
        name: 'f',
        path: 'f',
        isDirectory: false,
        unstagedStatus: GitFileStatus.deleted,
      );
      expect(file.hasDescendantChanges, true);
    });
  });

  group('changedFileCount', () {
    test('returns 0 for directory with no changes', () {
      final dir = FileTreeNode(
        name: 'd',
        path: 'd',
        isDirectory: true,
        children: [
          FileTreeNode(name: 'a', path: 'd/a', isDirectory: false),
          FileTreeNode(name: 'b', path: 'd/b', isDirectory: false),
        ],
      );
      expect(dir.changedFileCount, 0);
    });

    test('returns 1 for single changed file', () {
      final dir = FileTreeNode(
        name: 'd',
        path: 'd',
        isDirectory: true,
        children: [
          FileTreeNode(
            name: 'a',
            path: 'd/a',
            isDirectory: false,
            unstagedStatus: GitFileStatus.modified,
          ),
          FileTreeNode(name: 'b', path: 'd/b', isDirectory: false),
        ],
      );
      expect(dir.changedFileCount, 1);
    });

    test('counts recursively through nested directories', () {
      final dir = FileTreeNode(
        name: 'root',
        path: 'root',
        isDirectory: true,
        children: [
          FileTreeNode(
            name: 'sub',
            path: 'root/sub',
            isDirectory: true,
            children: [
              FileTreeNode(
                name: 'a',
                path: 'root/sub/a',
                isDirectory: false,
                stagedStatus: GitFileStatus.added,
              ),
              FileTreeNode(
                name: 'b',
                path: 'root/sub/b',
                isDirectory: false,
                unstagedStatus: GitFileStatus.modified,
              ),
            ],
          ),
          FileTreeNode(
            name: 'c',
            path: 'root/c',
            isDirectory: false,
            unstagedStatus: GitFileStatus.deleted,
          ),
        ],
      );
      expect(dir.changedFileCount, 3);
    });

    test('returns 1 for changed non-directory node', () {
      final file = FileTreeNode(
        name: 'f',
        path: 'f',
        isDirectory: false,
        unstagedStatus: GitFileStatus.modified,
      );
      expect(file.changedFileCount, 1);
    });

    test('returns 0 for clean non-directory node', () {
      final file = FileTreeNode(name: 'f', path: 'f', isDirectory: false);
      expect(file.changedFileCount, 0);
    });
  });

  group('compareTo (sorting)', () {
    test('directories come before files', () {
      final dir = FileTreeNode(name: 'z_dir', path: 'z_dir', isDirectory: true);
      final file = FileTreeNode(name: 'a_file', path: 'a_file', isDirectory: false);
      expect(dir.compareTo(file), lessThan(0));
    });

    test('files come after directories', () {
      final file = FileTreeNode(name: 'a_file', path: 'a_file', isDirectory: false);
      final dir = FileTreeNode(name: 'z_dir', path: 'z_dir', isDirectory: true);
      expect(file.compareTo(dir), greaterThan(0));
    });

    test('directories sort alphabetically (case insensitive)', () {
      final a = FileTreeNode(name: 'Alpha', path: 'Alpha', isDirectory: true);
      final b = FileTreeNode(name: 'beta', path: 'beta', isDirectory: true);
      expect(a.compareTo(b), lessThan(0));
    });

    test('files sort alphabetically (case insensitive)', () {
      final a = FileTreeNode(name: 'Zebra.dart', path: 'Zebra.dart', isDirectory: false);
      final b = FileTreeNode(name: 'apple.dart', path: 'apple.dart', isDirectory: false);
      expect(a.compareTo(b), greaterThan(0));
    });

    test('same name directory vs file: directory first', () {
      final dir = FileTreeNode(name: 'test', path: 'test', isDirectory: true);
      final file = FileTreeNode(name: 'test', path: 'test', isDirectory: false);
      expect(dir.compareTo(file), lessThan(0));
    });
  });

  group('sortRecursive', () {
    test('sorts children at all levels', () {
      final root = FileTreeNode(
        name: 'root',
        path: 'root',
        isDirectory: true,
        children: [
          FileTreeNode(name: 'z.dart', path: 'root/z.dart', isDirectory: false),
          FileTreeNode(name: 'a.dart', path: 'root/a.dart', isDirectory: false),
          FileTreeNode(name: 'lib', path: 'root/lib', isDirectory: true),
        ],
      );
      root.sortRecursive();
      expect(root.children[0].name, 'lib'); // directory first
      expect(root.children[1].name, 'a.dart');
      expect(root.children[2].name, 'z.dart');
    });

    test('sorts nested directories recursively', () {
      final root = FileTreeNode(
        name: 'root',
        path: 'root',
        isDirectory: true,
        children: [
          FileTreeNode(
            name: 'sub',
            path: 'root/sub',
            isDirectory: true,
            children: [
              FileTreeNode(name: 'c.dart', path: 'root/sub/c.dart', isDirectory: false),
              FileTreeNode(name: 'a.dart', path: 'root/sub/a.dart', isDirectory: false),
            ],
          ),
        ],
      );
      root.sortRecursive();
      expect(root.children[0].children[0].name, 'a.dart');
      expect(root.children[0].children[1].name, 'c.dart');
    });
  });
}
