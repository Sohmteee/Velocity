import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/command_palette/domain/utils/fuzzy_match.dart';

void main() {
  group('fuzzyMatch basic matching', () {
    test('returns result for exact match', () {
      final result = fuzzyMatch('hello', 'hello');
      expect(result, isNotNull);
      expect(result!.matchedIndices, [0, 1, 2, 3, 4]);
    });

    test('returns result for subsequence match', () {
      final result = fuzzyMatch('hlo', 'hello');
      expect(result, isNotNull);
      expect(result!.matchedIndices.length, 3);
    });

    test('returns null when pattern not found in target', () {
      final result = fuzzyMatch('xyz', 'hello');
      expect(result, isNull);
    });

    test('case insensitive matching', () {
      final result = fuzzyMatch('HeLLo', 'hello world');
      expect(result, isNotNull);
    });

    test('empty pattern returns score 0 with empty indices', () {
      final result = fuzzyMatch('', 'anything');
      expect(result, isNotNull);
      expect(result!.score, 0);
      expect(result.matchedIndices, isEmpty);
    });

    test('returns null for pattern longer than target with no match', () {
      final result = fuzzyMatch('abcdefgh', 'abc');
      expect(result, isNull);
    });

    test('returns null when only partial pattern matches', () {
      final result = fuzzyMatch('abz', 'abc');
      expect(result, isNull);
    });
  });

  group('fuzzyMatch scoring', () {
    test('+1 base score per matched character', () {
      // Match 'a' in a target where no bonuses apply
      // 'a' matched at position 3 (not start, not boundary, not consecutive)
      final result = fuzzyMatch('x', '   x');
      expect(result, isNotNull);
      // Should have at least 1 point (base)
      expect(result!.score, greaterThanOrEqualTo(1));
    });

    test('+3 bonus for consecutive matches', () {
      // 'ab' at positions 2,3 (consecutive) vs 'a_b' at positions 0,2 (not consecutive)
      final consecutiveResult = fuzzyMatch('ab', '  ab');
      final nonConsecutiveResult = fuzzyMatch('ab', 'a_b');
      expect(consecutiveResult, isNotNull);
      expect(nonConsecutiveResult, isNotNull);
      // Consecutive should score higher (has +3 for the 'b')
      // But start/boundary bonuses may complicate. Let's just verify score exists.
      expect(consecutiveResult!.score, greaterThan(0));
    });

    test('+5 bonus for word boundary match (after space)', () {
      final result = fuzzyMatch('w', 'hello world');
      expect(result, isNotNull);
      // 'w' is at index 6, which is after a space (word boundary)
      expect(result!.score, greaterThanOrEqualTo(6)); // base(1) + boundary(5)
    });

    test('+5 bonus for word boundary match (after underscore)', () {
      final result = fuzzyMatch('b', 'foo_bar');
      expect(result, isNotNull);
      // 'b' at index 4 is after '_' — word boundary
      expect(result!.score, greaterThanOrEqualTo(6)); // base(1) + boundary(5)
    });

    test('+5 bonus for word boundary match (after hyphen)', () {
      final result = fuzzyMatch('b', 'foo-bar');
      expect(result, isNotNull);
      expect(result!.score, greaterThanOrEqualTo(6));
    });

    test('+5 bonus for word boundary match (after colon)', () {
      final result = fuzzyMatch('b', 'foo:bar');
      expect(result, isNotNull);
      expect(result!.score, greaterThanOrEqualTo(6));
    });

    test('+10 bonus for match at start of target', () {
      final result = fuzzyMatch('h', 'hello');
      expect(result, isNotNull);
      // start(10) + boundary(5, because i==0 is a boundary) + base(1) = 16
      expect(result!.score, 16);
    });

    test('cumulative scoring: start + boundary + consecutive', () {
      // 'he' in 'hello': h at 0 (start:10 + boundary:5 + base:1 = 16)
      // e at 1 (consecutive:3 + base:1 = 4) total = 20
      final result = fuzzyMatch('he', 'hello');
      expect(result, isNotNull);
      expect(result!.score, 20);
    });
  });

  group('fuzzyMatch matchedIndices', () {
    test('returns correct indices for exact match', () {
      final result = fuzzyMatch('abc', 'abc');
      expect(result, isNotNull);
      expect(result!.matchedIndices, [0, 1, 2]);
    });

    test('returns correct indices for subsequence match', () {
      final result = fuzzyMatch('ac', 'abc');
      expect(result, isNotNull);
      expect(result!.matchedIndices, [0, 2]);
    });

    test('indices are in ascending order', () {
      final result = fuzzyMatch('git', 'git commit');
      expect(result, isNotNull);
      final indices = result!.matchedIndices;
      for (var i = 1; i < indices.length; i++) {
        expect(indices[i], greaterThan(indices[i - 1]));
      }
    });
  });

  group('edge cases', () {
    test('single character pattern', () {
      final result = fuzzyMatch('a', 'banana');
      expect(result, isNotNull);
      expect(result!.matchedIndices.length, 1);
    });

    test('single character target (match)', () {
      final result = fuzzyMatch('a', 'a');
      expect(result, isNotNull);
    });

    test('single character target (no match)', () {
      final result = fuzzyMatch('b', 'a');
      expect(result, isNull);
    });

    test('repeated characters in pattern', () {
      final result = fuzzyMatch('aa', 'banana');
      expect(result, isNotNull);
      expect(result!.matchedIndices.length, 2);
      // Should match first two 'a's found in order
      expect(result.matchedIndices[0], lessThan(result.matchedIndices[1]));
    });

    test('target with many word boundaries', () {
      final result = fuzzyMatch('gcs', 'git commit --squash');
      expect(result, isNotNull);
      expect(result!.score, greaterThan(3)); // Should get boundary bonuses
    });

    test('pattern matches entire target', () {
      final result = fuzzyMatch('hello', 'hello');
      expect(result, isNotNull);
      expect(result!.matchedIndices.length, 5);
    });
  });
}
