import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:window_manager/window_manager.dart';

class NudgeService {
  final Ref _ref;
  final Map<String, Timer> _activeTimers = {};
  final Map<String, bool> _isSnoozed = {};
  final Map<String, LocalNotification> _activeNotifications = {};

  NudgeService(this._ref);

  final _commitRequestController = StreamController<String>.broadcast();
  Stream<String> get commitRequestStream => _commitRequestController.stream;

  void onProjectChange(String path) {
    // If already snoozed, we wait for the NEXT change to reset,
    // but the requirement says: "once it snoozes, it resets back to false until the next change comes"
    // So if we are here, a change HAS come.

    if (_isSnoozed[path] == true) {
      debugPrint(
        'NudgeService: Project $path was snoozed. Resetting snooze and starting timer.',
      );
      _isSnoozed[path] = false;
      // Start timer again since a new change happened after snooze
      _startTimer(path);
      return;
    }

    // If timer is already running, do nothing (we count from the FIRST change)
    if (_activeTimers.containsKey(path)) {
      debugPrint(
        'NudgeService: Timer already running for $path. Ignoring change.',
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
    final intervalStr = settings.nudgeInterval;

    debugPrint(
      'NudgeService: Attempting to start timer. Interval setting: "$intervalStr"',
    );

    if (intervalStr == 'Off') {
      debugPrint('NudgeService: Nudge is Off.');
      return;
    }

    int minutes = 0;
    if (intervalStr.contains('hour')) {
      minutes = (int.tryParse(intervalStr.split(' ')[0]) ?? 0) * 60;
    } else {
      minutes = int.tryParse(intervalStr.split(' ')[0]) ?? 0;
    }

    if (minutes <= 0) {
      debugPrint('NudgeService: Invalid interval minutes: $minutes');
      return;
    }

    debugPrint(
      'NudgeService: Starting Nudge Timer for $path: $minutes minutes',
    );

    _activeTimers[path] = Timer(Duration(minutes: minutes), () {
      debugPrint('NudgeService: Timer Fired for $path');
      _triggerNotification(path);
      _activeTimers.remove(path);
    });
  }

  void _stopTimer(String path) {
    _activeTimers[path]?.cancel();
    _activeTimers.remove(path);
  }

  Future<void> _triggerNotification(String path) async {
    try {
      debugPrint('NudgeService: _triggerNotification called for $path');

      // Sanitize path for identifier (remove special chars)
      final sanitizedPath = path.replaceAll(RegExp(r'[^\w]+'), '_');
      debugPrint('NudgeService: Sanitized identifier: nudge_$sanitizedPath');

      final notification = LocalNotification(
        identifier: 'nudge_$sanitizedPath',
        title: 'Gentle Nudge 🌿',
        body:
            'It\'s been a while since your last commit. Want to save your progress?',
        actions: [
          LocalNotificationAction(text: 'Yes, Commit'),
          LocalNotificationAction(text: 'Snooze'),
        ],
      );

      // Store notification to prevent GC
      _activeNotifications[path] = notification;

      notification.onClick = () {
        debugPrint('NudgeService: DEBUG: Notification onClick fired!');
        debugPrint('NudgeService: Notification body clicked');
        windowManager.show();
        windowManager.focus();
        // Treat body click as "Yes" if they click the notification itself
        _handleCommitAction(path);
        _activeNotifications.remove(path);
      };

      notification.onClickAction = (actionIndex) {
        debugPrint(
          'NudgeService: DEBUG: Notification onClickAction fired! Index: $actionIndex',
        );
        debugPrint(
          'NudgeService: Notification action clicked. Index: $actionIndex',
        );
        if (actionIndex == 0) {
          // Yes, Commit
          debugPrint('NudgeService: Handling "Yes, Commit" action');
          _handleCommitAction(path);
        } else if (actionIndex == 1) {
          // Snooze
          debugPrint('NudgeService: Handling "Snooze" action');
          snooze(path);
        }
        _activeNotifications.remove(path);
      };

      debugPrint('NudgeService: Calling notification.show()');
      await notification.show();
      debugPrint('NudgeService: notification.show() completed');
    } catch (e, stack) {
      debugPrint('NudgeService: Error showing notification: $e\n$stack');
    }
  }

  Future<void> _handleCommitAction(String path) async {
    debugPrint('NudgeService: User clicked commit for $path');

    // Bring app to foreground
    await windowManager.show();
    await windowManager.focus();

    // Signal ProjectScreen to handle the actual commit logic
    _commitRequestController.add(path);

    debugPrint('NudgeService: Commit request added to stream for $path');
  }
}
