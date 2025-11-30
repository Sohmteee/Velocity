import 'dart:async';

import 'package:flutter/material.dart';
import 'package:watcher/watcher.dart';

class WatcherService {
  final Map<String, StreamSubscription> _subscriptions = {};
  final Map<String, bool> _hasUncommittedChanges = {};

  void watch(String path, Function(String) onChange) {
    if (_subscriptions.containsKey(path)) return;

    final watcher = DirectoryWatcher(path);
    _subscriptions[path] = watcher.events.listen((event) {
      // We allow .git changes to detect commits/pushes/fetches for UI refresh
      // if (event.path.contains('.git') || event.path.contains(r'\.git')) return;

      debugPrint('WatcherService: Event for ${event.path}');
      _hasUncommittedChanges[path] = true;
      onChange(event.path);
    });
  }

  void stopWatching(String path) {
    _subscriptions[path]?.cancel();
    _subscriptions.remove(path);
    _hasUncommittedChanges.remove(path);
  }

  bool hasChanges(String path) {
    return _hasUncommittedChanges[path] ?? false;
  }

  void resetChanges(String path) {
    _hasUncommittedChanges[path] = false;
  }
}
