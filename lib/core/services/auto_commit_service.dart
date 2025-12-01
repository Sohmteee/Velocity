import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';
import 'package:window_manager/window_manager.dart';

class AutoCommitService {
  final Ref _ref;
  final Map<String, Timer> _activeTimers = {};
  final Map<String, bool> _isSnoozed = {};
  final Map<String, LocalNotification> _activeNotifications = {};

  AutoCommitService(this._ref);

  final _commitRequestController = StreamController<String>.broadcast();
  Stream<String> get commitRequestStream => _commitRequestController.stream;

  void onProjectChange(String path) {
    // If already snoozed, we wait for the NEXT change to reset,
    // but the requirement says: "once it snoozes, it resets back to false until the next change comes"
    // So if we are here, a change HAS come.

    if (_isSnoozed[path] == true) {
      debugPrint(
        'AutoCommitService: Project $path was snoozed. Resetting snooze and starting timer.',
      );
      _isSnoozed[path] = false;
      // Start timer again since a new change happened after snooze
      _startTimer(path);
      return;
    }

    // If timer is already running, do nothing (we count from the FIRST change)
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
      // Silent mode: just do it
      debugPrint(
        'AutoCommitService: Silent mode. Committing immediately for $path',
      );
      _commitRequestController.add(path);
    }
  }

  Future<void> _triggerNotification(String path) async {
    try {
      debugPrint('AutoCommitService: _triggerNotification called for $path');

      // Sanitize path for identifier (remove special chars)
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

      // Store notification to prevent GC
      _activeNotifications[path] = notification;

      notification.onClick = () {
        debugPrint('AutoCommitService: DEBUG: Notification onClick fired!');
        windowManager.show();
        windowManager.focus();
        // Treat body click as "Proceed"
        _handleCommitAction(path);
        _activeNotifications.remove(path);
      };

      notification.onClickAction = (actionIndex) {
        debugPrint(
          'AutoCommitService: DEBUG: Notification onClickAction fired! Index: $actionIndex',
        );
        if (actionIndex == 0) {
          // Proceed
          debugPrint('AutoCommitService: Handling "Proceed" action');
          _handleCommitAction(path);
        } else if (actionIndex == 1) {
          // Snooze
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

    // Bring app to foreground
    await windowManager.show();
    await windowManager.focus();

    // Signal ProjectScreen to handle the actual commit logic
    _commitRequestController.add(path);

    debugPrint('AutoCommitService: Commit request added to stream for $path');
  }
}
