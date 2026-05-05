import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/dashboard/domain/models/commit_data.dart';

void main() {
  group('CommitData construction', () {
    test('creates with all required fields', () {
      final commit = CommitData(
        hash: 'abc1234',
        message: 'Initial commit',
        author: 'John Doe',
        date: '2024-01-01',
      );
      expect(commit.hash, 'abc1234');
      expect(commit.message, 'Initial commit');
      expect(commit.author, 'John Doe');
      expect(commit.date, '2024-01-01');
    });
  });

  group('fromGitLog', () {
    test('parses standard pipe-delimited log line', () {
      final commit = CommitData.fromGitLog('abc1234|John Doe|2024-01-01|Initial commit');
      expect(commit.hash, 'abc1234');
      expect(commit.author, 'John Doe');
      expect(commit.date, '2024-01-01');
      expect(commit.message, 'Initial commit');
    });

    test('handles message containing pipe characters', () {
      final commit = CommitData.fromGitLog('abc|author|2024-01-01|fix: handle | in strings');
      expect(commit.hash, 'abc');
      expect(commit.author, 'author');
      expect(commit.date, '2024-01-01');
      expect(commit.message, 'fix: handle | in strings');
    });

    test('handles multiple pipes in message', () {
      final commit = CommitData.fromGitLog('h|a|d|msg|with|many|pipes');
      expect(commit.hash, 'h');
      expect(commit.author, 'a');
      expect(commit.date, 'd');
      expect(commit.message, 'msg|with|many|pipes');
    });

    test('returns fallback CommitData when fewer than 4 parts', () {
      final commit = CommitData.fromGitLog('only|two|parts');
      expect(commit.hash, '');
      expect(commit.author, '');
      expect(commit.date, '');
      expect(commit.message, 'only|two|parts');
    });

    test('handles single-part string (no pipes)', () {
      final commit = CommitData.fromGitLog('just a message');
      expect(commit.hash, '');
      expect(commit.author, '');
      expect(commit.date, '');
      expect(commit.message, 'just a message');
    });

    test('handles empty string', () {
      final commit = CommitData.fromGitLog('');
      expect(commit.hash, '');
      expect(commit.message, '');
    });

    test('handles line with exactly 4 parts', () {
      final commit = CommitData.fromGitLog('hash|author|date|message');
      expect(commit.hash, 'hash');
      expect(commit.author, 'author');
      expect(commit.date, 'date');
      expect(commit.message, 'message');
    });
  });
}
