import 'dart:async';
import 'dart:io';

import 'package:gitpilot/core/utils/mutex.dart';
import 'package:process_run/shell.dart';

class GitService {
  final Shell _shell = Shell();
  final _commitController = StreamController<String>.broadcast();
  final _lock = Mutex();

  Stream<String> get onCommit => _commitController.stream;

  GitService();

  Future<String> init(String path) async {
    return _lock.protect(() async {
      try {
        var result = await _shell.cd(path).run('git init');
        return result.outText;
      } catch (e) {
        return 'Error: $e';
      }
    });
  }

  Future<String> add(String path) async {
    return _lock.protect(() async {
      try {
        // ignore: avoid_print
        print('GitService: Running git add . in $path');
        var result = await _shell.cd(path).run('git add .');
        // ignore: avoid_print
        print('GitService: git add output: ${result.outText}');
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
            // Get current branch
            // Note: getCurrentBranch is also protected, but Mutex allows re-entry?
            // No, simple Mutex deadlocks on re-entry. We must NOT call protected methods from within protected methods.
            // We need to extract the logic or use a reentrant lock.
            // For now, let's duplicate the logic or use a private method.

            // Re-implement getCurrentBranch logic here to avoid deadlock
            String branch = 'master';
            try {
              var res = await _shell.cd(path).run('git branch --show-current');
              if (res.outText.trim().isNotEmpty) {
                branch = res.outText.trim();
              } else {
                res = await _shell
                    .cd(path)
                    .run('git rev-parse --abbrev-ref HEAD');
                branch = res.outText.trim();
              }
            } catch (_) {}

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
    try {
      // Try getting the current branch name directly (works for unborn branches too)
      var result = await _shell.cd(path).run('git branch --show-current');
      final branch = result.outText.trim();
      if (branch.isNotEmpty) return branch;

      // Fallback to rev-parse
      result = await _shell.cd(path).run('git rev-parse --abbrev-ref HEAD');
      return result.outText.trim();
    } catch (e) {
      // Default to master for new/empty repos if detection fails
      return 'master';
    }
  }

  Future<List<Map<String, String>>> getRecentCommits(
    String path, {
    int count = 5,
  }) async {
    try {
      // Format: hash|author|date|message
      // Using ISO 8601 date format (%aI) for easier parsing
      var result = await _shell
          .cd(path)
          .run('git log -n $count --pretty=format:"%h|%an|%aI|%s"');
      final lines = result.outText.split('\n');
      return lines
          .where((line) => line.isNotEmpty)
          .map((line) {
            final parts = line.split('|');
            if (parts.length >= 4) {
              return {
                'hash': parts[0],
                'author': parts[1],
                'date': parts[2],
                'message': parts.sublist(3).join('|'),
              };
            }
            return <String, String>{};
          })
          .where((map) => map.isNotEmpty)
          .toList();
    } catch (e) {
      // ignore: avoid_print
      print('GitService: Error getting recent commits: $e');
      return [];
    }
  }

  Future<Map<DateTime, int>> getCommitActivity(String path) async {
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
          final date = DateTime.parse(line);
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
      // ignore: avoid_print
      print('GitService: Error getting commit activity: $e');
      return {};
    }
  }

  Future<List<String>> getStatus(String path) async {
    return _lock.protect(() async {
      try {
        var result = await _shell.cd(path).run('git status --porcelain');
        final status = result.outText
            .split('\n')
            .where((line) => line.isNotEmpty)
            .toList();
        // ignore: avoid_print
        print('Git Status for $path: $status');
        return status;
      } catch (e) {
        // ignore: avoid_print
        print('Git Status Error: $e');
        return [];
      }
    });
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
      // ignore: avoid_print
      print('GitService: Error getting diff: $e');
      return 'Error: $e';
    }
  }

  Future<String> getStagedDiff(String path) async {
    try {
      // ignore: avoid_print
      print('GitService: Running git diff --cached in $path');
      var result = await _shell.cd(path).run('git diff --cached');
      // ignore: avoid_print
      print(
        'GitService: git diff --cached output length: ${result.outText.length}',
      );
      return result.outText;
    } catch (e) {
      // ignore: avoid_print
      print('GitService: git diff --cached failed: $e');
      throw Exception('Failed to get staged diff: $e');
    }
  }

  Future<String> diffStat(String path) async {
    try {
      var result = await _shell.cd(path).run('git diff --stat');
      return result.outText;
    } catch (e) {
      // ignore: avoid_print
      print('GitService: Error getting diff stat: $e');
      return 'Error: $e';
    }
  }

  Future<String> runGitCommand(List<String> args, String path) async {
    // Generic command, let's keep it safe for now or assume caller handles it?
    // If we use it for diff, we want it unlocked.
    // If we use it for write, we want it locked.
    // For now, let's unlock it and rely on specific methods for critical sections.
    // Or better, let's keep it locked for safety if it's used for arbitrary commands.
    // But ProjectScreen uses it for 'diff --cached'.
    // Let's unlock it.
    try {
      var result = await _shell.cd(path).run('git ${args.join(' ')}');
      return result.outText;
    } catch (e) {
      rethrow;
    }
  }

  Future<DateTime?> getRepoCreationDate(String path) async {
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
      // ignore: avoid_print
      print('GitService: Error getting repo creation date: $e');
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
      // ignore: avoid_print
      print('GitService: Error getting last fetch date: $e');
      return null;
    }
  }

  Future<Map<String, int>> getSyncStatus(String path) async {
    // This involves fetch, which is a network/write op (updates FETCH_HEAD).
    // So we should keep it locked.
    return _lock.protect(() async {
      try {
        // Check if there are any commits first
        try {
          await _shell.cd(path).run('git rev-parse HEAD');
        } catch (_) {
          return {'ahead': 0, 'behind': 0};
        }

        // Check if remote exists
        String? remote;
        try {
          var res = await _shell.cd(path).run('git remote get-url origin');
          remote = res.outText.trim();
        } catch (_) {}

        if (remote == null) return {'ahead': 0, 'behind': 0};

        // Fetch first to get latest status
        await _shell.cd(path).run('git fetch');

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
        return {'ahead': 0, 'behind': 0};
      }
    });
  }

  Future<bool> isGitRepo(String path) async {
    // Directory check is safe without lock
    return await Directory('$path/.git').exists();
  }
}
