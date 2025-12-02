import 'dart:async';

import 'package:flutter/material.dart';
import 'package:watcher/watcher.dart';

class WatcherService {
  final Map<String, StreamSubscription> _subscriptions = {};
  final Map<String, bool> _hasUncommittedChanges = {};

  final _eventController = StreamController<String>.broadcast();
  Stream<String> get events => _eventController.stream;

  void watch(String path, {List<String> ignorePatterns = const []}) {
    if (_subscriptions.containsKey(path)) return;

    debugPrint('WatcherService: Starting watch for $path');
    final watcher = DirectoryWatcher(path);
    _subscriptions[path] = watcher.events.listen((event) {
      // Check ignore patterns
      if (ignorePatterns.any((pattern) => event.path.contains(pattern))) {
        return;
      }

      // We allow .git changes to detect commits/pushes/fetches for UI refresh
      // if (event.path.contains('.git') || event.path.contains(r'\.git')) return;

      debugPrint('WatcherService: Event for ${event.path}');
      _hasUncommittedChanges[path] = true;
      _eventController.add(event.path);
    });
  }

  void stopWatching(String path) {
    debugPrint('WatcherService: Stopping watch for $path');
    _subscriptions[path]?.cancel();
    _subscriptions.remove(path);
    _hasUncommittedChanges.remove(path);
  }

  void stopAll() {
    for (final sub in _subscriptions.values) {
      sub.cancel();
    }
    _subscriptions.clear();
    _hasUncommittedChanges.clear();
  }

  bool hasChanges(String path) {
    return _hasUncommittedChanges[path] ?? false;
  }

  void resetChanges(String path) {
    _hasUncommittedChanges[path] = false;
  }

  void dispose() {
    stopAll();
    _eventController.close();
  }
}
