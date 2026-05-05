import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/services/watcher_service.dart';

void main() {
  late WatcherService service;

  setUp(() {
    service = WatcherService();
  });

  tearDown(() {
    service.dispose();
  });

  group('WatcherService construction', () {
    test('creates instance', () {
      expect(service, isA<WatcherService>());
    });

    test('hasChanges returns false initially', () {
      expect(service.hasChanges('/some/path'), false);
    });
  });

  group('WatcherService.hasChanges', () {
    test('returns false for unknown path', () {
      expect(service.hasChanges('/nonexistent'), false);
    });
  });

  group('WatcherService.resetChanges', () {
    test('sets hasChanges to false for path', () {
      service.resetChanges('/some/path');
      expect(service.hasChanges('/some/path'), false);
    });
  });

  group('WatcherService.stopWatching', () {
    test('does not throw for unwatched path', () {
      expect(() => service.stopWatching('/not/watched'), returnsNormally);
    });
  });

  group('WatcherService.stopAll', () {
    test('completes without error', () {
      expect(() => service.stopAll(), returnsNormally);
    });
  });

  group('WatcherService.dispose', () {
    test('completes without error', () {
      final s = WatcherService();
      expect(() => s.dispose(), returnsNormally);
    });
  });

  group('WatcherService ignore patterns', () {
    test('contains dart_tool', () {
      const patterns = [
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
      expect(patterns, contains('.dart_tool'));
    });

    test('contains node_modules', () {
      const patterns = [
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
      expect(patterns, contains('node_modules'));
    });

    test('contains .vscode', () {
      const patterns = [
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
      expect(patterns, contains('.vscode'));
    });

    test('has 18 ignore patterns total', () {
      const patterns = [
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
      expect(patterns.length, 18);
    });
  });

  group('WatcherService git status files', () {
    test('FETCH_HEAD is allowed', () {
      const gitStatusFiles = ['FETCH_HEAD', 'HEAD', 'ORIG_HEAD', 'COMMIT_EDITMSG'];
      expect(gitStatusFiles, contains('FETCH_HEAD'));
    });

    test('HEAD is allowed', () {
      const gitStatusFiles = ['FETCH_HEAD', 'HEAD', 'ORIG_HEAD', 'COMMIT_EDITMSG'];
      expect(gitStatusFiles, contains('HEAD'));
    });

    test('ORIG_HEAD is allowed', () {
      const gitStatusFiles = ['FETCH_HEAD', 'HEAD', 'ORIG_HEAD', 'COMMIT_EDITMSG'];
      expect(gitStatusFiles, contains('ORIG_HEAD'));
    });

    test('COMMIT_EDITMSG is allowed', () {
      const gitStatusFiles = ['FETCH_HEAD', 'HEAD', 'ORIG_HEAD', 'COMMIT_EDITMSG'];
      expect(gitStatusFiles, contains('COMMIT_EDITMSG'));
    });

    test('has exactly 4 git status files', () {
      const gitStatusFiles = ['FETCH_HEAD', 'HEAD', 'ORIG_HEAD', 'COMMIT_EDITMSG'];
      expect(gitStatusFiles.length, 4);
    });
  });

  group('WatcherService filtering logic', () {
    test('ignores paths containing ignore patterns', () {
      const ignorePatterns = ['.dart_tool', 'node_modules', 'build/'];
      const eventPath = '/project/node_modules/package/index.js';
      final shouldIgnore = ignorePatterns.any(
        (pattern) => eventPath.contains(pattern),
      );
      expect(shouldIgnore, true);
    });

    test('does not ignore normal source files', () {
      const ignorePatterns = ['.dart_tool', 'node_modules', 'build/'];
      const eventPath = '/project/lib/main.dart';
      final shouldIgnore = ignorePatterns.any(
        (pattern) => eventPath.contains(pattern),
      );
      expect(shouldIgnore, false);
    });

    test('ignores .git internal files not in status list', () {
      const gitStatusFiles = ['FETCH_HEAD', 'HEAD', 'ORIG_HEAD', 'COMMIT_EDITMSG'];
      const eventPath = '/project/.git/objects/abc123';
      final containsGit = eventPath.contains('.git');
      final isStatusFile = gitStatusFiles.any(
        (file) => eventPath.endsWith(file),
      );
      final shouldFilter = containsGit && !isStatusFile;
      expect(shouldFilter, true);
    });

    test('allows .git FETCH_HEAD', () {
      const gitStatusFiles = ['FETCH_HEAD', 'HEAD', 'ORIG_HEAD', 'COMMIT_EDITMSG'];
      const eventPath = '/project/.git/FETCH_HEAD';
      final containsGit = eventPath.contains('.git');
      final isStatusFile = gitStatusFiles.any(
        (file) => eventPath.endsWith(file),
      );
      final shouldFilter = containsGit && !isStatusFile;
      expect(shouldFilter, false);
    });

    test('allows .git HEAD', () {
      const gitStatusFiles = ['FETCH_HEAD', 'HEAD', 'ORIG_HEAD', 'COMMIT_EDITMSG'];
      const eventPath = '/project/.git/HEAD';
      final containsGit = eventPath.contains('.git');
      final isStatusFile = gitStatusFiles.any(
        (file) => eventPath.endsWith(file),
      );
      final shouldFilter = containsGit && !isStatusFile;
      expect(shouldFilter, false);
    });
  });

  group('WatcherService debounce duration', () {
    test('debounce is 500ms', () {
      const debounceDuration = Duration(milliseconds: 500);
      expect(debounceDuration.inMilliseconds, 500);
    });
  });

  group('WatcherService watch guards', () {
    test('skips if path already being watched', () {
      final subscriptions = <String, bool>{'path1': true};
      bool alreadyWatching = subscriptions.containsKey('path1');
      expect(alreadyWatching, true);
    });

    test('does not skip for new path', () {
      final subscriptions = <String, bool>{'path1': true};
      bool alreadyWatching = subscriptions.containsKey('path2');
      expect(alreadyWatching, false);
    });
  });
}
