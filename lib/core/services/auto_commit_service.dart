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

  AutoCommitService(this._ref, this._gitService, this._geminiService) {
    // Listen for interval changes to update timers
    _ref.listen<String>(settingsProvider.select((s) => s.autoCommitInterval), (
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

    // Listen for autoCommit enable/disable
    _ref.listen<bool>(settingsProvider.select((s) => s.autoCommit), (
      previous,
      next,
    ) {
      if (previous != next) {
        debugPrint('AutoCommitService: Auto-commit enabled changed to $next');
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
      );
      _isSnoozed[path] = false;
      _startTimer(path);
      return;
    }

    void if (_activeTimers.containsKey(path)) {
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

    if (!settings.autoCommit) {
      debugPrint('AutoCommitService: Auto-commit is disabled.');
      return;
    }

    final intervalStr = settings.autoCommitInterval;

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
    });
  }

  void _stopTimer(String path) {
    _activeTimers[path]?.cancel();
    _activeTimers.remove(path);
  }

  Future<void> _handleTimerFired(String path) async {
    final settings = _ref.read(settingsProvider);

    if (settings.notifyBeforeAutoCommit) {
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
        title: 'Auto-Commit Ready 🚀',
        body: 'Changes detected. Ready to auto-commit and push?',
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

    if (settings.apiKey.isEmpty) {
      debugPrint('AutoCommitService: API Key missing. Aborting.');
      if (_hasNotifiedMissingKey[path] != true) {
        _showNotification(
          path,
          'Auto-Commit Failed',
          'Gemini API Key is missing. Please check settings.',
        );
        _hasNotifiedMissingKey[path] = true;
      }
      _isCommitting[path] = false;
      return;
    }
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
