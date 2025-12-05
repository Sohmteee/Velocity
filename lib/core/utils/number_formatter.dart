import 'package:intl/intl.dart';

/// Extension on [num] to provide convenient number formatting methods.
extension NumberFormatter on num {
  /// Formats the number with thousand separators (e.g., 1,234,567).
  String get formatted {
    return NumberFormat('#,###').format(this);
  }

  /// Formats the number in a compact way (e.g., 1.2K, 3.4M).
  String get compact {
    return NumberFormat.compact().format(this);
  }

  /// Formats the number with a specific number of decimal places.
  String decimals(int places) {
    return toStringAsFixed(places);
  }

  /// Formats the number as a percentage (e.g., 75%).
  String get asPercentage {
    return '${toStringAsFixed(0)}%';
  }

  /// Formats the number with a plus sign for positive numbers (e.g., +5, -3).
  String get withSign {
    if (this > 0) return '+$formatted';
    return formatted;
  }
}

/// Extension on nullable [num] to provide safe formatting.
extension NullableNumberFormatter on num? {
  /// Formats the number with thousand separators, or returns fallback if null.
  String formattedOr(String fallback) {
    if (this == null) return fallback;
    return this!.formatted;
  }

  /// Formats the number in a compact way, or returns fallback if null.
  String compactOr(String fallback) {
    if (this == null) return fallback;
    return this!.compact;
  }
}
