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

  NudgeService(this._ref);

  void onProjectChange(String path) {
    // If already snoozed, we wait for the NEXT change to reset,
    // but the requirement says: "once it snoozes, it resets back to false until the next change comes"
    // So if we are here, a change HAS come.

    if (_isSnoozed[path] == true) {
      _isSnoozed[path] = false;
      // Start timer again since a new change happened after snooze
      _startTimer(path);
      return;
    }

    // If timer is already running, do nothing (we count from the FIRST change)
    if (_activeTimers.containsKey(path)) {
      // ignore: avoid_print
      print('Timer already running for $path');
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

    if (intervalStr == 'Off') return;

    final minutes = int.tryParse(intervalStr.split(' ')[0]) ?? 0;
    if (minutes <= 0) return;

    // ignore: avoid_print
    print('Starting Nudge Timer for $path: $minutes minutes');

    _activeTimers[path] = Timer(Duration(minutes: minutes), () {
      // ignore: avoid_print
      print('Nudge Timer Fired for $path');
      _triggerNotification(path);
      _activeTimers.remove(path);
    });
  }

  void _stopTimer(String path) {
    _activeTimers[path]?.cancel();
    _activeTimers.remove(path);
  }

  Future<void> _triggerNotification(String path) async {
    final notification = LocalNotification(
      identifier: 'nudge_$path',
      title: 'Gentle Nudge 🌿',
      body:
          'It\'s been a while since your last commit. Want to save your progress?',
      actions: [
        LocalNotificationAction(text: 'Yes, Commit'),
        LocalNotificationAction(text: 'Snooze'),
      ],
    );

    notification.onClick = () {
      windowManager.show();
      windowManager.focus();
    };

    notification.onClickAction = (actionIndex) {
      if (actionIndex == 0) {
        // Yes, Commit
        _handleCommitAction(path);
      } else if (actionIndex == 1) {
        // Snooze
        snooze(path);
      }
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

        // 2. Get Diff
        final diff = await gitService.diff(path);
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
      } catch (e) {
        // On error, bring to foreground so user can see/fix
        windowManager.show();
        windowManager.focus();

        final notification = LocalNotification(
          title: "GitPilot",
          body: "Auto-commit failed. Please check the app.",
        );
        notification.show();
      }
    } else {
      windowManager.show();
      windowManager.focus();
    }
  }
}
