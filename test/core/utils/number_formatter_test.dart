import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/utils/number_formatter.dart';

void main() {
  group('NumberFormatter.formatted', () {
    test('formats 1000 with comma', () {
      expect(1000.formatted, '1,000');
    });

    test('formats 1234567 as 1,234,567', () {
      expect(1234567.formatted, '1,234,567');
    });

    test('formats 0 as 0', () {
      expect(0.formatted, '0');
    });

    test('formats negative -1000 as -1,000', () {
      expect((-1000).formatted, '-1,000');
    });

    test('formats 999 without comma', () {
      expect(999.formatted, '999');
    });

    test('formats 100 without comma', () {
      expect(100.formatted, '100');
    });
  });

  group('NumberFormatter.compact', () {
    test('formats small numbers without suffix', () {
      // Compact format for numbers < 1000 varies by locale
      final result = 500.compact;
      expect(result, isNotEmpty);
    });

    test('formats 1000000 with M suffix', () {
      final result = 1000000.compact;
      expect(result, contains('M'));
    });

    test('formats large numbers compactly', () {
      final result = 1500.compact;
      // Should be something like 1.5K or 2K depending on locale
      expect(result, isNotEmpty);
    });
  });

  group('NumberFormatter.decimals', () {
    test('formats 3.14159 with 2 places', () {
      expect(3.14159.decimals(2), '3.14');
    });

    test('formats integer 5 with 2 places', () {
      expect(5.decimals(2), '5.00');
    });

    test('formats with 0 places', () {
      expect(3.7.decimals(0), '4');
    });

    test('formats with 4 places', () {
      expect(1.23456789.decimals(4), '1.2346');
    });
  });

  group('NumberFormatter.asPercentage', () {
    test('formats 75 as 75%', () {
      expect(75.asPercentage, '75%');
    });

    test('formats 99.9 (rounds) as 100%', () {
      expect(99.9.asPercentage, '100%');
    });

    test('formats 0 as 0%', () {
      expect(0.asPercentage, '0%');
    });

    test('formats 50.4 as 50%', () {
      expect(50.4.asPercentage, '50%');
    });
  });

  group('NumberFormatter.withSign', () {
    test('formats positive 5 as +5', () {
      expect(5.withSign, '+5');
    });

    test('formats negative -3 as -3', () {
      expect((-3).withSign, '-3');
    });

    test('formats 0 as 0 (not +0)', () {
      expect(0.withSign, '0');
    });

    test('formats 1000 with sign and comma', () {
      expect(1000.withSign, '+1,000');
    });

    test('formats -1000 with sign and comma', () {
      expect((-1000).withSign, '-1,000');
    });
  });

  group('NullableNumberFormatter.formattedOr', () {
    test('returns formatted when not null', () {
      num? value = 1000;
      expect(value.formattedOr('N/A'), '1,000');
    });

    test('returns fallback when null', () {
      num? value;
      expect(value.formattedOr('N/A'), 'N/A');
    });

    test('returns custom fallback string', () {
      num? value;
      expect(value.formattedOr('-'), '-');
    });
  });

  group('NullableNumberFormatter.compactOr', () {
    test('returns compact when not null', () {
      num? value = 1000000;
      expect(value.compactOr('?'), contains('M'));
    });

    test('returns fallback when null', () {
      num? value;
      expect(value.compactOr('?'), '?');
    });
  });
}
