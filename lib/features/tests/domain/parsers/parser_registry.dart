import 'package:velocity/features/tests/domain/parsers/flutter_test_parser.dart';
import 'package:velocity/features/tests/domain/parsers/go_test_parser.dart';
import 'package:velocity/features/tests/domain/parsers/jest_parser.dart';
import 'package:velocity/features/tests/domain/parsers/pytest_parser.dart';
import 'package:velocity/features/tests/domain/parsers/test_output_parser.dart';

/// Returns a fresh parser instance for the given framework id, or null
/// when we don't have one — in which case the runner falls back to the
/// stream-only view.
TestOutputParser? parserForFramework(String framework) {
  switch (framework) {
    case 'flutter':
    case 'dart':
      // Flutter and pure-Dart `dart test` use the same line format, so the
      // Flutter parser handles both.
      return FlutterTestParser();
    case 'node':
      return JestParser();
    case 'pytest':
      return PytestParser();
    case 'go':
      return GoTestParser();
    default:
      return null;
  }
}
