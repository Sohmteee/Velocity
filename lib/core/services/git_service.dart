import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:git2dart/git2dart.dart';
// Must import dll_init BEFORE git2dart to set up DLL search path on Windows
// ignore: unused_import
import 'package:velocity/core/utils/dll_init.dart';
import 'package:velocity/core/utils/mutex.dart';
import 'package:velocity/core/utils/semaphore.dart';
import 'package:velocity/core/services/rust_git_service.dart';

/// Exception thrown when Git detects a repository ownership mismatch.
class GitDubiousOwnershipException implements Exception {
  final String path;
  final String message;
  final String suggestedCommand;

  GitDubiousOwnershipException(this.path, this.message)
      : suggestedCommand =
            'git config --global --add safe.directory "${path.replaceAll('\\', '/')}"';

  @override
  String toString() => 'GitDubiousOwnershipException: $message';
}

/// GitService using libgit2 via FFI for blazingly fast Git operations.
/// No subprocess spawning - all operations are in-memory.
class GitService {
  final RustGitService _rustGitService;
  final _commitController = StreamController<String>.broadcast();
  final _lock = ReadWriteMutex();

  /// Limits concurrent git subprocess spawns to avoid overwhelming the OS.
  final _processSemaphore = Semaphore(3);

  /// Cache of open repositories for performance (LRU-style).
  /// Size 12 accommodates typical user setups (6-10 projects) without eviction.
  final Map<String, Repository> _repoCache = {};
  final List<String> _repoCacheOrder = []; // Track access order for LRU
  static const int _maxCacheSize = 12;

  Stream<String> get onCommit => _commitController.stream;

  GitService({RustGitService? rustGitService})
      : _rustGitService = rustGitService ?? RustGitService.instance;

  /// Get or open a repository (cached with LRU eviction).
  /// Synchronous — prefer [_getRepoAsync] for non-critical paths to avoid
  /// blocking the UI isolate on [Repository.open].
  Repository _getRepo(String path) {
    if (_repoCache.containsKey(path)) {
      // Move to end of LRU order (most recently used)
      _repoCacheOrder.remove(path);
      _repoCacheOrder.add(path);
      return _repoCache[path]!;
    }

    // Evict oldest if cache is full
    while (_repoCache.length >= _maxCacheSize && _repoCacheOrder.isNotEmpty) {
      final oldestPath = _repoCacheOrder.removeAt(0);
      try {
        _repoCache[oldestPath]?.free();
      } catch (_) {}
      _repoCache.remove(oldestPath);
      debugPrint('GitService: Evicted cached repo: $oldestPath');
    }

    final repo = Repository.open(path);
    _repoCache[path] = repo;
    _repoCacheOrder.add(path);
    return repo;
  }

  /// Async variant of [_getRepo] that yields to the event loop before
  /// performing the potentially expensive [Repository.open] FFI call.
  /// This prevents the UI from freezing when a cache miss occurs.
  Future<Repository> _getRepoAsync(String path) async {
    if (_repoCache.containsKey(path)) {
      _repoCacheOrder.remove(path);
      _repoCacheOrder.add(path);
      return _repoCache[path]!;
    }

    // Yield before expensive FFI call so the UI can paint
    await Future<void>.delayed(Duration.zero);

    // Evict oldest if cache is full
    while (_repoCache.length >= _maxCacheSize && _repoCacheOrder.isNotEmpty) {
      final oldestPath = _repoCacheOrder.removeAt(0);
      try {
        _repoCache[oldestPath]?.free();
      } catch (_) {}
      _repoCache.remove(oldestPath);
      debugPrint('GitService: Evicted cached repo: $oldestPath');
    }

    final repo = Repository.open(path);
    _repoCache[path] = repo;
    _repoCacheOrder.add(path);
    return repo;
  }

  /// Close a cached repository (call when project is closed)
  void closeRepo(String path) {
    if (_repoCache.containsKey(path)) {
      _repoCache[path]!.free();
      _repoCache.remove(path);
      _repoCacheOrder.remove(path);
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
    _repoCacheOrder.clear();
    _commitController.close();
  }

  /// Initialize a new git repository
  Future<String> init(String path) async {
    return _lock.protectWrite(() async {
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
    return _lock.protectWrite(() async {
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
          _checkProcessResult(result, path);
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
    return _lock.protectWrite(() async {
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
          _checkProcessResult(result, path);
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
    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final branch = _getCurrentBranchInternal(path);

        // Use -u origin <branch> to set upstream and auto-publish new branches
        final result = await Process.run(
          'git',
          ['push', '-u', 'origin', branch],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          final errorText = result.stderr.toString();
          _checkProcessResult(result, path);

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
      final repo = await _getRepoAsync(path);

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
      final result = await _processSemaphore.run(
        () => Process.run('git', args, workingDirectory: path, runInShell: false),
      );

      if (result.exitCode != 0) {
        _checkProcessResult(result, path);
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
    final rustResult = await _rustGitService.getCurrentBranch(path);
    if (rustResult != null) {
      return rustResult;
    }

    final stopwatch = Stopwatch()..start();
    final result = await _lock.protectRead(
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
      final repo = await _getRepoAsync(path);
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
    final rustResult = await _rustGitService.getRecentCommits(
      path,
      count: count,
    );
    if (rustResult != null) {
      return rustResult;
    }

    return _lock.protectRead(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final repo = await _getRepoAsync(path);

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

  /// Get paginated commit history with optional search
  Future<List<Map<String, String>>> getCommitHistory(
    String path, {
    int limit = 50,
    int skip = 0,
    String? searchQuery,
  }) async {
    return _lock.protectRead(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final repo = await _getRepoAsync(path);

        if (repo.isEmpty) {
          stopwatch.stop();
          debugPrint(
            'GitService: getCommitHistory - 0 commits (${stopwatch.elapsedMilliseconds}ms)',
          );
          return [];
        }

        final allCommits = repo.log(oid: repo.head.target);
        var commits = allCommits.skip(skip).take(limit);

        // If search query is provided, filter commits
        if (searchQuery != null && searchQuery.isNotEmpty) {
          final query = searchQuery.toLowerCase();
          commits = allCommits
              .where((commit) {
                final message = commit.message.toLowerCase();
                final author = commit.author.name.toLowerCase();
                final hash = commit.oid.sha.toLowerCase();
                return message.contains(query) ||
                    author.contains(query) ||
                    hash.startsWith(query);
              })
              .skip(skip)
              .take(limit);
        }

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
            'fullHash': commit.oid.sha,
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
          'GitService: getCommitHistory - ${result.length} commits (${stopwatch.elapsedMilliseconds}ms)',
        );
        return result;
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: getCommitHistory error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        return [];
      }
    });
  }

  /// Get diff for a specific commit
  Future<String> getCommitDiff(String path, String commitHash) async {
    final stopwatch = Stopwatch()..start();
    try {
      final result = await Process.run(
        'git',
        ['show', '--pretty=format:', '--patch', commitHash],
        workingDirectory: path,
        runInShell: false,
      );

      if (result.exitCode != 0) {
        _checkProcessResult(result, path);
        throw Exception(result.stderr.toString());
      }

      stopwatch.stop();
      final output = result.stdout.toString().trim();
      debugPrint(
        'GitService: getCommitDiff - ${output.length} chars (${stopwatch.elapsedMilliseconds}ms)',
      );
      return output;
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: getCommitDiff error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      return '';
    }
  }

  /// Get commit activity (commits per date for the last year)
  Future<Map<String, int>> getCommitActivity(String path) async {
    return _lock.protectRead(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final repo = await _getRepoAsync(path);

        if (repo.isEmpty) {
          stopwatch.stop();
          debugPrint(
            'GitService: getCommitActivity - empty repo (${stopwatch.elapsedMilliseconds}ms)',
          );
          return {};
        }

        final oneYearAgo = DateTime.now().subtract(const Duration(days: 365));
        final Map<String, int> activity = {};

        // Walk the log in a tight FFI loop — yield to the event loop every
        // 100 iterations so a 1k-commit repo doesn't stall the UI long
        // enough for Windows to flag the app "Not Responding".
        var processed = 0;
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

          if (++processed % 100 == 0) {
            await Future<void>.delayed(Duration.zero);
          }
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
    final rustResult = await _rustGitService.getStatus(path);
    if (rustResult != null) {
      return rustResult;
    }

    final stopwatch = Stopwatch()..start();
    try {
      final result = await _processSemaphore.run(
        () => Process.run(
          'git',
          ['status', '--porcelain'],
          workingDirectory: path,
          runInShell: false,
        ),
      );

      if (result.exitCode != 0) {
        _checkProcessResult(result, path);
        stopwatch.stop();
        debugPrint(
          'GitService: getStatus error: ${result.stderr} (${stopwatch.elapsedMilliseconds}ms)',
        );
        return [];
      }

      final output = result.stdout.toString();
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

  /// Get all tracked files in the repository using `git ls-files`.
  Future<List<String>> getTrackedFiles(String path) async {
    try {
      final result = await _processSemaphore.run(
        () => Process.run(
          'git',
          ['ls-files'],
          workingDirectory: path,
          runInShell: false,
        ),
      );

      if (result.exitCode != 0) {
        debugPrint('GitService: getTrackedFiles error: ${result.stderr}');
        return [];
      }

      final output = result.stdout.toString();
      if (output.isEmpty) return [];

      return output
          .split('\n')
          .where((line) => line.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('GitService: getTrackedFiles error: $e');
      return [];
    }
  }

  /// Get contributor stats: commit count per author.
  /// Returns a list of maps with 'name', 'email', 'commits' keys, sorted descending.
  Future<List<Map<String, String>>> getContributorStats(String path) async {
    try {
      final result = await _processSemaphore.run(
        () => Process.run(
          'git',
          ['shortlog', '-sne', 'HEAD'],
          workingDirectory: path,
          runInShell: false,
        ),
      );

      if (result.exitCode != 0) return [];

      final output = result.stdout.toString();
      if (output.isEmpty) return [];

      final contributors = <Map<String, String>>[];
      final regex = RegExp(r'^\s*(\d+)\s+(.+?)\s+<(.+?)>\s*$');

      for (final line in output.split('\n')) {
        final match = regex.firstMatch(line);
        if (match != null) {
          contributors.add({
            'commits': match.group(1)!,
            'name': match.group(2)!,
            'email': match.group(3)!,
          });
        }
      }

      return contributors;
    } catch (e) {
      debugPrint('GitService: getContributorStats error: $e');
      return [];
    }
  }

  /// Get the most frequently changed files.
  /// Uses `git log --name-only` to count how many commits touched each file.
  Future<List<Map<String, String>>> getMostChangedFiles(
    String path, {
    int limit = 15,
  }) async {
    try {
      final result = await _processSemaphore.run(
        () => Process.run(
          'git',
          ['log', '--name-only', '--pretty=format:', '--diff-filter=ACDMR', '-500'],
          workingDirectory: path,
          runInShell: false,
        ),
      );

      if (result.exitCode != 0) return [];

      final output = result.stdout.toString();
      if (output.isEmpty) return [];

      final fileCounts = <String, int>{};
      for (final line in output.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        fileCounts[trimmed] = (fileCounts[trimmed] ?? 0) + 1;
      }

      final sorted = fileCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      return sorted
          .take(limit)
          .map((e) => {'file': e.key, 'changes': e.value.toString()})
          .toList();
    } catch (e) {
      debugPrint('GitService: getMostChangedFiles error: $e');
      return [];
    }
  }

  /// Pull changes from remote
  Future<String> pull(String path) async {
    return _lock.protectWrite(() async {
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
          _checkProcessResult(result, path);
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
      final repo = await _getRepoAsync(path);
      // Yield before heavy FFI diff operation
      await Future<void>.delayed(Duration.zero);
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

  /// Get diff for a specific file (staged or unstaged)
  Future<String> getFileDiff(
    String repoPath,
    String filePath, {
    bool staged = false,
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      final args = staged
          ? ['diff', '--cached', '--', filePath]
          : ['diff', '--', filePath];
      final result = await Process.run(
        'git',
        args,
        workingDirectory: repoPath,
        runInShell: false,
      );
      stopwatch.stop();
      final output = result.stdout.toString().trim();
      debugPrint(
        'GitService: getFileDiff($filePath, staged=$staged) - ${output.length} chars (${stopwatch.elapsedMilliseconds}ms)',
      );
      return output;
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: getFileDiff error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      return '';
    }
  }

  /// Get file content at HEAD (the old version before changes)
  Future<String?> getFileContentAtHead(
    String repoPath,
    String filePath,
  ) async {
    try {
      final result = await Process.run(
        'git',
        ['show', 'HEAD:$filePath'],
        workingDirectory: repoPath,
        runInShell: false,
      );
      if (result.exitCode != 0) return null;
      return result.stdout.toString();
    } catch (e) {
      debugPrint('GitService: getFileContentAtHead error: $e');
      return null;
    }
  }

  /// Get current working tree file content
  Future<String?> getFileContent(
    String repoPath,
    String filePath,
  ) async {
    try {
      final file = File('$repoPath/$filePath');
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (e) {
      debugPrint('GitService: getFileContent error: $e');
      return null;
    }
  }

  /// Get diff statistics
  Future<Map<String, dynamic>> getDiffStats(String path) async {
    final rustResult = await _rustGitService.getDiffStats(path);
    if (rustResult != null) {
      return rustResult;
    }

    return _lock.protectRead(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final repo = await _getRepoAsync(path);

        // Yield before heavy Diff FFI call to keep UI responsive
        await Future<void>.delayed(Duration.zero);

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

        // Yield after heavy diff computation before iterating deltas
        if (diff.length > 20) {
          await Future<void>.delayed(Duration.zero);
        }

        // Get per-file stats
        for (int i = 0; i < diff.length; i++) {
          final delta = diff.deltas.elementAt(i);
          files.add({
            'file': delta.newFile.path,
            'insertions': 0,
            'deletions': 0,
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
    final rustResult = await _rustGitService.isGitRepo(path);
    if (rustResult != null) {
      return rustResult;
    }

    // First do a fast async check for .git directory
    final gitDir = Directory('$path/.git');
    if (!await gitDir.exists()) {
      return false;
    }

    // Then check if git can actually read it (detects dubious ownership early)
    try {
      await getStatus(path);
      return true;
    } on GitDubiousOwnershipException {
      rethrow;
    } catch (_) {
      return true; // If it fails for other reasons, it might still be a repo
    }
  }

  /// Fix "dubious ownership" by adding the path to safe.directory
  Future<void> fixDubiousOwnership(String path) async {
    final stopwatch = Stopwatch()..start();
    try {
      debugPrint('GitService: Fixing dubious ownership for $path');

      // Use --global --add safe.directory
      final result = await Process.run(
        'git',
        ['config', '--global', '--add', 'safe.directory', path.replaceAll('\\', '/')],
        runInShell: false,
      );

      if (result.exitCode != 0) {
        throw Exception('Failed to fix ownership: ${result.stderr}');
      }

      stopwatch.stop();
      debugPrint(
        'GitService: Fixed ownership in ${stopwatch.elapsedMilliseconds}ms',
      );
    } catch (e) {
      stopwatch.stop();
      debugPrint('GitService: fixDubiousOwnership error: $e');
      rethrow;
    }
  }

  /// Helper to check for specific git errors
  void _checkProcessResult(ProcessResult result, String path) {
    final stderr = result.stderr.toString();
    if (stderr.contains('detected dubious ownership')) {
      throw GitDubiousOwnershipException(path, stderr);
    }
  }

  /// Get total number of commits
  Future<int> getTotalCommitCount(String path) async {
    final stopwatch = Stopwatch()..start();
    try {
      final repo = await _getRepoAsync(path);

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
        // Yield every 500 commits to keep the UI responsive on large repos
        if (count % 500 == 0) {
          await Future<void>.delayed(Duration.zero);
        }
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
      final repo = await _getRepoAsync(path);

      if (repo.isEmpty) {
        stopwatch.stop();
        debugPrint(
          'GitService: getRepoCreationDate - null (empty repo) (${stopwatch.elapsedMilliseconds}ms)',
        );
        return null;
      }

      DateTime? oldestDate;
      int count = 0;

      // Walk through all commits to find the oldest
      for (final commit in repo.log(oid: repo.head.target)) {
        final commitDate = DateTime.fromMillisecondsSinceEpoch(
          commit.time * 1000,
        );
        if (oldestDate == null || commitDate.isBefore(oldestDate)) {
          oldestDate = commitDate;
        }
        count++;
        // Yield every 500 commits to keep the UI responsive on large repos
        if (count % 500 == 0) {
          await Future<void>.delayed(Duration.zero);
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

  // ============================================================
  // NEW FEATURES: File-level operations, Stash, Branch Switching
  // ============================================================

  /// Stage a single file
  Future<void> stageFile(String repoPath, String filePath) async {
    if (await _rustGitService.stageFile(repoPath, filePath)) {
      return;
    }

    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['add', '--', filePath],
          workingDirectory: repoPath,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          _checkProcessResult(result, repoPath);
          throw Exception(result.stderr.toString());
        }

        stopwatch.stop();
        debugPrint(
          'GitService: Staged file $filePath (${stopwatch.elapsedMilliseconds}ms)',
        );
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: stageFile error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        rethrow;
      }
    });
  }

  /// Unstage a single file (remove from index, keep changes in working dir)
  Future<void> unstageFile(String repoPath, String filePath) async {
    if (await _rustGitService.unstageFile(repoPath, filePath)) {
      return;
    }

    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['restore', '--staged', '--', filePath],
          workingDirectory: repoPath,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          _checkProcessResult(result, repoPath);
          throw Exception(result.stderr.toString());
        }

        stopwatch.stop();
        debugPrint(
          'GitService: Unstaged file $filePath (${stopwatch.elapsedMilliseconds}ms)',
        );
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: unstageFile error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        rethrow;
      }
    });
  }

  /// Discard changes to a tracked file (restore to last committed state)
  Future<void> discardFile(String repoPath, String filePath) async {
    if (await _rustGitService.discardFile(repoPath, filePath)) {
      return;
    }

    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['restore', '--', filePath],
          workingDirectory: repoPath,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          _checkProcessResult(result, repoPath);
          throw Exception(result.stderr.toString());
        }

        stopwatch.stop();
        debugPrint(
          'GitService: Discarded changes for $filePath (${stopwatch.elapsedMilliseconds}ms)',
        );
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: discardFile error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        rethrow;
      }
    });
  }

  /// Delete an untracked file
  Future<void> deleteUntrackedFile(String repoPath, String filePath) async {
    final stopwatch = Stopwatch()..start();
    try {
      final file = File('$repoPath/$filePath');
      if (await file.exists()) {
        await file.delete();
      }
      stopwatch.stop();
      debugPrint(
        'GitService: Deleted untracked file $filePath (${stopwatch.elapsedMilliseconds}ms)',
      );
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: deleteUntrackedFile error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      rethrow;
    }
  }

  /// Undo last commit (soft reset - keeps changes staged)
  Future<String> undoLastCommit(String repoPath) async {
    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['reset', '--soft', 'HEAD~1'],
          workingDirectory: repoPath,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          _checkProcessResult(result, repoPath);
          throw Exception(result.stderr.toString());
        }

        stopwatch.stop();
        debugPrint(
          'GitService: Undid last commit (${stopwatch.elapsedMilliseconds}ms)',
        );
        return 'Successfully undid last commit';
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: undoLastCommit error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Failed to undo last commit: $e');
      }
    });
  }

  // ============================================================
  // STASH OPERATIONS
  // ============================================================

  /// Stash current changes
  Future<String> stash(String path, {String? message}) async {
    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final args = ['stash', 'push', '-u']; // -u includes untracked files
        if (message != null && message.isNotEmpty) {
          args.addAll(['-m', message]);
        }

        final result = await Process.run(
          'git',
          args,
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          _checkProcessResult(result, path);
          throw Exception(result.stderr.toString());
        }

        stopwatch.stop();
        debugPrint(
          'GitService: Stashed changes (${stopwatch.elapsedMilliseconds}ms)',
        );
        return result.stdout.toString().trim();
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: stash error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Failed to stash changes: $e');
      }
    });
  }

  /// List all stashes
  Future<List<Map<String, String>>> stashList(String path) async {
    final stopwatch = Stopwatch()..start();
    try {
      final result = await _processSemaphore.run(
        () => Process.run(
          'git',
          ['stash', 'list', '--format=%gd|%s|%cr'],
          workingDirectory: path,
          runInShell: false,
        ),
      );

      if (result.exitCode != 0) {
        _checkProcessResult(result, path);
        throw Exception(result.stderr.toString());
      }

      final output = result.stdout.toString().trim();
      if (output.isEmpty) {
        stopwatch.stop();
        debugPrint(
          'GitService: stashList - 0 stashes (${stopwatch.elapsedMilliseconds}ms)',
        );
        return [];
      }

      final stashes = output.split('\n').map((line) {
        final parts = line.split('|');
        return {
          'index': parts.isNotEmpty ? parts[0] : '',
          'message': parts.length > 1 ? parts[1] : '',
          'timeAgo': parts.length > 2 ? parts[2] : '',
        };
      }).toList();

      stopwatch.stop();
      debugPrint(
        'GitService: stashList - ${stashes.length} stashes (${stopwatch.elapsedMilliseconds}ms)',
      );
      return stashes;
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: stashList error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      return [];
    }
  }

  /// Pop stash (apply and remove)
  Future<String> stashPop(String path, {int index = 0}) async {
    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['stash', 'pop', 'stash@{$index}'],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          throw Exception(result.stderr.toString());
        }

        stopwatch.stop();
        debugPrint(
          'GitService: Popped stash@{$index} (${stopwatch.elapsedMilliseconds}ms)',
        );
        return result.stdout.toString().trim();
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: stashPop error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Failed to pop stash: $e');
      }
    });
  }

  /// Apply stash (without removing)
  Future<String> stashApply(String path, {int index = 0}) async {
    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['stash', 'apply', 'stash@{$index}'],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          _checkProcessResult(result, path);
          throw Exception(result.stderr.toString());
        }

        stopwatch.stop();
        debugPrint(
          'GitService: Applied stash@{$index} (${stopwatch.elapsedMilliseconds}ms)',
        );
        return result.stdout.toString().trim();
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: stashApply error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Failed to apply stash: $e');
      }
    });
  }

  /// Drop a stash
  Future<void> stashDrop(String path, {int index = 0}) async {
    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['stash', 'drop', 'stash@{$index}'],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          _checkProcessResult(result, path);
          throw Exception(result.stderr.toString());
        }

        stopwatch.stop();
        debugPrint(
          'GitService: Dropped stash@{$index} (${stopwatch.elapsedMilliseconds}ms)',
        );
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: stashDrop error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Failed to drop stash: $e');
      }
    });
  }

  // ============================================================
  // BLAME
  // ============================================================

  /// Run `git blame --porcelain` on [filePath] (relative to [repoPath]) and
  /// return the raw stdout. Caller parses it with `parseBlamePorcelain`.
  ///
  /// [ref] optionally pins the blame to a specific commit (default = HEAD).
  Future<String> blame(
    String repoPath,
    String filePath, {
    String? ref,
  }) async {
    final stopwatch = Stopwatch()..start();
    try {
      final args = <String>[
        'blame',
        '--porcelain',
        ?ref,
        '--',
        filePath,
      ];
      final result = await _processSemaphore.run(
        () => Process.run(
          'git',
          args,
          workingDirectory: repoPath,
          runInShell: false,
        ),
      );

      if (result.exitCode != 0) {
        _checkProcessResult(result, repoPath);
        throw Exception(result.stderr.toString().trim());
      }

      stopwatch.stop();
      debugPrint(
        'GitService: blame $filePath - '
        '${result.stdout.toString().length} chars '
        '(${stopwatch.elapsedMilliseconds}ms)',
      );
      return result.stdout.toString();
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: blame error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      rethrow;
    }
  }

  // ============================================================
  // BRANCH OPERATIONS
  // ============================================================

  /// List all branches (local and remote)
  Future<Map<String, List<String>>> listBranches(String path) async {
    final stopwatch = Stopwatch()..start();
    try {
      final result = await _processSemaphore.run(
        () => Process.run(
          'git',
          ['branch', '-a'],
          workingDirectory: path,
          runInShell: false,
        ),
      );

      if (result.exitCode != 0) {
        _checkProcessResult(result, path);
        throw Exception(result.stderr.toString());
      }

      final output = result.stdout.toString().trim();
      final localBranches = <String>[];
      final remoteBranches = <String>[];

      for (final line in output.split('\n')) {
        if (line.isEmpty) continue;

        // Remove leading whitespace and asterisk for current branch
        var branch = line.trim();
        if (branch.startsWith('* ')) {
          branch = branch.substring(2);
        }

        if (branch.startsWith('remotes/')) {
          // Skip HEAD pointer references
          if (!branch.contains('HEAD')) {
            remoteBranches.add(branch.replaceFirst('remotes/', ''));
          }
        } else {
          localBranches.add(branch);
        }
      }

      stopwatch.stop();
      debugPrint(
        'GitService: listBranches - ${localBranches.length} local, ${remoteBranches.length} remote (${stopwatch.elapsedMilliseconds}ms)',
      );

      return {'local': localBranches, 'remote': remoteBranches};
    } catch (e) {
      stopwatch.stop();
      debugPrint(
        'GitService: listBranches error: $e (${stopwatch.elapsedMilliseconds}ms)',
      );
      return {'local': [], 'remote': []};
    }
  }

  /// Switch to an existing branch
  Future<String> switchBranch(String path, String branchName) async {
    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['checkout', branchName],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          _checkProcessResult(result, path);
          throw Exception(result.stderr.toString());
        }

        // Close cached repo to pick up new branch state
        closeRepo(path);

        stopwatch.stop();
        debugPrint(
          'GitService: Switched to $branchName (${stopwatch.elapsedMilliseconds}ms)',
        );
        return 'Switched to branch $branchName';
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: switchBranch error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Failed to switch branch: $e');
      }
    });
  }

  /// Create and switch to a new branch
  Future<String> createBranch(String path, String branchName) async {
    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['checkout', '-b', branchName],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          _checkProcessResult(result, path);
          throw Exception(result.stderr.toString());
        }

        // Close cached repo to pick up new branch state
        closeRepo(path);

        stopwatch.stop();
        debugPrint(
          'GitService: Created and switched to $branchName (${stopwatch.elapsedMilliseconds}ms)',
        );
        return 'Created and switched to branch $branchName';
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: createBranch error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Failed to create branch: $e');
      }
    });
  }

  /// Merge a branch into the current branch
  Future<String> merge(String path, String branchName) async {
    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['merge', branchName],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          final stderr = result.stderr.toString();
          // Check for merge conflicts
          if (stderr.contains('CONFLICT') ||
              result.stdout.toString().contains('CONFLICT')) {
            throw Exception(
              'Merge conflict detected. Please resolve conflicts manually.',
            );
          }
          _checkProcessResult(result, path);
          throw Exception(stderr);
        }

        // Close cached repo to pick up new state
        closeRepo(path);

        stopwatch.stop();
        debugPrint(
          'GitService: Merged $branchName into current branch (${stopwatch.elapsedMilliseconds}ms)',
        );

        final output = result.stdout.toString().trim();
        if (output.contains('Already up to date')) {
          return 'Already up to date';
        }
        return 'Successfully merged $branchName';
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: merge error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Failed to merge branch: $e');
      }
    });
  }

  /// Delete a local branch
  Future<void> deleteBranch(
    String path,
    String branchName, {
    bool force = false,
  }) async {
    return _lock.protectWrite(() async {
      final stopwatch = Stopwatch()..start();
      try {
        final result = await Process.run(
          'git',
          ['branch', force ? '-D' : '-d', branchName],
          workingDirectory: path,
          runInShell: false,
        );

        if (result.exitCode != 0) {
          _checkProcessResult(result, path);
          throw Exception(result.stderr.toString());
        }

        stopwatch.stop();
        debugPrint(
          'GitService: Deleted branch $branchName (${stopwatch.elapsedMilliseconds}ms)',
        );
      } catch (e) {
        stopwatch.stop();
        debugPrint(
          'GitService: deleteBranch error: $e (${stopwatch.elapsedMilliseconds}ms)',
        );
        throw Exception('Failed to delete branch: $e');
      }
    });
  }

  // -------------------------------------------------------------------------
  // Conflict resolution helpers
  // -------------------------------------------------------------------------

  /// Returns the list of files currently in a merge conflict state.
  ///
  /// Uses `git diff --name-only --diff-filter=U` which lists unmerged paths.
  Future<List<String>> getConflictedFiles(String path) async {
    try {
      final result = await Process.run(
        'git',
        ['diff', '--name-only', '--diff-filter=U'],
        workingDirectory: path,
        runInShell: false,
      );
      if (result.exitCode != 0) return [];
      final output = result.stdout.toString().trim();
      if (output.isEmpty) return [];
      return output.split('\n').where((f) => f.trim().isNotEmpty).toList();
    } catch (_) {
      return [];
    }
  }

  /// Reads the raw content of a conflicted file (with conflict markers).
  Future<String> readConflictedFile(String repoPath, String filePath) async {
    final file = File('$repoPath/$filePath');
    if (await file.exists()) {
      return file.readAsString();
    }
    return '';
  }

  /// Accept "ours" version for a specific file.
  Future<void> acceptOurs(String repoPath, String filePath) async {
    return _lock.protectWrite(() async {
      final result = await Process.run(
        'git',
        ['checkout', '--ours', filePath],
        workingDirectory: repoPath,
        runInShell: false,
      );
      if (result.exitCode != 0) {
        throw Exception(result.stderr.toString());
      }
      // Stage the resolved file
      await Process.run(
        'git',
        ['add', filePath],
        workingDirectory: repoPath,
        runInShell: false,
      );
    });
  }

  /// Accept "theirs" version for a specific file.
  Future<void> acceptTheirs(String repoPath, String filePath) async {
    return _lock.protectWrite(() async {
      final result = await Process.run(
        'git',
        ['checkout', '--theirs', filePath],
        workingDirectory: repoPath,
        runInShell: false,
      );
      if (result.exitCode != 0) {
        throw Exception(result.stderr.toString());
      }
      // Stage the resolved file
      await Process.run(
        'git',
        ['add', filePath],
        workingDirectory: repoPath,
        runInShell: false,
      );
    });
  }

  /// Write manually resolved content to a file and stage it.
  Future<void> saveResolvedFile(
    String repoPath,
    String filePath,
    String content,
  ) async {
    return _lock.protectWrite(() async {
      final file = File('$repoPath/$filePath');
      await file.writeAsString(content);
      await Process.run(
        'git',
        ['add', filePath],
        workingDirectory: repoPath,
        runInShell: false,
      );
    });
  }

  /// Abort an in-progress merge.
  Future<void> abortMerge(String path) async {
    return _lock.protectWrite(() async {
      final result = await Process.run(
        'git',
        ['merge', '--abort'],
        workingDirectory: path,
        runInShell: false,
      );
      if (result.exitCode != 0) {
        throw Exception(result.stderr.toString());
      }
      closeRepo(path);
    });
  }
}
