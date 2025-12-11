import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:watcher/watcher.dart';

class WatcherService {
  final Map<String, StreamSubscription> _subscriptions = {};
  final Map<String, bool> _hasUncommittedChanges = {};
  final Map<String, Timer?> _debounceTimers = {};

  final _eventController = StreamController<String>.broadcast();
  Stream<String> get events => _eventController.stream;

  /// Patterns to ignore (these files/folders change frequently but aren't code)
  static const _ignorePatterns = [
    '.dart_tool',
    '.idea',
    '.vscode',
    'build/',
    'node_modules',
    '.flutter-plugins',
    '.flutter-plugins-dependencies',
    '.packages',
    '.pub-cache',
    '.pub',
    '__pycache__',
    '.DS_Store',
    'Thumbs.db',
    '.log',
    '.tmp',
    '.temp',
    '.lock',
    'pubspec.lock',
  ];

  /// Git-internal files that indicate sync status changes
  static const _gitStatusFiles = [
    'FETCH_HEAD',
    'HEAD',
    'ORIG_HEAD',
    'COMMIT_EDITMSG',
  ];

  /// Debounce duration in milliseconds
  static const _debounceDuration = Duration(milliseconds: 500);

  void watch(String path, {List<String> ignorePatterns = const []}) {
    if (_subscriptions.containsKey(path)) return;

    if (!Directory(path).existsSync()) {
      debugPrint('WatcherService: Skipping watch for non-existent path: $path');
      return;
    }

    debugPrint('WatcherService: Starting watch for $path');
    try {
      final watcher = DirectoryWatcher(path);
      _subscriptions[path] = watcher.events.listen(
        (event) {
          final eventPath = event.path;

          // Check ignore patterns (built-in and custom)
          final allIgnorePatterns = [..._ignorePatterns, ...ignorePatterns];
          if (allIgnorePatterns.any((pattern) => eventPath.contains(pattern))) {
            return;
          }

          // Filter out most .git internal files (they cause too many events)
          if (eventPath.contains('.git')) {
            // Only allow specific git files that indicate meaningful changes
            final isGitStatusFile = _gitStatusFiles.any(
              (file) => eventPath.endsWith(file),
            );
            if (!isGitStatusFile) {
              return;
            }
          }

          // Debounce: Cancel any pending timer and start a new one
          _debounceTimers[path]?.cancel();
          _debounceTimers[path] = Timer(_debounceDuration, () {
            debugPrint('WatcherService: Event for $eventPath');
            _hasUncommittedChanges[path] = true;
            _eventController.add(eventPath);
          });
        },
        onError: (e) {
          debugPrint('WatcherService: Error watching path $path: $e');
          stopWatching(path);
        },
      );
    } catch (e) {
      debugPrint('WatcherService: Failed to start watcher for $path: $e');
    }
  }

  void stopWatching(String path) {
    debugPrint('WatcherService: Stopping watch for $path');
    _debounceTimers[path]?.cancel();
    _debounceTimers.remove(path);
    _subscriptions[path]?.cancel();
    _subscriptions.remove(path);
    _hasUncommittedChanges.remove(path);
  }

  void stopAll() {
    for (final timer in _debounceTimers.values) {
      timer?.cancel();
    }
    _debounceTimers.clear();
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
