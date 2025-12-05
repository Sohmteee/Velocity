import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:process_run/shell.dart';
import 'package:velocity/core/utils/mutex.dart';

class GitService {
  final Shell _shell = Shell(stdoutEncoding: utf8);
  final _commitController = StreamController<String>.broadcast();
  final _lock = Mutex();

  Stream<String> get onCommit => _commitController.stream;

  GitService();

  /// Dispose resources. Call this on app shutdown.
  void dispose() {
    _commitController.close();
  }

  Future<String> init(String path) async {
    return _lock.protect(() async {
      try {
<<<<<<< HEAD
        // Use -b main to set default branch to 'main' (modern standard)
        var result = await _shell.cd(path).run('git init -b main');
        return result.outText;
      } catch (e) {
        // Fallback for older Git versions that don't support -b flag
        try {
          var result = await _shell.cd(path).run('git init');
          // Try to rename master to main if it was created
          try {
            await _shell.cd(path).run('git branch -M main');
          } catch (_) {}
          return result.outText;
        } catch (e2) {
          return 'Error: $e2';
        }
=======
        var result = await _shell.cd(path).run('git init');
        return result.outText;
      } catch (e) {
        return 'Error: $e';
>>>>>>> 601725719ba106d23e78113128766057bc0623cc
      }
    });
  }

  Future<String> add(String path) async {
    return _lock.protect(() async {
      try {
        debugPrint('GitService: Running git add . in $path');
        var result = await _shell.cd(path).run('git add .');
        debugPrint('GitService: git add output: ${result.outText}');
        return result.outText;
      } on ShellException catch (e) {
        throw Exception(
          'Failed to add files: ${e.result?.errText ?? e.message}',
        );
      } catch (e) {
        throw Exception('Failed to add files: $e');
      }
    });
  }

  Future<String> commit(String path, String message) async {
    return _lock.protect(() async {
      File? messageFile;
      try {
        // Create temp file for commit message to handle special chars and newlines safely
        final tempDir = Directory.systemTemp;
        messageFile = await File(
          '${tempDir.path}/commit_msg_${DateTime.now().millisecondsSinceEpoch}.txt',
        ).create();
        await messageFile.writeAsString(message);

        var result = await _shell
            .cd(path)
            .run('git commit -F "${messageFile.path}"');

        _commitController.add(path);

        return result.outText;
      } catch (e) {
        throw Exception('Commit failed: $e');
      } finally {
        if (messageFile != null && await messageFile.exists()) {
          await messageFile.delete();
        }
      }
    });
  }

  Future<String> push(String path) async {
    return _lock.protect(() async {
      try {
        var result = await _shell.cd(path).run('git push');
        return result.outText;
      } on ShellException catch (e) {
        final error = e.result?.errText ?? e.message;
        if (error.contains('no upstream branch') ||
            error.contains('set-upstream')) {
          try {
            // Get current branch safely without re-entering mutex
            // We can call _getCurrentBranchInternal directly as it doesn't use the lock
            final branch = await _getCurrentBranchInternal(path);

            // Push with set-upstream
            var result = await _shell
                .cd(path)
                .run('git push --set-upstream origin $branch');
            return result.outText;
          } catch (innerError) {
            if (innerError is ShellException) {
              throw Exception(innerError.result?.errText ?? innerError.message);
            }
            throw Exception('Failed to set upstream and push: $innerError');
          }
        }
        throw Exception(error);
      } catch (e) {
        throw Exception(e.toString());
      }
    });
  }

  Future<String> pushToRemote(String path, String remote, String branch) async {
    return _lock.protect(() async {
      try {
        var result = await _shell.cd(path).run('git push -u $remote $branch');
        return result.outText;
      } catch (e) {
        return 'Error: $e';
      }
    });
  }

  Future<String?> getRemote(String path) async {
    try {
      var result = await _shell.cd(path).run('git remote get-url origin');
      return result.outText.trim();
    } catch (e) {
      return null;
    }
  }

  Future<String> addRemote(String path, String url) async {
    return _lock.protect(() async {
      try {
        var result = await _shell.cd(path).run('git remote add origin $url');
        return result.outText;
      } catch (e) {
        return 'Error: $e';
      }
    });
  }

  Future<String> getCurrentBranch(String path) async {
    return _getCurrentBranchInternal(path);
  }

  Future<String> _getCurrentBranchInternal(String path) async {
    try {
      // Try getting the current branch name directly
      var result = await _shell.cd(path).run('git branch --show-current');
      final branch = result.outText.trim();
      if (branch.isNotEmpty) return branch;

      // Fallback to rev-parse
      result = await _shell.cd(path).run('git rev-parse --abbrev-ref HEAD');
      return result.outText.trim();
    } catch (e) {
      // Try to detect default branch from remote if possible
      try {
        var result = await _shell
            .cd(path)
            .run('git symbolic-ref refs/remotes/origin/HEAD');
        final remoteRef = result.outText.trim();
        if (remoteRef.isNotEmpty) {
          return remoteRef.split('/').last;
        }
      } catch (_) {}

      // Try 'main' first, then 'master'
      try {
        await _shell.cd(path).run('git rev-parse --verify main');
        return 'main';
      } catch (_) {
        try {
          await _shell.cd(path).run('git rev-parse --verify master');
          return 'master';
        } catch (_) {
          // Default to main if all else fails
          return 'main';
        }
      }
    }
  }

  Future<List<Map<String, String>>> getRecentCommits(
    String path, {
    int count = 5,
  }) async {
<<<<<<< HEAD
    // Check if the repository has any commits first to avoid noisy errors
    if (!await hasCommits(path)) {
      return [];
    }
=======
>>>>>>> 601725719ba106d23e78113128766057bc0623cc
    try {
      const delimiter = '|||COMMIT|||';
      // Format:
      // Hash
      // Author Name
      // Author Email
      // Date
      // Body (Full Message)
      // Delimiter
      var result = await _shell
          .cd(path)
          .run(
            'git log -n $count --pretty=format:"%h%n%an%n%ae%n%aI%n%B%n$delimiter"',
          );

      final output = result.outText;
      if (output.isEmpty) return [];

      return output
          .split(delimiter)
          .where((block) => block.trim().isNotEmpty)
          .map((block) {
            final lines = block.trim().split('\n');
            if (lines.length < 4) return <String, String>{};

            final hash = lines[0].trim();
            final author = lines[1].trim();
            final email = lines[2].trim();
            final date = lines[3].trim();
            // Message is the rest, joined back together
            final message = lines.sublist(4).join('\n').trim();

            // Extract GitHub username from email
            // Handles formats like:
            // - username@users.noreply.github.com
            // - 12345678+username@users.noreply.github.com
            // - username@gmail.com (or other providers)
            String? username;
            if (email.contains('@users.noreply.github.com')) {
              final localPart = email.split('@').first;
              if (localPart.contains('+')) {
                username = localPart.split('+').last;
              } else {
                username = localPart;
              }
            } else if (email.contains('@')) {
              // For regular emails, try using the local part as username
              // This works when the email prefix matches the GitHub username
              username = email.split('@').first;
            }

            return {
              'hash': hash,
              'author': author,
              'email': email,
              'username': username ?? author, // Fallback to author name
              'date': date,
              'message': message,
            };
          })
          .toList();
    } catch (e) {
      debugPrint('GitService: Error getting recent commits: $e');
      return [];
    }
  }

  Future<Map<DateTime, int>> getCommitActivity(String path) async {
<<<<<<< HEAD
    // Check if the repository has any commits first
    if (!await hasCommits(path)) {
      // Return empty activity map with last 7 days at 0
      final now = DateTime.now();
      final Map<DateTime, int> activity = {};
      for (int i = 0; i < 7; i++) {
        final date = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(Duration(days: i));
        activity[date] = 0;
      }
      return activity;
    }
=======
>>>>>>> 601725719ba106d23e78113128766057bc0623cc
    try {
      // Get commits for the last 7 days
      var result = await _shell
          .cd(path)
          .run('git log --since="7 days ago" --format="%aI"');

      final lines = result.outText.split('\n').where((l) => l.isNotEmpty);
      final Map<DateTime, int> activity = {};

      // Initialize last 7 days with 0
      final now = DateTime.now();
      for (int i = 0; i < 7; i++) {
        final date = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(Duration(days: i));
        activity[date] = 0;
      }

      for (final line in lines) {
        try {
          final date = DateTime.parse(line).toLocal();
          // Normalize to start of day
          final day = DateTime(date.year, date.month, date.day);
          if (activity.containsKey(day)) {
            activity[day] = (activity[day] ?? 0) + 1;
          }
        } catch (e) {
          // Ignore parsing errors
        }
      }

      return activity;
    } catch (e) {
      debugPrint('GitService: Error getting commit activity: $e');
      return {};
    }
  }

  Future<List<String>> getStatus(String path) async {
    try {
      var result = await _shell.cd(path).run('git status --porcelain');
      final status = result.outText
          .split('\n')
          .where((line) => line.isNotEmpty)
          .toList();
      // debugPrint('Git Status for $path: $status');
      return status;
    } catch (e) {
      debugPrint('Git Status Error: $e');
      return [];
    }
  }

  Future<String> pull(String path) async {
    return _lock.protect(() async {
      try {
        var result = await _shell.cd(path).run('git pull');
        return result.outText;
      } catch (e) {
        return 'Error: $e';
      }
    });
  }

  Future<String> diff(String path) async {
    try {
      var result = await _shell.cd(path).run('git diff');
      return result.outText;
    } catch (e) {
      debugPrint('GitService: Error getting diff: $e');
      return 'Error: $e';
    }
  }

  Future<String> getStagedDiff(String path) async {
    try {
      debugPrint('GitService: Running git diff --cached in $path');
      var result = await _shell.cd(path).run('git diff --cached');
      debugPrint(
        'GitService: git diff --cached output length: ${result.outText.length}',
      );
      return result.outText;
    } catch (e) {
      debugPrint('GitService: git diff --cached failed: $e');
      throw Exception('Failed to get staged diff: $e');
    }
  }

  Future<String> diffStat(String path) async {
    try {
      var result = await _shell.cd(path).run('git diff --stat');
      return result.outText;
    } catch (e) {
      debugPrint('GitService: Error getting diff stat: $e');
      return 'Error: $e';
    }
  }

  Future<String> runGitCommand(List<String> args, String path) async {
    try {
      var result = await _shell.cd(path).run('git ${args.join(' ')}');
      return result.outText;
    } catch (e) {
      rethrow;
    }
  }

  Future<DateTime?> getRepoCreationDate(String path) async {
<<<<<<< HEAD
    // Check if the repository has any commits first
    if (!await hasCommits(path)) {
      return null;
    }
=======
>>>>>>> 601725719ba106d23e78113128766057bc0623cc
    try {
      // Get the date of the root commit (first commit)
      // --max-parents=0 finds commits with no parents (roots)
      var result = await _shell
          .cd(path)
          .run('git rev-list --max-parents=0 HEAD');

      final rootCommit = result.outText.trim().split('\n').first;
      if (rootCommit.isNotEmpty) {
        final dateResult = await _shell
            .cd(path)
            .run('git show -s --format="%ci" $rootCommit');
        final dateStr = dateResult.outText.trim();
        if (dateStr.isNotEmpty) {
          return DateTime.parse(dateStr);
        }
      }
      return null;
    } catch (e) {
      debugPrint('GitService: Error getting repo creation date: $e');
      return null;
    }
  }

  Future<DateTime?> getLastFetchDate(String path) async {
    try {
      final fetchHead = File('$path/.git/FETCH_HEAD');
      if (await fetchHead.exists()) {
        return await fetchHead.lastModified();
      }
      return null;
    } catch (e) {
      debugPrint('GitService: Error getting last fetch date: $e');
      return null;
    }
  }

  Future<Map<String, int>?> getSyncStatus(String path) async {
    // We rely on local remote-tracking branches (e.g. origin/main) which are updated by
    // git push and git fetch. We do NOT fetch here to avoid race conditions or
    // network delays causing stale reads immediately after a push.
    // Periodic fetching should be handled separately.
    try {
      // Check if there are any commits first
      try {
        await _shell.cd(path).run('git rev-parse HEAD');
      } catch (_) {
        // No commits yet
        return {'ahead': 0, 'behind': 0};
      }

      // Check if remote exists
      String? remote;
      try {
        var res = await _shell.cd(path).run('git remote get-url origin');
        remote = res.outText.trim();
      } catch (_) {}

      if (remote == null) {
        // No remote configured
        return null;
      }

      // Calculate ahead/behind based on current local refs
      final aheadResult = await _shell
          .cd(path)
          .run('git rev-list --count @{u}..HEAD');
      final behindResult = await _shell
          .cd(path)
          .run('git rev-list --count HEAD..@{u}');

      return {
        'ahead': int.tryParse(aheadResult.outText.trim()) ?? 0,
        'behind': int.tryParse(behindResult.outText.trim()) ?? 0,
      };
    } catch (e) {
      // Error getting sync status (e.g. no upstream branch set)
      return null;
    }
  }

  Future<Map<String, String>> getDiffStats(String path) async {
    try {
      final stats = <String, String>{};

      // Helper to parse numstat output
      void parseOutput(String output) {
        final lines = output.split('\n').where((l) => l.isNotEmpty);
        for (final line in lines) {
          final parts = line.split('\t');
          if (parts.length < 3) continue;
          final added = parts[0];
          final deleted = parts[1];
          final file = parts[2];

          // Handle binary files or other special cases where numbers might be '-'
          if (added == '-' || deleted == '-') continue;

          stats[file] = '+$added -$deleted';
        }
      }

      // 1. Unstaged changes
      try {
        var result = await _shell.cd(path).run('git diff --numstat');
        parseOutput(result.outText);
      } catch (_) {}

      // 2. Staged changes
      try {
        var result = await _shell.cd(path).run('git diff --cached --numstat');
        parseOutput(result.outText);
      } catch (_) {}

      return stats;
    } catch (e) {
      debugPrint('GitService: Error getting diff stats: $e');
      return {};
    }
  }

  Future<bool> isGitRepo(String path) async {
    // Directory check is safe without lock
    return await Directory('$path/.git').exists();
  }

<<<<<<< HEAD
  /// Check if the repository has at least one commit.
  /// Returns false for empty (freshly initialized) repositories.
  Future<bool> hasCommits(String path) async {
    try {
      await _shell.cd(path).run('git rev-parse HEAD');
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<int> getTotalCommitCount(String path) async {
    // Check if the repository has any commits first
    if (!await hasCommits(path)) {
      return 0;
    }
=======
  Future<int> getTotalCommitCount(String path) async {
>>>>>>> 601725719ba106d23e78113128766057bc0623cc
    try {
      var result = await _shell.cd(path).run('git rev-list --count HEAD');
      return int.tryParse(result.outText.trim()) ?? 0;
    } catch (e) {
      debugPrint('GitService: Error getting total commit count: $e');
      return 0;
    }
  }
}
