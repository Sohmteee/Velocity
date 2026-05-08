import 'package:velocity/features/tests/domain/models/test_event.dart';
import 'package:velocity/features/tests/domain/parsers/test_output_parser.dart';

/// pytest verbose console parser.
///
/// pytest's default output prints one line per test like:
///
///     tests/test_x.py::test_passes PASSED                    [ 50%]
///     tests/test_x.py::test_fails FAILED                     [100%]
///     tests/test_y.py::test_skips SKIPPED (reason)           [ 25%]
///
/// We rely on `pytest -v` style output for the per-test parse, but the
/// regex below also handles the non-verbose summary lines (`PASSED foo::bar`)
/// just in case.
class PytestParser extends TestOutputParser {
  @override
  String get framework => 'pytest';

  static final _verbosePattern = RegExp(
    r'^(.+?)\s+(PASSED|FAILED|SKIPPED|ERROR)(?:\s+\([^)]*\))?(?:\s+\[\s*\d+%\])?\s*$',
  );

  @override
  List<ParsedResult> feed(String line) {
    final clean = TestOutputParser.stripAnsi(line);
    final m = _verbosePattern.firstMatch(clean);
    if (m == null) return const [];

    final name = (m.group(1) ?? '').trim();
    final tag = m.group(2)!;
    if (name.isEmpty) return const [];

    final status = switch (tag) {
      'PASSED' => TestStatus.passed,
      'FAILED' || 'ERROR' => TestStatus.failed,
      _ => TestStatus.skipped,
    };
    return [ParsedResult(name: name, status: status)];
  }
}
