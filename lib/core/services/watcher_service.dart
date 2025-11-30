import 'dart:async';

import 'package:watcher/watcher.dart';

class WatcherService {
  final Map<String, StreamSubscription> _subscriptions = {};
  final Map<String, bool> _hasUncommittedChanges = {};

  void watch(String path, Function(String) onChange) {
    if (_subscriptions.containsKey(path)) return;

    final watcher = DirectoryWatcher(path);
    _subscriptions[path] = watcher.events.listen((event) {
      // Ignore changes in .git directory to prevent infinite loops
      if (event.path.contains('.git') || event.path.contains(r'\.git')) return;

      _hasUncommittedChanges[path] = true;
      onChange(path);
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
