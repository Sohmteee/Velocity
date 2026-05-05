import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/services/git_service.dart';

void main() {
  group('GitDubiousOwnershipException', () {
    test('constructs with path and message', () {
      final exception = GitDubiousOwnershipException(
        'C:\\Users\\test\\repo',
        'dubious ownership in repository',
      );
      expect(exception.path, 'C:\\Users\\test\\repo');
      expect(exception.message, 'dubious ownership in repository');
    });

    test('generates correct suggestedCommand with forward slashes', () {
      final exception = GitDubiousOwnershipException(
        r'C:\Users\test\my repo',
        'error',
      );
      expect(
        exception.suggestedCommand,
        'git config --global --add safe.directory "C:/Users/test/my repo"',
      );
    });

    test('replaces all backslashes with forward slashes', () {
      final exception = GitDubiousOwnershipException(
        r'D:\projects\flutter\app',
        'err',
      );
      expect(exception.suggestedCommand, contains('D:/projects/flutter/app'));
      expect(exception.suggestedCommand, isNot(contains('\\')));
    });

    test('toString includes message', () {
      final exception = GitDubiousOwnershipException('/path', 'ownership error');
      expect(exception.toString(), contains('ownership error'));
      expect(exception.toString(), contains('GitDubiousOwnershipException'));
    });
  });

  group('GitService construction', () {
    test('creates service instance', () {
      final service = GitService();
      expect(service, isA<GitService>());
    });

    test('onCommit stream is broadcast', () {
      final service = GitService();
      // Should be able to listen multiple times (broadcast)
      service.onCommit.listen((_) {});
      service.onCommit.listen((_) {});
      service.dispose();
    });
  });

  group('GitService dispose', () {
    test('dispose completes without error', () {
      final service = GitService();
      expect(() => service.dispose(), returnsNormally);
    });
  });

  group('GitService closeRepo', () {
    test('closeRepo on uncached path does not throw', () {
      final service = GitService();
      expect(() => service.closeRepo('/nonexistent/path'), returnsNormally);
      service.dispose();
    });
  });

  // Note: Full integration tests for git operations (init, add, commit, push,
  // pull, etc.) require a real filesystem with temp git repos. These would be
  // better suited as integration tests using Directory.systemTemp and
  // Process.run('git', ['init', ...]).
  //
  // The following tests verify the service's error handling and edge cases
  // that can be tested without the git2dart FFI layer.

  group('GitService.getStatus edge cases', () {
    test('getStatus returns empty list for non-git directory', () async {
      final service = GitService();
      // A path that doesn't have .git/ will fail
      final result = await service.getStatus('/nonexistent/path/that/doesnt/exist');
      expect(result, isEmpty);
      service.dispose();
    });
  });

  group('GitService.isGitRepo', () {
    test('returns false for path without .git directory', () async {
      final service = GitService();
      // A temp directory without .git should return false
      final result = await service.isGitRepo('/this/path/does/not/exist');
      expect(result, false);
      service.dispose();
    });
  });
}
