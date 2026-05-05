import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/diff_viewer/domain/models/diff_line.dart';
import 'package:velocity/features/diff_viewer/domain/utils/diff_parser.dart';

void main() {
  group('DiffParser.parse', () {
    test('parses simple unified diff with one hunk', () {
      const diff = '''diff --git a/file.txt b/file.txt
index abc..def 100644
--- a/file.txt
+++ b/file.txt
@@ -1,3 +1,4 @@
 line 1
+added line
 line 2
 line 3
''';
      final result = DiffParser.parse(diff, 'file.txt');
      expect(result.filePath, 'file.txt');
      expect(result.hunks.length, 1);
      expect(result.additions, 1);
      expect(result.deletions, 0);
    });

    test('parses diff with multiple hunks', () {
      const diff = '''@@ -1,3 +1,4 @@
 line 1
+new line
 line 2
 line 3
@@ -10,3 +11,2 @@
 line 10
-removed
 line 12
''';
      final result = DiffParser.parse(diff, 'file.txt');
      expect(result.hunks.length, 2);
    });

    test('counts additions correctly', () {
      const diff = '''@@ -1,2 +1,5 @@
 existing
+added1
+added2
+added3
 end
''';
      final result = DiffParser.parse(diff, 'f');
      expect(result.additions, 3);
    });

    test('counts deletions correctly', () {
      const diff = '''@@ -1,5 +1,2 @@
 existing
-del1
-del2
-del3
 end
''';
      final result = DiffParser.parse(diff, 'f');
      expect(result.deletions, 3);
    });

    test('detects new file mode', () {
      const diff = '''diff --git a/new.txt b/new.txt
new file mode 100644
--- /dev/null
+++ b/new.txt
@@ -0,0 +1,2 @@
+line 1
+line 2
''';
      final result = DiffParser.parse(diff, 'new.txt');
      expect(result.isNewFile, true);
    });

    test('detects deleted file mode', () {
      const diff = '''diff --git a/old.txt b/old.txt
deleted file mode 100644
--- a/old.txt
+++ /dev/null
@@ -1,2 +0,0 @@
-line 1
-line 2
''';
      final result = DiffParser.parse(diff, 'old.txt');
      expect(result.isDeletedFile, true);
    });

    test('detects binary files', () {
      const diff = '''diff --git a/image.png b/image.png
Binary files a/image.png and b/image.png differ
''';
      final result = DiffParser.parse(diff, 'image.png');
      expect(result.isBinary, true);
    });

    test('skips file header lines', () {
      const diff = '''diff --git a/f.txt b/f.txt
index 1234..5678 100644
--- a/f.txt
+++ b/f.txt
@@ -1,1 +1,1 @@
-old
+new
''';
      final result = DiffParser.parse(diff, 'f.txt');
      // No file header lines should appear in hunk lines
      final lines = result.hunks.first.lines;
      expect(lines.where((l) => l.type == DiffLineType.fileHeader), isEmpty);
    });

    test('parses hunk header regex correctly', () {
      const diff = '''@@ -10,5 +12,7 @@ function foo()
 context
''';
      final result = DiffParser.parse(diff, 'f');
      expect(result.hunks.first.oldStart, 10);
      expect(result.hunks.first.oldCount, 5);
      expect(result.hunks.first.newStart, 12);
      expect(result.hunks.first.newCount, 7);
    });

    test('handles hunk header with optional context text', () {
      const diff = '''@@ -1,5 +1,7 @@ class MyClass {
 line
''';
      final result = DiffParser.parse(diff, 'f');
      expect(result.hunks.first.header, contains('class MyClass'));
    });

    test('assigns correct line numbers to context lines', () {
      const diff = '''@@ -5,3 +5,3 @@
 context line
-old
+new
 another context
''';
      final result = DiffParser.parse(diff, 'f');
      final lines = result.hunks.first.lines;
      // First content line (context) should be at old:5, new:5
      final contextLine = lines.firstWhere((l) => l.type == DiffLineType.context);
      expect(contextLine.oldLineNumber, 5);
      expect(contextLine.newLineNumber, 5);
    });

    test('assigns correct oldLineNumber to deletions', () {
      const diff = '''@@ -3,2 +3,1 @@
-deleted line
 kept
''';
      final result = DiffParser.parse(diff, 'f');
      final deletion = result.hunks.first.lines.firstWhere(
        (l) => l.type == DiffLineType.deletion,
      );
      expect(deletion.oldLineNumber, 3);
      expect(deletion.newLineNumber, isNull);
    });

    test('assigns correct newLineNumber to additions', () {
      const diff = '''@@ -1,1 +1,2 @@
 existing
+new line
''';
      final result = DiffParser.parse(diff, 'f');
      final addition = result.hunks.first.lines.firstWhere(
        (l) => l.type == DiffLineType.addition,
      );
      expect(addition.newLineNumber, 2);
      expect(addition.oldLineNumber, isNull);
    });

    test('skips "No newline at end of file" marker', () {
      const diff = r'''@@ -1,1 +1,1 @@
-old
+new
\ No newline at end of file
''';
      final result = DiffParser.parse(diff, 'f');
      final lines = result.hunks.first.lines;
      expect(lines.where((l) => l.content.contains('No newline')), isEmpty);
    });

    test('handles empty diff text', () {
      final result = DiffParser.parse('', 'f');
      expect(result.hunks, isEmpty);
      expect(result.additions, 0);
      expect(result.deletions, 0);
    });

    test('handles diff with only headers (no hunks)', () {
      const diff = '''diff --git a/f.txt b/f.txt
index 1234..5678 100644
--- a/f.txt
+++ b/f.txt
''';
      final result = DiffParser.parse(diff, 'f.txt');
      expect(result.hunks, isEmpty);
    });
  });

  group('DiffParser.parseCommitDiff', () {
    test('splits multi-file diff into separate FileDiff objects', () {
      const rawDiff = '''diff --git a/file1.txt b/file1.txt
--- a/file1.txt
+++ b/file1.txt
@@ -1,1 +1,1 @@
-old1
+new1
diff --git a/file2.txt b/file2.txt
--- a/file2.txt
+++ b/file2.txt
@@ -1,1 +1,1 @@
-old2
+new2
''';
      final results = DiffParser.parseCommitDiff(rawDiff);
      expect(results.length, 2);
    });

    test('extracts file path from diff --git header', () {
      const rawDiff = '''diff --git a/src/main.dart b/src/main.dart
--- a/src/main.dart
+++ b/src/main.dart
@@ -1,1 +1,1 @@
-old
+new
''';
      final results = DiffParser.parseCommitDiff(rawDiff);
      expect(results.first.filePath, 'src/main.dart');
    });

    test('handles renamed files (a/old b/new)', () {
      const rawDiff = '''diff --git a/old_name.dart b/new_name.dart
--- a/old_name.dart
+++ b/new_name.dart
@@ -1,1 +1,1 @@
-old
+new
''';
      final results = DiffParser.parseCommitDiff(rawDiff);
      // Should use the "b/" path (new name)
      expect(results.first.filePath, 'new_name.dart');
    });

    test('returns empty list for empty input', () {
      final results = DiffParser.parseCommitDiff('');
      expect(results, isEmpty);
    });

    test('skips sections without valid header', () {
      const rawDiff = '''some random text
without diff headers
''';
      final results = DiffParser.parseCommitDiff(rawDiff);
      expect(results, isEmpty);
    });
  });

  group('DiffParser.toSideBySide', () {
    test('pairs context lines as (line, line)', () {
      const hunk = DiffHunk(
        header: '@@ -1,1 +1,1 @@',
        oldStart: 1,
        oldCount: 1,
        newStart: 1,
        newCount: 1,
        lines: [
          DiffLine(type: DiffLineType.hunkHeader, content: '@@ -1,1 +1,1 @@'),
          DiffLine(type: DiffLineType.context, content: 'unchanged', oldLineNumber: 1, newLineNumber: 1),
        ],
      );
      final rows = DiffParser.toSideBySide(hunk);
      expect(rows.length, 2);
      expect(rows[1].$1!.type, DiffLineType.context);
      expect(rows[1].$2!.type, DiffLineType.context);
    });

    test('pairs hunk headers as (line, line)', () {
      const hunk = DiffHunk(
        header: '@@ -1,1 +1,1 @@',
        oldStart: 1,
        oldCount: 1,
        newStart: 1,
        newCount: 1,
        lines: [
          DiffLine(type: DiffLineType.hunkHeader, content: '@@ -1,1 +1,1 @@'),
        ],
      );
      final rows = DiffParser.toSideBySide(hunk);
      expect(rows[0].$1!.type, DiffLineType.hunkHeader);
      expect(rows[0].$2!.type, DiffLineType.hunkHeader);
    });

    test('pairs deletion-only as (deletion, null)', () {
      const hunk = DiffHunk(
        header: '',
        oldStart: 1,
        oldCount: 1,
        newStart: 1,
        newCount: 0,
        lines: [
          DiffLine(type: DiffLineType.hunkHeader, content: '@@'),
          DiffLine(type: DiffLineType.deletion, content: 'removed', oldLineNumber: 1),
        ],
      );
      final rows = DiffParser.toSideBySide(hunk);
      expect(rows[1].$1!.type, DiffLineType.deletion);
      expect(rows[1].$2, isNull);
    });

    test('pairs addition-only as (null, addition)', () {
      const hunk = DiffHunk(
        header: '',
        oldStart: 1,
        oldCount: 0,
        newStart: 1,
        newCount: 1,
        lines: [
          DiffLine(type: DiffLineType.hunkHeader, content: '@@'),
          DiffLine(type: DiffLineType.addition, content: 'added', newLineNumber: 1),
        ],
      );
      final rows = DiffParser.toSideBySide(hunk);
      expect(rows[1].$1, isNull);
      expect(rows[1].$2!.type, DiffLineType.addition);
    });

    test('pairs consecutive deletion+addition as (deletion, addition)', () {
      const hunk = DiffHunk(
        header: '',
        oldStart: 1,
        oldCount: 1,
        newStart: 1,
        newCount: 1,
        lines: [
          DiffLine(type: DiffLineType.hunkHeader, content: '@@'),
          DiffLine(type: DiffLineType.deletion, content: 'old', oldLineNumber: 1),
          DiffLine(type: DiffLineType.addition, content: 'new', newLineNumber: 1),
        ],
      );
      final rows = DiffParser.toSideBySide(hunk);
      expect(rows[1].$1!.type, DiffLineType.deletion);
      expect(rows[1].$2!.type, DiffLineType.addition);
    });

    test('handles unequal deletions/additions (extra nulls)', () {
      const hunk = DiffHunk(
        header: '',
        oldStart: 1,
        oldCount: 3,
        newStart: 1,
        newCount: 1,
        lines: [
          DiffLine(type: DiffLineType.hunkHeader, content: '@@'),
          DiffLine(type: DiffLineType.deletion, content: 'del1', oldLineNumber: 1),
          DiffLine(type: DiffLineType.deletion, content: 'del2', oldLineNumber: 2),
          DiffLine(type: DiffLineType.deletion, content: 'del3', oldLineNumber: 3),
          DiffLine(type: DiffLineType.addition, content: 'add1', newLineNumber: 1),
        ],
      );
      final rows = DiffParser.toSideBySide(hunk);
      // Should have 3 paired rows (max of deletions and additions)
      // Row 1: (del1, add1), Row 2: (del2, null), Row 3: (del3, null)
      expect(rows[1].$1!.content, 'del1');
      expect(rows[1].$2!.content, 'add1');
      expect(rows[2].$1!.content, 'del2');
      expect(rows[2].$2, isNull);
      expect(rows[3].$1!.content, 'del3');
      expect(rows[3].$2, isNull);
    });

    test('handles hunk with only additions', () {
      const hunk = DiffHunk(
        header: '',
        oldStart: 1,
        oldCount: 0,
        newStart: 1,
        newCount: 2,
        lines: [
          DiffLine(type: DiffLineType.hunkHeader, content: '@@'),
          DiffLine(type: DiffLineType.addition, content: 'a1', newLineNumber: 1),
          DiffLine(type: DiffLineType.addition, content: 'a2', newLineNumber: 2),
        ],
      );
      final rows = DiffParser.toSideBySide(hunk);
      expect(rows[1].$1, isNull);
      expect(rows[1].$2!.content, 'a1');
      expect(rows[2].$1, isNull);
      expect(rows[2].$2!.content, 'a2');
    });

    test('handles hunk with only deletions', () {
      const hunk = DiffHunk(
        header: '',
        oldStart: 1,
        oldCount: 2,
        newStart: 1,
        newCount: 0,
        lines: [
          DiffLine(type: DiffLineType.hunkHeader, content: '@@'),
          DiffLine(type: DiffLineType.deletion, content: 'd1', oldLineNumber: 1),
          DiffLine(type: DiffLineType.deletion, content: 'd2', oldLineNumber: 2),
        ],
      );
      final rows = DiffParser.toSideBySide(hunk);
      expect(rows[1].$1!.content, 'd1');
      expect(rows[1].$2, isNull);
      expect(rows[2].$1!.content, 'd2');
      expect(rows[2].$2, isNull);
    });
  });
}
