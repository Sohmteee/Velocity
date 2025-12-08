import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:git2dart/git2dart.dart';
// Must import dll_init BEFORE git2dart to set up DLL search path on Windows
// ignore: unused_import
import 'package:velocity/core/utils/dll_init.dart';
import 'package:velocity/core/utils/mutex.dart';

/// GitService using libgit2 via FFI for blazingly fast Git operations.
/// No subprocess spawning - all operations are in-memory.
class GitService {
  final _commitController = StreamController<String>.broadcast();
  final _lock = Mutex();

  /// Cache of open repositories for performance
  final Map<String, Repository> _repoCache = {};

  Stream<String> get onCommit => _commitController.stream;

  GitService();

  /// Get or open a repository (cached for performance)
  Repository _getRepo(String path) {
    if (_repoCache.containsKey(path)) {
      return _repoCache[path]!;
    }
    final repo = Repository.open(path);
    _repoCache[path] = repo;
    return repo;
  }

  /// Close a cached repository (call when project is closed)
  void closeRepo(String path) {
    if (_repoCache.containsKey(path)) {
      _repoCache[path]!.free();
      _repoCache.remove(path);
    }
  }

  /// Dispose resources. Call this on app shutdown.
  void dispose() {
    for (final repo in _repoCache.values) {
      try {
        repo.free();
      } catch (_) {}
    }
    _repoCache.clear();
    _commitController.close();
  }

  /// Initialize a new git repository
  Future<String> init(String path) async {
    return _lock.protect(() async {
      try {
        // Close any existing cached repo for this path
        closeRepo(path);

        // Initialize with 'main' as default branch
        final repo = Repository.init(path: path, initialHead: 'main');
        _repoCache[path] = repo;

        debugPrint('GitService: Initialized repository at $path');
        return 'Initialized empty Git repository in $path';
      } catch (e) {
        debugPrint('GitService: Init error: $e');
        return 'Error: $e';
      }
    });
  }

  /// Stage all changes (git add .)
  Future<String> add(String path) async {
    return _lock.protect(() async {
      try {
        debugPrint('GitService: Running git add . in $path');
        final repo = _getRepo(path);
        final index = repo.index;

        // Get status to find all changed/new files
        final status = repo.status;
        final filesToAdd = <String>[];

        for (final entry in status.entries) {
          final flags = entry.value;
          // Add new and modified files
          if (flags.contains(GitStatus.wtNew) ||
              flags.contains(GitStatus.wtModified) ||
              flags.contains(GitStatus.wtDeleted) ||
              flags.contains(GitStatus.wtRenamed) ||
              flags.contains(GitStatus.wtTypeChange)) {
            filesToAdd.add(entry.key);
          }
        }

        if (filesToAdd.isNotEmpty) {
          // Add all files to the index
          for (final file in filesToAdd) {
            try {
              if (status[file]?.contains(GitStatus.wtDeleted) == true) {
                index.remove(file);
              } else {
                index.add(file);
              }
            } catch (e) {
              debugPrint('GitService: Could not add $file: $e');
            }
          }
          index.write();
        }

        debugPrint('GitService: Staged ${filesToAdd.length} files');
        return 'Staged ${filesToAdd.length} files';
      } catch (e) {
        debugPrint('GitService: Add error: $e');
        throw Exception('Failed to add files: $e');
      }
    });
  }

  /// Commit staged changes
  Future<String> commit(String path, String message) async {
    return _lock.protect(() async {
      try {
        final repo = _getRepo(path);
        final signature = repo.defaultSignature;

        final index = repo.index;
        index.write();
        final treeOid = index.writeTree();

        // Get parent commits (empty for first commit)
        final List<Commit> parents = [];
        if (!repo.isEmpty) {
          try {
            parents.add(Commit.lookup(repo: repo, oid: repo.head.target));
          } catch (_) {
            // No HEAD yet, first commit
          }
        }

        final oid = Commit.create(
          repo: repo,
          updateRef: 'HEAD',
          author: signature,
          committer: signature,
          message: message,
          tree: Tree.lookup(repo: repo, oid: treeOid),
          parents: parents,
        );

        _commitController.add(path);

        final shortHash = oid.sha.substring(0, 7);
        debugPrint('GitService: Committed $shortHash');
        return '[${_getCurrentBranchInternal(path)} $shortHash] ${message.split('\n').first}';
      } catch (e) {
        debugPrint('GitService: Commit error: $e');
        throw Exception('Commit failed: $e');
      }
    });
  }

  /// Push changes to remote repository.
  /// Note: This currently falls back to Process.run for push operations
  /// as libgit2 push with credential callbacks requires more setup.
  Future<String> push(String path) async {
    return _lock.protect(() async {
      try {
        // For now, use Process.run for push as it handles credentials via git credential manager
        // libgit2 push requires explicit credential callbacks which need GitHubAuthService integration
        final result = await Process.run(
          'git',
          ['push'],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          final errorText = result.stderr.toString();

          // Check if this is a non-fast-forward rejection
          if (errorText.contains('non-fast-forward') ||
              errorText.contains('rejected') ||
              errorText.contains('failed to push') ||
              errorText.contains('fetch first')) {
            debugPrint(
              'GitService: Push rejected, attempting pull and retry...',
            );

            // Get the current branch
            final branch = _getCurrentBranchInternal(path);

            // Pull with allow-unrelated-histories
            final pullResult = await Process.run(
              'git',
              [
                'pull',
                'origin',
                branch,
                '--allow-unrelated-histories',
                '--no-rebase',
              ],
              workingDirectory: path,
              runInShell: false,
            );

            if (pullResult.exitCode != 0) {
              throw Exception(
                'Push failed: Remote has changes. Pull failed: ${pullResult.stderr}',
              );
            }

            // Retry push
            final retryResult = await Process.run(
              'git',
              ['push'],
              workingDirectory: path,
              runInShell: false,
            );

            if (retryResult.exitCode != 0) {
              throw Exception('Push retry failed: ${retryResult.stderr}');
            }

            debugPrint('GitService: Push retry succeeded after pull');
            return retryResult.stdout.toString();
          }

          throw Exception('Push failed: $errorText');
        }

        return result.stdout.toString();
      } catch (e) {
        debugPrint('GitService: Push error: $e');
        throw Exception('Push failed: $e');
      }
    });
  }

  /// Get remote origin URL
  Future<String?> getRemote(String path) async {
    try {
      final repo = _getRepo(path);

      // Check if origin remote exists
      if (!repo.remotes.contains('origin')) {
        return null;
      }

      final remote = Remote.lookup(repo: repo, name: 'origin');
      final url = remote.url;
      return url.isEmpty ? null : url;
    } catch (e) {
      debugPrint('GitService: getRemote error: $e');
      return null;
    }
  }

  /// Add a remote origin
  Future<void> addRemote(String path, String url) async {
    try {
      final repo = _getRepo(path);
      Remote.create(repo: repo, name: 'origin', url: url);
      debugPrint('GitService: Added remote origin: $url');
    } catch (e) {
      debugPrint('GitService: addRemote error: $e');
      rethrow;
    }
  }

  /// Run arbitrary git command (fallback for unsupported operations)
  Future<String> runGitCommand(List<String> args, String path) async {
    try {
      final result = await Process.run(
        'git',
        args,
        workingDirectory: path,
        runInShell: false,
      );

      if (result.exitCode != 0) {
        throw Exception(result.stderr.toString());
      }

      return result.stdout.toString();
    } catch (e) {
      rethrow;
    }
  }

  /// Internal method to get current branch name
  String _getCurrentBranchInternal(String path) {
    try {
      final repo = _getRepo(path);

      // Check if repo is empty (no commits yet)
      if (repo.isEmpty) {
        return 'main';
      }

      return repo.head.shorthand;
    } catch (e) {
      debugPrint('GitService: getCurrentBranch error: $e');
      return 'main';
    }
  }

  /// Get current branch name
  Future<String> getCurrentBranch(String path) async {
    return _lock.protect(() async => _getCurrentBranchInternal(path));
  }

  /// Check if the repository has any commits
  Future<bool> hasCommits(String path) async {
    try {
      final repo = _getRepo(path);
      return !repo.isEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Get recent commits
  Future<List<Map<String, String>>> getRecentCommits(
    String path, {
    int count = 3,
  }) async {
    return _lock.protect(() async {
      try {
        final repo = _getRepo(path);

        if (repo.isEmpty) {
          return [];
        }

        final commits = repo.log(oid: repo.head.target).take(count);

        return commits.map((commit) {
          final email = commit.author.email;

          // Extract GitHub username from email
          String? username;
          if (email.contains('@users.noreply.github.com')) {
            final localPart = email.split('@').first;
            if (localPart.contains('+')) {
              username = localPart.split('+').last;
            } else {
              username = localPart;
            }
          } else if (email.contains('@')) {
            username = email.split('@').first;
          }

          return {
            'hash': commit.oid.sha.substring(0, 7),
            'author': commit.author.name,
            'email': email,
            'username': username ?? commit.author.name,
            'date': DateTime.fromMillisecondsSinceEpoch(
              commit.time * 1000,
            ).toIso8601String(),
            'message': commit.message.trim(),
          };
        }).toList();
      } catch (e) {
        debugPrint('Git Log Error: $e');
        return [];
      }
    });
  }

  /// Get commit activity (commits per date for the last year)
  Future<Map<String, int>> getCommitActivity(String path) async {
    return _lock.protect(() async {
      try {
        final repo = _getRepo(path);

        if (repo.isEmpty) {
          return {};
        }

        final oneYearAgo = DateTime.now().subtract(const Duration(days: 365));
        final Map<String, int> activity = {};

        for (final commit in repo.log(oid: repo.head.target)) {
          final commitDate = DateTime.fromMillisecondsSinceEpoch(
            commit.time * 1000,
          );

          if (commitDate.isBefore(oneYearAgo)) {
            break; // Stop when we go beyond one year
          }

          final dateStr =
              '${commitDate.year}-${commitDate.month.toString().padLeft(2, '0')}-${commitDate.day.toString().padLeft(2, '0')}';
          activity[dateStr] = (activity[dateStr] ?? 0) + 1;
        }

        return activity;
      } catch (e) {
        debugPrint('Git Activity Error: $e');
        return {};
      }
    });
  }

  /// Get repository status (porcelain format)
  Future<List<String>> getStatus(String path) async {
    try {
      final repo = _getRepo(path);
      final status = repo.status;

      return status.entries.map((entry) {
        final flags = entry.value;
        String prefix = '??';

        // Index (staged) changes
        if (flags.contains(GitStatus.indexNew)) {
          prefix = 'A ';
        } else if (flags.contains(GitStatus.indexModified)) {
          prefix = 'M ';
        } else if (flags.contains(GitStatus.indexDeleted)) {
          prefix = 'D ';
        } else if (flags.contains(GitStatus.indexRenamed)) {
          prefix = 'R ';
        }
        // Worktree (unstaged) changes
        else if (flags.contains(GitStatus.wtModified)) {
          prefix = ' M';
        } else if (flags.contains(GitStatus.wtDeleted)) {
          prefix = ' D';
        } else if (flags.contains(GitStatus.wtNew)) {
          prefix = '??';
        }

        return '$prefix ${entry.key}';
      }).toList();
    } catch (e) {
      debugPrint('Git Status Error: $e');
      return [];
    }
  }

  /// Pull changes from remote
  Future<String> pull(String path) async {
    return _lock.protect(() async {
      try {
        // Use Process.run for pull as it handles credentials via git credential manager
        final result = await Process.run(
          'git',
          ['pull'],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          throw Exception(result.stderr.toString());
        }

        return result.stdout.toString();
      } catch (e) {
        debugPrint('GitService: Pull error: $e');
        throw Exception('Pull failed: $e');
      }
    });
  }

  /// Get diff of uncommitted changes
  Future<String> diff(String path) async {
    try {
      final repo = _getRepo(path);
      final diff = Diff.indexToWorkdir(repo: repo, index: repo.index);
      return diff.patch;
    } catch (e) {
      debugPrint('Git Diff Error: $e');
      return '';
    }
  }

  /// Get diff statistics
  Future<Map<String, dynamic>> getDiffStats(String path) async {
    return _lock.protect(() async {
      try {
        final repo = _getRepo(path);

        // Get diff between HEAD and working directory
        Diff diff;
        try {
          final headCommit = Commit.lookup(repo: repo, oid: repo.head.target);
          diff = Diff.treeToWorkdir(repo: repo, tree: headCommit.tree);
        } catch (_) {
          // No HEAD, get index to workdir diff
          diff = Diff.indexToWorkdir(repo: repo, index: repo.index);
        }

        final stats = diff.stats;
        final List<Map<String, dynamic>> files = [];

        // Get per-file stats
        for (int i = 0; i < diff.length; i++) {
          final delta = diff.deltas.elementAt(i);
          // Note: libgit2 doesn't provide per-file line stats easily
          // We can get file paths but line counts require parsing patches
          files.add({
            'file': delta.newFile.path,
            'insertions': 0, // Would need patch parsing
            'deletions': 0, // Would need patch parsing
          });
        }

        return {
          'filesChanged': stats.filesChanged,
          'insertions': stats.insertions,
          'deletions': stats.deletions,
          'files': files,
        };
      } catch (e) {
        debugPrint('Git Diff Stats Error: $e');
        return {
          'filesChanged': 0,
          'insertions': 0,
          'deletions': 0,
          'files': <Map<String, dynamic>>[],
        };
      }
    });
  }

  /// Check if path is a git repository
  Future<bool> isGitRepo(String path) async {
    // Fast check: just look for .git directory
    return await Directory('$path/.git').exists();
  }

  /// Get total number of commits
  Future<int> getTotalCommitCount(String path) async {
    try {
      final repo = _getRepo(path);

      if (repo.isEmpty) {
        return 0;
      }

      int count = 0;
      for (final _ in repo.log(oid: repo.head.target)) {
        count++;
      }
      return count;
    } catch (e) {
      debugPrint('GitService: Error getting total commit count: $e');
      return 0;
    }
  }

  /// Get repository creation date (oldest commit date)
  Future<DateTime?> getRepoCreationDate(String path) async {
    try {
      final repo = _getRepo(path);

      if (repo.isEmpty) {
        return null;
      }

      DateTime? oldestDate;

      // Walk through all commits to find the oldest
      for (final commit in repo.log(oid: repo.head.target)) {
        final commitDate = DateTime.fromMillisecondsSinceEpoch(
          commit.time * 1000,
        );
        if (oldestDate == null || commitDate.isBefore(oldestDate)) {
          oldestDate = commitDate;
        }
      }

      return oldestDate;
    } catch (e) {
      debugPrint('GitService: Error getting repo creation date: $e');
      return null;
    }
  }
}
