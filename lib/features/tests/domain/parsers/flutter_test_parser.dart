import 'package:velocity/features/tests/domain/models/test_event.dart';
import 'package:velocity/features/tests/domain/parsers/test_output_parser.dart';

/// Parses `flutter test` and `dart test` console output (no JSON flag).
///
/// Recognises the human format Flutter prints:
///
///     00:01 +5: Test name        ← passed (count rises)
///     00:01 +5 -1: Test name     ← failed
///     00:01 +5 ~2: Test name     ← skipped
///     00:01 +5 -1: Some test [E] ← failure marker (terminal)
///
/// Also handles `dart test`, which uses the same prefix scheme.
///
/// Strategy: track running totals (passed/failed/skipped) and emit a
/// [ParsedResult] each time a counter increases. The trailing "Test name"
/// captures what just happened.
class FlutterTestParser extends TestOutputParser {
  @override
  String get framework => 'flutter';

  static final _counterPattern = RegExp(
    r'^\d{2}:\d{2}\s+\+(\d+)(?:\s+~(\d+))?(?:\s+-(\d+))?:\s+(.+?)$',
  );

  int _passed = 0;
  int _skipped = 0;
  int _failed = 0;

  @override
  List<ParsedResult> feed(String line) {
    final clean = TestOutputParser.stripAnsi(line);
    final m = _counterPattern.firstMatch(clean);
    if (m == null) return const [];

    final passed = int.tryParse(m.group(1) ?? '0') ?? 0;
    final skipped = int.tryParse(m.group(2) ?? '0') ?? 0;
    final failed = int.tryParse(m.group(3) ?? '0') ?? 0;
    final name = (m.group(4) ?? '').trim();
    if (name.isEmpty) return const [];

    // Decide which counter just changed. A given line generally bumps one.
    final out = <ParsedResult>[];
    if (failed > _failed) {
      _failed = failed;
      out.add(ParsedResult(name: name, status: TestStatus.failed));
    } else if (skipped > _skipped) {
      _skipped = skipped;
      out.add(ParsedResult(name: name, status: TestStatus.skipped));
    } else if (passed > _passed) {
      _passed = passed;
      out.add(ParsedResult(name: name, status: TestStatus.passed));
    }
    return out;
  }
}
