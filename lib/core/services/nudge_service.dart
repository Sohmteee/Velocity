import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitpilot/core/providers/git_providers.dart';
import 'package:gitpilot/features/settings/presentation/providers/settings_provider.dart';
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
      // ignore: avoid_print
      print(
        'NudgeService: Project $path was snoozed. Resetting snooze and starting timer.',
      );
      _isSnoozed[path] = false;
      // Start timer again since a new change happened after snooze
      _startTimer(path);
      return;
    }

    // If timer is already running, do nothing (we count from the FIRST change)
    if (_activeTimers.containsKey(path)) {
      // ignore: avoid_print
      print('NudgeService: Timer already running for $path. Ignoring change.');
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

    // ignore: avoid_print
    print(
      'NudgeService: Attempting to start timer. Interval setting: "$intervalStr"',
    );

    if (intervalStr == 'Off') {
      // ignore: avoid_print
      print('NudgeService: Nudge is Off.');
      return;
    }

    int minutes = 0;
    if (intervalStr.contains('hour')) {
      minutes = (int.tryParse(intervalStr.split(' ')[0]) ?? 0) * 60;
    } else {
      minutes = int.tryParse(intervalStr.split(' ')[0]) ?? 0;
    }

    if (minutes <= 0) {
      // ignore: avoid_print
      print('NudgeService: Invalid interval minutes: $minutes');
      return;
    }

    // ignore: avoid_print
    print('NudgeService: Starting Nudge Timer for $path: $minutes minutes');

    _activeTimers[path] = Timer(Duration(minutes: minutes), () {
      // ignore: avoid_print
      print('NudgeService: Timer Fired for $path');
      _triggerNotification(path);
      _activeTimers.remove(path);
    });
  }

  void _stopTimer(String path) {
    _activeTimers[path]?.cancel();
    _activeTimers.remove(path);
  }

  Future<void> _triggerNotification(String path) async {
    // Sanitize path for identifier (remove special chars)
    final sanitizedPath = path.replaceAll(RegExp(r'[^\w\s]+'), '_');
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
      // ignore: avoid_print
      print('NudgeService: Notification body clicked');
      windowManager.show();
      windowManager.focus();
      // Treat body click as "Yes" if they click the notification itself
      _handleCommitAction(path);
      _activeNotifications.remove(path);
    };

    notification.onClickAction = (actionIndex) {
      // ignore: avoid_print
      print('NudgeService: Notification action clicked. Index: $actionIndex');
      if (actionIndex == 0) {
        // Yes, Commit
        // ignore: avoid_print
        print('NudgeService: Handling "Yes, Commit" action');
        _handleCommitAction(path);
      } else if (actionIndex == 1) {
        // Snooze
        // ignore: avoid_print
        print('NudgeService: Handling "Snooze" action');
        snooze(path);
      }
      _activeNotifications.remove(path);
    };

    await notification.show();
  }

  Future<void> _handleCommitAction(String path) async {
    final settings = _ref.read(settingsProvider);
    if (settings.autoCommit) {
      try {
        final gitService = _ref.read(gitServiceProvider);
        final geminiService = _ref.read(geminiServiceProvider);

        // 1. Git Add
        await gitService.add(path);

        // 2. Get Diff (staged changes since we just added)
        final diff = await gitService.getStagedDiff(path);
        if (diff.trim().isEmpty) return;

        // 3. Generate Message
        final message = await geminiService.generateCommitMessage(
          settings.apiKey,
          diff,
        );

        // 4. Commit
        await gitService.commit(path, message);

        // 5. Push
        await gitService.push(path);

        // Notify success
        final notification = LocalNotification(
          title: "GitPilot",
          body: "Auto-committed and pushed successfully! 🚀",
        );
        notification.show();
      } catch (e, stack) {
        // ignore: avoid_print
        print('NudgeService: Auto-commit error: $e\n$stack');

        // On error, bring to foreground so user can see/fix
        windowManager.show();
        windowManager.focus();

        final notification = LocalNotification(
          title: "GitPilot",
          body: "Auto-commit failed: $e",
        );
        notification.show();
      }
    } else {
      // ignore: avoid_print
      print('NudgeService: Requesting manual commit for $path');
      windowManager.show();
      windowManager.focus();
      _commitRequestController.add(path);
      // ignore: avoid_print
      print('NudgeService: Commit request added to stream');
    }
  }
}
