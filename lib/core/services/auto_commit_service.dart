import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:velocity/core/services/gemini_service.dart';
import 'package:velocity/core/services/git_service.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';
import 'package:window_manager/window_manager.dart';

class AutoCommitService {
  final Ref _ref;
  final GitService _gitService;
  final GeminiService _geminiService;
  final Map<String, Timer> _activeTimers = {};
  final Map<String, bool> _isSnoozed = {};
  final Map<String, LocalNotification> _activeNotifications = {};
  final Map<String, bool> _hasNotifiedMissingKey = {};
  final Map<String, bool> _isCommitting = {};
  final Map<String, String> _currentStatus = {};
  final Map<String, DateTime> _timerExpirations = {};

  static const int _maxRetries = 3;
  static const Duration _retryDelay = Duration(seconds: 5);

  AutoCommitService(this._ref, this._gitService, this._geminiService) {
    // Listen for interval changes to update timers
    _ref.listen<String>(settingsProvider.select((s) => s.autoPushInterval), (
      previous,
      next,
    ) {
      if (previous != next) {
        debugPrint(
          'AutoCommitService: Interval changed from $previous to $next. Restarting timers.',
        );
        final paths = _activeTimers.keys.toList();
        for (final path in paths) {
          _startTimer(path);
        }
      }
    });

    // Listen for autoPush enable/disable
    _ref.listen<bool>(settingsProvider.select((s) => s.autoPush), (
      previous,
      next,
    ) {
      if (previous != next) {
        debugPrint('AutoCommitService: Auto-push enabled changed to $next');
        if (next) {
          // Enabled: Restart timers for all active projects?
          // We don't track "active projects" here easily, but we can restart existing timers if any were paused?
          // Actually, if it was disabled, _activeTimers should be empty.
          // But we might want to trigger a check for all open tabs.
          // For now, we just rely on new changes triggering timers.
        } else {
          // Disabled: Cancel all timers
          final paths = _activeTimers.keys.toList();
          for (final path in paths) {
            _stopTimer(path);
          }
        }
      }
    });
  }

  final _commitRequestController = StreamController<String>.broadcast();
  Stream<String> get commitRequestStream => _commitRequestController.stream;

  final _statusController =
      StreamController<({String path, String status})>.broadcast();
  Stream<({String path, String status})> get statusStream =>
      _statusController.stream;

  final _timerExpirationsController =
      StreamController<Map<String, DateTime>>.broadcast();
  Stream<Map<String, DateTime>> get timerExpirationsStream =>
      _timerExpirationsController.stream;

  DateTime? getTimerExpiration(String path) => _timerExpirations[path];
  Map<String, DateTime> get allTimerExpirations => Map.unmodifiable(_timerExpirations);

  String? getStatus(String path) => _currentStatus[path];

  /// Dispose resources. Call this on app shutdown.
  void dispose() {
    for (final timer in _activeTimers.values) {
      timer.cancel();
    }
    _activeTimers.clear();
    _commitRequestController.close();
    _statusController.close();
    _timerExpirationsController.close();
  }

  void onProjectChange(String path) {
    if (_isSnoozed[path] == true) {
      debugPrint(
        'AutoCommitService: Project $path was snoozed. Resetting snooze and starting timer.',
      );
      _isSnoozed[path] = false;
      _startTimer(path);
      return;
    }

    if (_activeTimers.containsKey(path)) {
      debugPrint(
        'AutoCommitService: Timer already running for $path. Ignoring change.',
      );
      return;
    }

    _startTimer(path);
  }

  void onCommit(String path) {
    _stopTimer(path);
    _isSnoozed[path] = false;
    _hasNotifiedMissingKey[path] = false;
  }

  void snooze(String path) {
    _stopTimer(path);
    _isSnoozed[path] = true;
  }

  void _startTimer(String path) {
    final settings = _ref.read(settingsProvider);

    if (!settings.autoPush) {
      debugPrint('AutoCommitService: Auto-push is disabled.');
      return;
    }

    final intervalStr = settings.autoPushInterval;

    debugPrint(
      'AutoCommitService: Attempting to start timer. Interval setting: "$intervalStr"',
    );

    int minutes = 0;
    if (intervalStr.contains('hour')) {
      minutes = (int.tryParse(intervalStr.split(' ')[0]) ?? 0) * 60;
    } else {
      minutes = int.tryParse(intervalStr.split(' ')[0]) ?? 0;
    }

    if (minutes <= 0) {
      debugPrint('AutoCommitService: Invalid interval minutes: $minutes');
      return;
    }

    // Cancel existing timer if any
    _activeTimers[path]?.cancel();

    debugPrint(
      'AutoCommitService: Starting Auto-Commit Timer for $path: $minutes minutes',
    );

    _activeTimers[path] = Timer(Duration(minutes: minutes), () {
      debugPrint('AutoCommitService: Timer Fired for $path');
      _handleTimerFired(path);
      _activeTimers.remove(path);
      _timerExpirations.remove(path);
      _timerExpirationsController.add(_timerExpirations);
    });

    _timerExpirations[path] = DateTime.now().add(Duration(minutes: minutes));
    _timerExpirationsController.add(_timerExpirations);
  }

  void _stopTimer(String path) {
    _activeTimers[path]?.cancel();
    _activeTimers.remove(path);
    _timerExpirations.remove(path);
    _timerExpirationsController.add(_timerExpirations);
  }

  Future<void> _handleTimerFired(String path) async {
    final settings = _ref.read(settingsProvider);

    if (settings.notifyBeforeAutoPush) {
      await _triggerNotification(path);
    } else {
      debugPrint(
        'AutoCommitService: Silent mode. Committing immediately for $path',
      );
      performAutoCommit(path);
    }
  }

  Future<void> _triggerNotification(String path) async {
    try {
      debugPrint('AutoCommitService: _triggerNotification called for $path');

      final sanitizedPath = path.replaceAll(RegExp(r'[^\w]+'), '_');
      debugPrint(
        'AutoCommitService: Sanitized identifier: autocommit_$sanitizedPath',
      );

      final notification = LocalNotification(
        identifier: 'autocommit_$sanitizedPath',
        title: 'Auto-Push Ready 🚀',
        body: 'Changes detected. Ready to push?',
        actions: [
          LocalNotificationAction(text: 'Proceed'),
          LocalNotificationAction(text: 'Snooze'),
        ],
      );

      _activeNotifications[path] = notification;

      notification.onClick = () {
        debugPrint('AutoCommitService: DEBUG: Notification onClick fired!');
        windowManager.show();
        windowManager.focus();
        _handleCommitAction(path);
        _activeNotifications.remove(path);
      };

      notification.onClickAction = (actionIndex) {
        debugPrint(
          'AutoCommitService: DEBUG: Notification onClickAction fired! Index: $actionIndex',
        );
        if (actionIndex == 0) {
          debugPrint('AutoCommitService: Handling "Proceed" action');
          _handleCommitAction(path);
        } else if (actionIndex == 1) {
          debugPrint('AutoCommitService: Handling "Snooze" action');
          snooze(path);
        }
        _activeNotifications.remove(path);
      };

      debugPrint('AutoCommitService: Calling notification.show()');
      await notification.show();
      debugPrint('AutoCommitService: notification.show() completed');
    } catch (e, stack) {
      debugPrint('AutoCommitService: Error showing notification: $e\n$stack');
    }
  }

  Future<void> _handleCommitAction(String path) async {
    debugPrint('AutoCommitService: User clicked commit for $path');
    await windowManager.show();
    await windowManager.focus();
    performAutoCommit(path);
  }

  Future<void> performAutoCommit(String path) async {
    if (_isCommitting[path] == true) {
      debugPrint('AutoCommitService: Already committing for $path. Skipping.');
      return;
    }
    _isCommitting[path] = true;

    debugPrint('AutoCommitService: Performing auto-commit for $path');
    final settings = _ref.read(settingsProvider);

    if (!settings.autoCommit) {
      debugPrint(
        'AutoCommitService: Auto-commit is disabled. Prompting manual commit dialog.',
      );
      _isCommitting[path] = false;
      _commitRequestController.add(path); // Route manual prompt
      return;
    }

    if (settings.apiKey.isEmpty) {
      debugPrint('AutoCommitService: API Key missing. Aborting.');
      if (_hasNotifiedMissingKey[path] != true) {
        _showNotification(
          path,
          'Auto-Push Failed',
          'Gemini API Key is missing. Please check settings to use auto commit generation.',
        );
        _hasNotifiedMissingKey[path] = true;
      }
      _isCommitting[path] = false;
      return;
    }
    // Reset flag if we have a key (or attempt to proceed)
    _hasNotifiedMissingKey[path] = false;

    try {
      // 1. Decide which diff to use: if anything is already staged, commit ONLY
      // the staged changes. Otherwise fall back to the full worktree diff and
      // stage everything before committing.
      _currentStatus[path] = 'Calculating diff...';
      _statusController.add((path: path, status: 'Calculating diff...'));

      final cachedDiff = await _gitService.runGitCommand([
        'diff',
        '--cached',
      ], path);
      final hasStaged = cachedDiff.trim().isNotEmpty;

      String diff;
      bool stageAllBeforeCommit;
      bool hasUntracked = false;

      if (hasStaged) {
        diff = cachedDiff;
        stageAllBeforeCommit = false;
      } else {
        diff = await _gitService.runGitCommand(['diff'], path);
        final status = await _gitService.getStatus(path);
        hasUntracked = status.any((s) => s.startsWith('??'));

        if (diff.trim().isEmpty && !hasUntracked) {
          debugPrint('AutoCommitService: No changes to commit.');
          return;
        }
        stageAllBeforeCommit = true;
      }

      // 2. Generate Message BEFORE staging (so files don't get stuck as staged if this fails)
      // Retry automatically on TimeoutException up to _maxRetries times.
      String message = '';
      {
        int attempt = 0;
        while (true) {
          attempt++;
          try {
            _currentStatus[path] = attempt == 1
                ? 'Generating commit message...'
                : 'Retrying ($attempt/$_maxRetries)...';
            _statusController.add((path: path, status: _currentStatus[path]!));

            message = await _geminiService.generateCommitMessage(
              settings.apiKey,
              diff.isEmpty ? 'Added new untracked files' : diff,
              truncationLimit: _getTruncationLimit(
                settings.diffTruncationLevel,
              ),
              style: settings.commitStyle,
              customPrompt: settings.customCommitPrompt,
            );
            break; // Success — exit retry loop
          } on TimeoutException {
            debugPrint(
              'AutoCommitService: Timeout on attempt $attempt/$_maxRetries for $path',
            );
            if (attempt >= _maxRetries) rethrow;
            await Future.delayed(_retryDelay);
          }
        }
      }

      // 3. Stage all changes NOW (only when we started from an unstaged state).
      // If the user pre-staged files, we commit exactly those and leave the
      // worktree alone.
      if (stageAllBeforeCommit) {
        _currentStatus[path] = 'Staging changes...';
        _statusController.add((path: path, status: 'Staging changes...'));
        await _gitService.add(path);

        // 4. Atomicity Check: Verify staged diff matches what we generated message for
        final stagedDiff = await _gitService.runGitCommand([
          'diff',
          '--cached',
        ], path);

        // If new changes were added between diff and staging, abort
        if (diff.isNotEmpty && stagedDiff != diff && !hasUntracked) {
          debugPrint(
            'AutoCommitService: Diff changed during message generation. Aborting.',
          );
          // Unstage to avoid leaving files staged
          await _gitService.runGitCommand(['reset', 'HEAD'], path);
          return;
        }
      }

      // 5. Commit
      _currentStatus[path] = 'Committing...';
      _statusController.add((path: path, status: 'Committing...'));
      await _gitService.commit(path, message);

      // 6. Push
      _currentStatus[path] = 'Pushing changes...';
      _statusController.add((path: path, status: 'Pushing changes...'));
      await _gitService.push(path);

      // 7. Notify Success
      /*
      if (settings.notifyAfterAutoCommit) {
        _showNotification(
          path,
          'Auto-Commit Success',
          'Successfully committed and pushed changes.',
        );
      }
      */
    } on QuotaExceededException {
      debugPrint('AutoCommitService: API quota exceeded during auto-commit');
      _showNotification(
        path,
        'API Quota Exceeded',
        'Wait 1 minute for rate limits, or until midnight PT for daily limits.',
      );
    } catch (e) {
      debugPrint('AutoCommitService: Error during auto-commit: $e');
      _showNotification(path, 'Auto-Commit Error', 'Failed to commit: $e');
    } finally {
      _isCommitting[path] = false;
      _currentStatus.remove(path);
      _statusController.add((path: path, status: ''));
    }
  }

  int _getTruncationLimit(String level) {
    switch (level) {
      case 'Low':
        return 2500;
      case 'Medium':
        return 5000;
      case 'High':
        return 10000;
      case 'Very High':
        return 20000;
      case 'Max':
        return 1000000;
      default:
        return 5000;
    }
  }

  Future<void> _showNotification(String path, String title, String body) async {
    final sanitizedPath = path.replaceAll(RegExp(r'[^\w]+'), '_');
    final notification = LocalNotification(
      identifier: 'autocommit_status_$sanitizedPath',
      title: title,
      body: body,
    );
    await notification.show();
  }
}
