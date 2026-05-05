import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/conflicts/domain/models/conflict_models.dart';

void main() {
  group('ConflictSection construction', () {
    test('creates with required fields', () {
      const section = ConflictSection(
        ours: 'our content',
        theirs: 'their content',
        startLine: 5,
      );
      expect(section.ours, 'our content');
      expect(section.theirs, 'their content');
      expect(section.startLine, 5);
    });
  });

  group('ConflictFile.parse', () {
    test('parses single conflict block', () {
      const content = '''line 1
<<<<<<< HEAD
our change
=======
their change
>>>>>>> branch
line 2''';
      final file = ConflictFile.parse('test.txt', content);
      expect(file.sections.length, 1);
      expect(file.sections[0].ours, 'our change');
      expect(file.sections[0].theirs, 'their change');
    });

    test('parses multiple conflict blocks', () {
      const content = '''<<<<<<< HEAD
ours1
=======
theirs1
>>>>>>> branch
middle
<<<<<<< HEAD
ours2
=======
theirs2
>>>>>>> branch''';
      final file = ConflictFile.parse('test.txt', content);
      expect(file.sections.length, 2);
      expect(file.sections[0].ours, 'ours1');
      expect(file.sections[0].theirs, 'theirs1');
      expect(file.sections[1].ours, 'ours2');
      expect(file.sections[1].theirs, 'theirs2');
    });

    test('returns empty sections when no conflict markers', () {
      const content = 'normal file\nwith no conflicts\n';
      final file = ConflictFile.parse('test.txt', content);
      expect(file.sections, isEmpty);
    });

    test('correctly identifies startLine (1-based)', () {
      const content = '''line 1
line 2
<<<<<<< HEAD
ours
=======
theirs
>>>>>>> branch''';
      final file = ConflictFile.parse('test.txt', content);
      expect(file.sections[0].startLine, 3); // 1-based, <<<<<<< is on line 3
    });

    test('handles empty ours side', () {
      const content = '''<<<<<<< HEAD
=======
their content
>>>>>>> branch''';
      final file = ConflictFile.parse('test.txt', content);
      expect(file.sections[0].ours, '');
      expect(file.sections[0].theirs, 'their content');
    });

    test('handles empty theirs side', () {
      const content = '''<<<<<<< HEAD
our content
=======
>>>>>>> branch''';
      final file = ConflictFile.parse('test.txt', content);
      expect(file.sections[0].ours, 'our content');
      expect(file.sections[0].theirs, '');
    });

    test('handles conflict at start of file', () {
      const content = '''<<<<<<< HEAD
first line ours
=======
first line theirs
>>>>>>> branch
rest of file''';
      final file = ConflictFile.parse('test.txt', content);
      expect(file.sections[0].startLine, 1);
      expect(file.sections[0].ours, 'first line ours');
    });

    test('handles conflict at end of file', () {
      const content = '''some content
<<<<<<< HEAD
last ours
=======
last theirs
>>>>>>> branch''';
      final file = ConflictFile.parse('test.txt', content);
      expect(file.sections.length, 1);
      expect(file.sections[0].theirs, 'last theirs');
    });

    test('handles multi-line ours and theirs', () {
      const content = '''<<<<<<< HEAD
line 1 ours
line 2 ours
line 3 ours
=======
line 1 theirs
line 2 theirs
>>>>>>> branch''';
      final file = ConflictFile.parse('test.txt', content);
      expect(file.sections[0].ours, 'line 1 ours\nline 2 ours\nline 3 ours');
      expect(file.sections[0].theirs, 'line 1 theirs\nline 2 theirs');
    });
  });

  group('ConflictFile properties', () {
    test('fileName returns last path segment', () {
      final file = ConflictFile.parse('src/lib/main.dart', '');
      expect(file.fileName, 'main.dart');
    });

    test('conflictCount returns number of sections', () {
      const content = '''<<<<<<< HEAD
a
=======
b
>>>>>>> branch
<<<<<<< HEAD
c
=======
d
>>>>>>> branch''';
      final file = ConflictFile.parse('test.txt', content);
      expect(file.conflictCount, 2);
    });

    test('conflictCount returns 0 when no conflicts', () {
      final file = ConflictFile.parse('test.txt', 'no conflicts');
      expect(file.conflictCount, 0);
    });
  });

  group('buildOursVersion', () {
    test('replaces conflict with ours content for single conflict', () {
      const content = '''before
<<<<<<< HEAD
our line
=======
their line
>>>>>>> branch
after''';
      final file = ConflictFile.parse('test.txt', content);
      final result = file.buildOursVersion();
      expect(result, contains('our line'));
      expect(result, isNot(contains('their line')));
      expect(result, contains('before'));
      expect(result, contains('after'));
    });

    test('replaces all conflicts with ours for multiple conflicts', () {
      const content = '''<<<<<<< HEAD
ours1
=======
theirs1
>>>>>>> branch
middle
<<<<<<< HEAD
ours2
=======
theirs2
>>>>>>> branch''';
      final file = ConflictFile.parse('test.txt', content);
      final result = file.buildOursVersion();
      expect(result, contains('ours1'));
      expect(result, contains('ours2'));
      expect(result, isNot(contains('theirs1')));
      expect(result, isNot(contains('theirs2')));
      expect(result, contains('middle'));
    });

    test('preserves non-conflict lines', () {
      const content = '''line 1
line 2
<<<<<<< HEAD
ours
=======
theirs
>>>>>>> branch
line 3
line 4''';
      final file = ConflictFile.parse('test.txt', content);
      final result = file.buildOursVersion();
      expect(result, contains('line 1'));
      expect(result, contains('line 2'));
      expect(result, contains('line 3'));
      expect(result, contains('line 4'));
    });
  });

  group('buildTheirsVersion', () {
    test('replaces conflict with theirs content for single conflict', () {
      const content = '''before
<<<<<<< HEAD
our line
=======
their line
>>>>>>> branch
after''';
      final file = ConflictFile.parse('test.txt', content);
      final result = file.buildTheirsVersion();
      expect(result, contains('their line'));
      expect(result, isNot(contains('our line')));
      expect(result, contains('before'));
      expect(result, contains('after'));
    });

    test('replaces all conflicts with theirs for multiple conflicts', () {
      const content = '''<<<<<<< HEAD
ours1
=======
theirs1
>>>>>>> branch
<<<<<<< HEAD
ours2
=======
theirs2
>>>>>>> branch''';
      final file = ConflictFile.parse('test.txt', content);
      final result = file.buildTheirsVersion();
      expect(result, contains('theirs1'));
      expect(result, contains('theirs2'));
      expect(result, isNot(contains('ours1')));
      expect(result, isNot(contains('ours2')));
    });

    test('preserves non-conflict lines', () {
      const content = '''header
<<<<<<< HEAD
x
=======
y
>>>>>>> branch
footer''';
      final file = ConflictFile.parse('test.txt', content);
      final result = file.buildTheirsVersion();
      expect(result, contains('header'));
      expect(result, contains('footer'));
    });
  });

  group('edge cases', () {
    test('file with only conflict markers (no surrounding content)', () {
      const content = '''<<<<<<< HEAD
only ours
=======
only theirs
>>>>>>> branch''';
      final file = ConflictFile.parse('test.txt', content);
      expect(file.sections.length, 1);
      expect(file.buildOursVersion().trim(), 'only ours');
      expect(file.buildTheirsVersion().trim(), 'only theirs');
    });

    test('preserves path in rawContent', () {
      const content = 'anything';
      final file = ConflictFile.parse('src/file.dart', content);
      expect(file.path, 'src/file.dart');
      expect(file.rawContent, content);
    });
  });
}
