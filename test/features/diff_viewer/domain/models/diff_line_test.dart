import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/diff_viewer/domain/models/diff_line.dart';

void main() {
  group('DiffLineType enum', () {
    test('has 5 values', () {
      expect(DiffLineType.values.length, 5);
    });

    test('contains all expected values', () {
      expect(DiffLineType.values, containsAll([
        DiffLineType.context,
        DiffLineType.addition,
        DiffLineType.deletion,
        DiffLineType.hunkHeader,
        DiffLineType.fileHeader,
      ]));
    });
  });

  group('DiffLine', () {
    test('constructs with all parameters', () {
      const line = DiffLine(
        type: DiffLineType.addition,
        content: 'new line',
        oldLineNumber: null,
        newLineNumber: 5,
      );
      expect(line.type, DiffLineType.addition);
      expect(line.content, 'new line');
      expect(line.oldLineNumber, isNull);
      expect(line.newLineNumber, 5);
    });

    test('nullable oldLineNumber/newLineNumber default to null', () {
      const line = DiffLine(type: DiffLineType.context, content: 'content');
      expect(line.oldLineNumber, isNull);
      expect(line.newLineNumber, isNull);
    });

    test('const constructor works', () {
      const line = DiffLine(type: DiffLineType.deletion, content: 'removed');
      expect(line, isA<DiffLine>());
    });

    test('context line has both line numbers', () {
      const line = DiffLine(
        type: DiffLineType.context,
        content: 'unchanged',
        oldLineNumber: 10,
        newLineNumber: 12,
      );
      expect(line.oldLineNumber, 10);
      expect(line.newLineNumber, 12);
    });
  });

  group('DiffHunk', () {
    test('constructs with all parameters', () {
      const hunk = DiffHunk(
        header: '@@ -1,5 +1,7 @@',
        oldStart: 1,
        oldCount: 5,
        newStart: 1,
        newCount: 7,
        lines: [],
      );
      expect(hunk.header, '@@ -1,5 +1,7 @@');
      expect(hunk.oldStart, 1);
      expect(hunk.oldCount, 5);
      expect(hunk.newStart, 1);
      expect(hunk.newCount, 7);
      expect(hunk.lines, isEmpty);
    });

    test('const constructor works', () {
      const hunk = DiffHunk(
        header: '',
        oldStart: 0,
        oldCount: 0,
        newStart: 0,
        newCount: 0,
        lines: [],
      );
      expect(hunk, isA<DiffHunk>());
    });
  });

  group('FileDiff', () {
    test('constructs with required parameters', () {
      const diff = FileDiff(
        filePath: 'lib/main.dart',
        hunks: [],
        additions: 3,
        deletions: 1,
      );
      expect(diff.filePath, 'lib/main.dart');
      expect(diff.hunks, isEmpty);
      expect(diff.additions, 3);
      expect(diff.deletions, 1);
    });

    test('default isNewFile is false', () {
      const diff = FileDiff(filePath: '', hunks: [], additions: 0, deletions: 0);
      expect(diff.isNewFile, false);
    });

    test('default isDeletedFile is false', () {
      const diff = FileDiff(filePath: '', hunks: [], additions: 0, deletions: 0);
      expect(diff.isDeletedFile, false);
    });

    test('default isBinary is false', () {
      const diff = FileDiff(filePath: '', hunks: [], additions: 0, deletions: 0);
      expect(diff.isBinary, false);
    });

    test('can set all flags to true', () {
      const diff = FileDiff(
        filePath: 'binary.png',
        hunks: [],
        additions: 0,
        deletions: 0,
        isNewFile: true,
        isDeletedFile: true,
        isBinary: true,
      );
      expect(diff.isNewFile, true);
      expect(diff.isDeletedFile, true);
      expect(diff.isBinary, true);
    });
  });
}
