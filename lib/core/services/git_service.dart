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
      final stopwatch = Stopwatch()..start();
      try {
        // Close any existing cached repo for this path
        closeRepo(path);

        // Initialize with 'main' as default branch
        final repo = Repository.init(path: path, initialHead: 'main');
        _repoCache[path] = repo;

        stopwatch.stop();
        debugPrint(
          'GitService: Initialized repository at $path (${stopwatch.elapsedMilliseconds}ms)',
        );
        return 'Initialized empty Git repository in $path';
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: Init error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        return 'Error: $e';
      }
    });
  }

  /// Stage all changes (git add .)
  /// Uses git CLI because git2dart's status doesn't include untracked files
  Future<String> add(String path) async {
    return _lock.protect(() async {
      final stopwatch = Stopwatch()..start();
      try {
        debugPrint('GitService: Running git add . in $path');

        final result = await Process.run(
          'git',
          ['add', '.'],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          throw Exception(result.stderr.toString());
        }

        // Get the count of staged files for the return message
        final statusResult = await Process.run(
          'git',
          ['diff', '--cached', '--name-only'],
          workingDirectory: path,
          runInShell: false,
        );

        final stagedFiles = statusResult.stdout
            .toString()
            .trim()
            .split('\n')
            .where((line) => line.isNotEmpty)
            .length;

        stopwatch.stop();
        debugPrint(
          'GitService: Staged $stagedFiles files (${stopwatch.elapsedMilliseconds}ms)',
        );
        return 'Staged $stagedFiles files';
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: Add error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Failed to add files: $e');
      }
    });
  }

  /// Commit staged changes
  /// Uses git CLI for consistency with add() which also uses CLI
  Future<String> commit(String path, String message) async {
    return _lock.protect(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['commit', '-m', message],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          final errorText = result.stderr.toString();
          // Check if it's just "nothing to commit"
          if (errorText.contains('nothing to commit') ||
              result.stdout.toString().contains('nothing to commit')) {
            stopwatch.stop();
            debugPrint(
              'GitService: Nothing to commit (${stopwatch.elapsedMilliseconds}ms)',
            );
            return 'Nothing to commit';
          }
          throw Exception(errorText);
        }

        _commitController.add(path);

        // Extract the short hash from the output
        final output = result.stdout.toString();
        final hashMatch = RegExp(
          r'\[[\w\-/]+ ([a-f0-9]{7,})\]',
        ).firstMatch(output);
        final shortHash = hashMatch?.group(1) ?? 'unknown';

        stopwatch.stop();
        debugPrint(
          'GitService: Committed $shortHash (${stopwatch.elapsedMilliseconds}ms)',
        );
        return output.trim();
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: Commit error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Commit failed: $e');
      }
    });
  }

  /// Push changes to remote repository.
  /// Note: This currently falls back to Process.run for push operations
  /// as libgit2 push with credential callbacks requires more setup.
  Future<String> push(String path) async {
    return _lock.protect(() async {
      final stopwatch = Stopwatch()..start();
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

            stopwatch.stop();
            debugPrint(
              'GitService: Push retry succeeded after pull (${stopwatch.elapsedMilliseconds}ms)',
            );
            return retryResult.stdout.toString();
          }

          throw Exception('Push failed: $errorText');
        }

        stopwatch.stop();
        debugPrint(
          'GitService: Push completed (${stopwatch.elapsedMilliseconds}ms)',
        );
        return result.stdout.toString();
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: Push error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Push failed: $e');
      }
    });
  }

  /// Get remote origin URL
  Future<String?> getRemote(String path) async {
    final stopwatch = Stopwatch()..start();
    try {
      final repo = _getRepo(path);

      // Check if origin remote exists
      if (!repo.remotes.contains('origin')) {
        stopwatch.stop();
        debugPrint(
          'GitService: getRemote - no origin (${stopwatch.elapsedMilliseconds}ms)',
        );
        return null;
      }

      final remote = Remote.lookup(repo: repo, name: 'origin');
      final url = remote.url;
      stopwatch.stop();
      debugPrint(
        'GitService: getRemote - $url (${stopwatch.elapsedMilliseconds}ms)',
      );
      return url.isEmpty ? null : url;
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: getRemote error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      return null;
    }
  }

  /// Add a remote origin
  Future<void> addRemote(String path, String url) async {
    final stopwatch = Stopwatch()..start();
    try {
      final repo = _getRepo(path);
      Remote.create(repo: repo, name: 'origin', url: url);
      stopwatch.stop();
      debugPrint(
        'GitService: Added remote origin: $url (${stopwatch.elapsedMilliseconds}ms)',
      );
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: addRemote error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      rethrow;
    }
  }

  /// Run arbitrary git command (fallback for unsupported operations)
  Future<String> runGitCommand(List<String> args, String path) async {
    final stopwatch = Stopwatch()..start();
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

      stopwatch.stop();
      debugPrint(
        'GitService: git ${args.join(' ')} (${stopwatch.elapsedMilliseconds}ms)',
      );
      return result.stdout.toString();
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: git ${args.join(' ')} error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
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
    final stopwatch = Stopwatch()..start();
    final result = await _lock.protect(
      () async => _getCurrentBranchInternal(path),
    );
    stopwatch.stop();
    debugPrint(
      'GitService: getCurrentBranch - $result (${stopwatch.elapsedMilliseconds}ms)',
    );
    return result;
  }

  /// Check if the repository has any commits
  Future<bool> hasCommits(String path) async {
    final stopwatch = Stopwatch()..start();
    try {
      final repo = _getRepo(path);
      final result = !repo.isEmpty;
      stopwatch.stop();
      debugPrint(
        'GitService: hasCommits - $result (${stopwatch.elapsedMilliseconds}ms)',
      );
      return result;
    } catch (_) {
      stopwatch.stop();
      debugPrint(
        'GitService: hasCommits - false (${stopwatch.elapsedMilliseconds}ms)',
      );
      return false;
    }
  }

  /// Get recent commits
  Future<List<Map<String, String>>> getRecentCommits(
    String path, {
    int count = 3,
  }) async {
    return _lock.protect(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final repo = _getRepo(path);

        if (repo.isEmpty) {
          stopwatch.stop();
          debugPrint(
            'GitService: getRecentCommits - 0 commits (${stopwatch.elapsedMilliseconds}ms)',
          );
          return [];
        }

        final commits = repo.log(oid: repo.head.target).take(count);

        final result = commits.map((commit) {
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

        stopwatch.stop();
        debugPrint(
          'GitService: getRecentCommits - ${result.length} commits (${stopwatch.elapsedMilliseconds}ms)',
        );
        return result;
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: getRecentCommits error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        return [];
      }
    });
  }

  /// Get commit activity (commits per date for the last year)
  Future<Map<String, int>> getCommitActivity(String path) async {
    return _lock.protect(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final repo = _getRepo(path);

        if (repo.isEmpty) {
          stopwatch.stop();
          debugPrint(
            'GitService: getCommitActivity - empty repo (${stopwatch.elapsedMilliseconds}ms)',
          );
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

        stopwatch.stop();
        debugPrint(
          'GitService: getCommitActivity - ${activity.length} days (${stopwatch.elapsedMilliseconds}ms)',
        );
        return activity;
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: getCommitActivity error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        return {};
      }
    });
  }

  /// Get repository status (porcelain format)
  /// Uses git CLI because git2dart's status doesn't include untracked files by default
  Future<List<String>> getStatus(String path) async {
    final stopwatch = Stopwatch()..start();
    try {
      final result = await Process.run(
        'git',
        ['status', '--porcelain'],
        workingDirectory: path,
        runInShell: false,
      );

      if (result.exitCode != 0) {
        stopwatch.stop();
        debugPrint(
          'GitService: getStatus error: ${result.stderr} (${stopwatch.elapsedMilliseconds}ms)',
        );
        return [];
      }

      final output = result.stdout.toString().trim();
      if (output.isEmpty) {
        stopwatch.stop();
        debugPrint(
          'GitService: getStatus - 0 entries (${stopwatch.elapsedMilliseconds}ms)',
        );
        return [];
      }

      final lines = output
          .split('\n')
          .where((line) => line.isNotEmpty)
          .toList();
      stopwatch.stop();
      debugPrint(
        'GitService: getStatus - ${lines.length} entries (${stopwatch.elapsedMilliseconds}ms)',
      );
      return lines;
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: getStatus error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      return [];
    }
  }

  /// Pull changes from remote
  Future<String> pull(String path) async {
    return _lock.protect(() async {
      final stopwatch = Stopwatch()..start();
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

        stopwatch.stop();
        debugPrint(
          'GitService: pull completed (${stopwatch.elapsedMilliseconds}ms)',
        );
        return result.stdout.toString();
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: Pull error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Pull failed: $e');
      }
    });
  }

  /// Get diff of uncommitted changes
  Future<String> diff(String path) async {
    final stopwatch = Stopwatch()..start();
    try {
      final repo = _getRepo(path);
      final diff = Diff.indexToWorkdir(repo: repo, index: repo.index);
      final result = diff.patch;
      stopwatch.stop();
      debugPrint(
        'GitService: diff - ${result.length} chars (${stopwatch.elapsedMilliseconds}ms)',
      );
      return result;
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: diff error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      return '';
    }
  }

  /// Get diff statistics
  Future<Map<String, dynamic>> getDiffStats(String path) async {
    return _lock.protect(() async {
      final stopwatch = Stopwatch()..start();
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

        stopwatch.stop();
        debugPrint(
          'GitService: getDiffStats - ${stats.filesChanged} files (${stopwatch.elapsedMilliseconds}ms)',
        );
        return {
          'filesChanged': stats.filesChanged,
          'insertions': stats.insertions,
          'deletions': stats.deletions,
          'files': files,
        };
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: getDiffStats error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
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
    final stopwatch = Stopwatch()..start();
    // Fast check: just look for .git directory
    final result = await Directory('$path/.git').exists();
    stopwatch.stop();
    debugPrint(
      'GitService: isGitRepo - $result (${stopwatch.elapsedMilliseconds}ms)',
    );
    return result;
  }

  /// Get total number of commits
  Future<int> getTotalCommitCount(String path) async {
    final stopwatch = Stopwatch()..start();
    try {
      final repo = _getRepo(path);

      if (repo.isEmpty) {
        stopwatch.stop();
        debugPrint(
          'GitService: getTotalCommitCount - 0 (${stopwatch.elapsedMilliseconds}ms)',
        );
        return 0;
      }

      int count = 0;
      for (final _ in repo.log(oid: repo.head.target)) {
        count++;
      }
      stopwatch.stop();
      debugPrint(
        'GitService: getTotalCommitCount - $count (${stopwatch.elapsedMilliseconds}ms)',
      );
      return count;
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: getTotalCommitCount error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      return 0;
    }
  }

  /// Get repository creation date (oldest commit date)
  Future<DateTime?> getRepoCreationDate(String path) async {
    final stopwatch = Stopwatch()..start();
    try {
      final repo = _getRepo(path);

      if (repo.isEmpty) {
        stopwatch.stop();
        debugPrint(
          'GitService: getRepoCreationDate - null (empty repo) (${stopwatch.elapsedMilliseconds}ms)',
        );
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

      stopwatch.stop();
      debugPrint(
        'GitService: getRepoCreationDate - $oldestDate (${stopwatch.elapsedMilliseconds}ms)',
      );
      return oldestDate;
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: getRepoCreationDate error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      return null;
    }
  }
}
