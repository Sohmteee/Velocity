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

  /// Push changes to remote repository.
  /// If push is rejected due to non-fast-forward (remote has new commits),
  /// this will automatically pull with --allow-unrelated-histories and retry.
  Future<String> push(String path) async {
    return _lock.protect(() async {
      try {
        var result = await _shell.cd(path).run('git push');
        return result.outText;
      } on ShellException catch (e) {
        final errorText = e.result?.errText ?? e.message;

        // Check if this is a non-fast-forward rejection
        if (errorText.contains('non-fast-forward') ||
            errorText.contains('rejected') ||
            errorText.contains('failed to push') ||
            errorText.contains('fetch first')) {
          debugPrint('GitService: Push rejected, attempting pull and retry...');

          try {
            // Get the current branch
            final branch = await _getCurrentBranchInternal(path);

            // Pull with allow-unrelated-histories to merge divergent histories
            await _shell
                .cd(path)
                .run(
                  'git pull origin $branch --allow-unrelated-histories --no-rebase',
                );

            // Retry push
            var retryResult = await _shell.cd(path).run('git push');
            debugPrint('GitService: Push retry succeeded after pull');
            return retryResult.outText;
          } catch (pullError) {
            debugPrint('GitService: Pull and retry failed: $pullError');
            throw Exception(
              'Push failed: Remote has changes. Pull failed: $pullError',
            );
          }
        }

        throw Exception('Push failed: $errorText');
      } catch (e) {
        throw Exception('Push failed: $e');
      }
    });
  }

  Future<String?> getRemote(String path) async {
    try {
      var result = await _shell
          .cd(path)
          .run('git config --get remote.origin.url');
      return result.outText.trim().isEmpty ? null : result.outText.trim();
    } catch (e) {
      return null;
    }
  }

  Future<void> addRemote(String path, String url) async {
    await _shell.cd(path).run('git remote add origin $url');
  }

  Future<String> runGitCommand(List<String> args, String path) async {
    try {
      var result = await _shell.cd(path).run('git ${args.join(' ')}');
      return result.outText;
    } catch (e) {
      rethrow;
    }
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

  Future<String> getCurrentBranch(String path) async {
    return _lock.protect(() => _getCurrentBranchInternal(path));
  }

  /// Helper to check if the repo has any commits
  Future<bool> hasCommits(String path) async {
    try {
      await _shell.cd(path).run('git rev-parse HEAD');
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, String>>> getRecentCommits(
    String path, {
    int count = 5,
  }) async {
    return _lock.protect(() async {
      try {
        // First check if there are any commits
        final hasAnyCommits = await hasCommits(path);
        if (!hasAnyCommits) {
          return [];
        }

        const delimiter = '---COMMIT_DELIMITER---';
        var result = await _shell
            .cd(path)
            .run(
              'git log -n $count --pretty=format:"%h%n%an%n%ae%n%aI%n%B%n$delimiter"',
            );

        if (result.outText.isEmpty) return [];

        final commits = result.outText.split(delimiter);
        return commits
            .where((c) => c.trim().isNotEmpty)
            .map((c) {
              final lines = c.trim().split('\n');
              if (lines.length < 4) return null;
              final hash = lines[0].trim();
              final author = lines[1].trim();
              final email = lines[2].trim();
              final date = lines[3].trim();
              final message = lines.length > 4
                  ? lines.sublist(4).join('\n').trim()
                  : '';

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
                'hash': hash,
                'author': author,
                'email': email,
                'username': username ?? author,
                'date': date,
                'message': message,
              };
            })
            .whereType<Map<String, String>>()
            .toList();
      } catch (e) {
        debugPrint('Git Log Error: $e');
        return [];
      }
    });
  }

  Future<Map<String, int>> getCommitActivity(String path) async {
    return _lock.protect(() async {
      try {
        // First check if there are any commits
        final hasAnyCommits = await hasCommits(path);
        if (!hasAnyCommits) {
          return {};
        }

        var result = await _shell
            .cd(path)
            .run(
              'git log --date=short --pretty=format:"%ad" --since="1 year ago"',
            );
        final dates = result.outText.split('\n');
        final Map<String, int> activity = {};
        for (var date in dates) {
          if (date.trim().isEmpty) continue;
          activity[date.trim()] = (activity[date.trim()] ?? 0) + 1;
        }
        return activity;
      } catch (e) {
        debugPrint('Git Activity Error: $e');
        return {};
      }
    });
  }

  Future<List<String>> getStatus(String path) async {
    try {
      var result = await _shell.cd(path).run('git status --porcelain');
      final status = result.outText
          .split('\n')
          .where((line) => line.isNotEmpty)
          .toList();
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
        throw Exception('Pull failed: $e');
      }
    });
  }

  Future<String> diff(String path) async {
    try {
      var result = await _shell.cd(path).run('git diff HEAD');
      return result.outText;
    } catch (e) {
      debugPrint('Git Diff Error: $e');
      return '';
    }
  }

  Future<Map<String, dynamic>> getDiffStats(String path) async {
    return _lock.protect(() async {
      try {
        var result = await _shell
            .cd(path)
            .run('git diff HEAD --shortstat --numstat');
        final lines = result.outText.split('\n');

        int filesChanged = 0;
        int insertions = 0;
        int deletions = 0;
        List<Map<String, dynamic>> files = [];

        for (var line in lines) {
          if (line.contains('file')) {
            final match = RegExp(
              r'(\d+) files? changed(?:, (\d+) insertions?\(\+\))?(?:, (\d+) deletions?\(-\))?',
            ).firstMatch(line);
            if (match != null) {
              filesChanged = int.tryParse(match.group(1) ?? '0') ?? 0;
              insertions = int.tryParse(match.group(2) ?? '0') ?? 0;
              deletions = int.tryParse(match.group(3) ?? '0') ?? 0;
            }
          } else if (line.trim().isNotEmpty) {
            final parts = line.split('\t');
            if (parts.length >= 3) {
              files.add({
                'insertions': int.tryParse(parts[0]) ?? 0,
                'deletions': int.tryParse(parts[1]) ?? 0,
                'file': parts[2],
              });
            }
          }
        }

        return {
          'filesChanged': filesChanged,
          'insertions': insertions,
          'deletions': deletions,
          'files': files,
        };
      } catch (e) {
        debugPrint('Git Diff Stats Error: $e');
        return {
          'filesChanged': 0,
          'insertions': 0,
          'deletions': 0,
          'files': [],
        };
      }
    });
  }

  Future<bool> isGitRepo(String path) async {
    return await Directory('$path/.git').exists();
  }

  Future<int> getTotalCommitCount(String path) async {
    try {
      // First check if there are any commits
      final hasAnyCommits = await hasCommits(path);
      if (!hasAnyCommits) {
        return 0;
      }

      var result = await _shell.cd(path).run('git rev-list --count HEAD');
      return int.tryParse(result.outText.trim()) ?? 0;
    } catch (e) {
      debugPrint('GitService: Error getting total commit count: $e');
      return 0;
    }
  }

  Future<DateTime?> getRepoCreationDate(String path) async {
    try {
      // First check if there are any commits
      final hasAnyCommits = await hasCommits(path);
      if (!hasAnyCommits) {
        return null;
      }

      // Get all root commits (commits with no parents) using rev-list
      // Repositories with merged unrelated histories may have multiple root commits
      var result = await _shell
          .cd(path)
          .run('git rev-list --max-parents=0 HEAD --format="%aI"');

      // Output format is pairs of lines:
      // commit <hash>
      // <date>
      // We need to find the OLDEST date among all root commits
      final lines = result.outText.trim().split('\n');
      DateTime? oldestDate;

      for (final line in lines) {
        final trimmed = line.trim();
        // Skip the "commit <hash>" lines and empty lines
        if (trimmed.startsWith('commit ')) continue;
        if (trimmed.isEmpty) continue;

        // Try to parse as date
        final parsed = DateTime.tryParse(trimmed);
        if (parsed != null) {
          if (oldestDate == null || parsed.isBefore(oldestDate)) {
            oldestDate = parsed;
          }
        }
      }
      return oldestDate;
    } catch (e) {
      debugPrint('GitService: Error getting repo creation date: $e');
      return null;
    }
  }
}
