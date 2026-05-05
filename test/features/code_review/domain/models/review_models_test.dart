import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/code_review/domain/models/review_models.dart';

void main() {
  group('ReviewSeverity enum', () {
    test('has 4 values', () {
      expect(ReviewSeverity.values.length, 4);
    });

    test('contains critical, warning, suggestion, praise', () {
      expect(ReviewSeverity.values, containsAll([
        ReviewSeverity.critical,
        ReviewSeverity.warning,
        ReviewSeverity.suggestion,
        ReviewSeverity.praise,
      ]));
    });
  });

  group('ReviewItem.fromMap', () {
    test('parses complete map', () {
      final item = ReviewItem.fromMap({
        'severity': 'critical',
        'file': 'lib/main.dart',
        'line_start': 10,
        'line_end': 15,
        'title': 'Memory leak',
        'message': 'Stream not closed',
      });
      expect(item.severity, ReviewSeverity.critical);
      expect(item.file, 'lib/main.dart');
      expect(item.lineStart, 10);
      expect(item.lineEnd, 15);
      expect(item.title, 'Memory leak');
      expect(item.message, 'Stream not closed');
    });

    test('maps "critical" to critical', () {
      final item = ReviewItem.fromMap({'severity': 'critical'});
      expect(item.severity, ReviewSeverity.critical);
    });

    test('maps "error" to critical', () {
      final item = ReviewItem.fromMap({'severity': 'error'});
      expect(item.severity, ReviewSeverity.critical);
    });

    test('maps "bug" to critical', () {
      final item = ReviewItem.fromMap({'severity': 'bug'});
      expect(item.severity, ReviewSeverity.critical);
    });

    test('maps "warning" to warning', () {
      final item = ReviewItem.fromMap({'severity': 'warning'});
      expect(item.severity, ReviewSeverity.warning);
    });

    test('maps "warn" to warning', () {
      final item = ReviewItem.fromMap({'severity': 'warn'});
      expect(item.severity, ReviewSeverity.warning);
    });

    test('maps "praise" to praise', () {
      final item = ReviewItem.fromMap({'severity': 'praise'});
      expect(item.severity, ReviewSeverity.praise);
    });

    test('maps "good" to praise', () {
      final item = ReviewItem.fromMap({'severity': 'good'});
      expect(item.severity, ReviewSeverity.praise);
    });

    test('maps "positive" to praise', () {
      final item = ReviewItem.fromMap({'severity': 'positive'});
      expect(item.severity, ReviewSeverity.praise);
    });

    test('maps unknown string to suggestion', () {
      final item = ReviewItem.fromMap({'severity': 'something_else'});
      expect(item.severity, ReviewSeverity.suggestion);
    });

    test('defaults severity to suggestion when null', () {
      final item = ReviewItem.fromMap({'severity': null});
      expect(item.severity, ReviewSeverity.suggestion);
    });

    test('case insensitive severity matching', () {
      final item = ReviewItem.fromMap({'severity': 'CRITICAL'});
      expect(item.severity, ReviewSeverity.critical);
    });

    test('handles null file as empty string', () {
      final item = ReviewItem.fromMap({'file': null});
      expect(item.file, '');
    });

    test('handles line_start as int', () {
      final item = ReviewItem.fromMap({'line_start': 5});
      expect(item.lineStart, 5);
    });

    test('handles line_start as string', () {
      final item = ReviewItem.fromMap({'line_start': '10'});
      expect(item.lineStart, 10);
    });

    test('handles line (alias for line_start)', () {
      final item = ReviewItem.fromMap({'line': 7});
      expect(item.lineStart, 7);
    });

    test('handles null line_start/line_end', () {
      final item = ReviewItem.fromMap({});
      expect(item.lineStart, isNull);
      expect(item.lineEnd, isNull);
    });

    test('defaults title to "Review item" when null', () {
      final item = ReviewItem.fromMap({'title': null});
      expect(item.title, 'Review item');
    });

    test('defaults message to empty string when null', () {
      final item = ReviewItem.fromMap({'message': null});
      expect(item.message, '');
    });
  });

  group('ReviewItem.severityLabel', () {
    test('returns "Critical" for critical', () {
      const item = ReviewItem(
        severity: ReviewSeverity.critical,
        file: '',
        title: '',
        message: '',
      );
      expect(item.severityLabel, 'Critical');
    });

    test('returns "Warning" for warning', () {
      const item = ReviewItem(
        severity: ReviewSeverity.warning,
        file: '',
        title: '',
        message: '',
      );
      expect(item.severityLabel, 'Warning');
    });

    test('returns "Suggestion" for suggestion', () {
      const item = ReviewItem(
        severity: ReviewSeverity.suggestion,
        file: '',
        title: '',
        message: '',
      );
      expect(item.severityLabel, 'Suggestion');
    });

    test('returns "Good" for praise', () {
      const item = ReviewItem(
        severity: ReviewSeverity.praise,
        file: '',
        title: '',
        message: '',
      );
      expect(item.severityLabel, 'Good');
    });
  });

  group('CodeReviewResult counters', () {
    final items = [
      const ReviewItem(severity: ReviewSeverity.critical, file: '', title: '', message: ''),
      const ReviewItem(severity: ReviewSeverity.critical, file: '', title: '', message: ''),
      const ReviewItem(severity: ReviewSeverity.warning, file: '', title: '', message: ''),
      const ReviewItem(severity: ReviewSeverity.suggestion, file: '', title: '', message: ''),
      const ReviewItem(severity: ReviewSeverity.suggestion, file: '', title: '', message: ''),
      const ReviewItem(severity: ReviewSeverity.suggestion, file: '', title: '', message: ''),
      const ReviewItem(severity: ReviewSeverity.praise, file: '', title: '', message: ''),
    ];

    test('criticalCount counts only critical items', () {
      final result = CodeReviewResult(summary: '', items: items, timestamp: DateTime.now());
      expect(result.criticalCount, 2);
    });

    test('warningCount counts only warning items', () {
      final result = CodeReviewResult(summary: '', items: items, timestamp: DateTime.now());
      expect(result.warningCount, 1);
    });

    test('suggestionCount counts only suggestion items', () {
      final result = CodeReviewResult(summary: '', items: items, timestamp: DateTime.now());
      expect(result.suggestionCount, 3);
    });

    test('praiseCount counts only praise items', () {
      final result = CodeReviewResult(summary: '', items: items, timestamp: DateTime.now());
      expect(result.praiseCount, 1);
    });

    test('all counters return 0 for empty items list', () {
      final result = CodeReviewResult(summary: '', items: const [], timestamp: DateTime.now());
      expect(result.criticalCount, 0);
      expect(result.warningCount, 0);
      expect(result.suggestionCount, 0);
      expect(result.praiseCount, 0);
    });
  });
}
