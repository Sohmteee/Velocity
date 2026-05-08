import 'package:velocity/features/tests/domain/models/test_event.dart';
import 'package:velocity/features/tests/domain/parsers/test_output_parser.dart';

/// Light-weight Jest / Vitest console parser. v1 captures one
/// [ParsedResult] per file (status + filename) — full per-test detail
/// requires `--json` output which we don't pipe through yet.
///
/// Recognises lines like:
///
///     PASS  src/foo.test.ts
///     FAIL  src/bar.test.ts (3.4 s)
///     ✓ adds two numbers (5 ms)         ← per-test pass (rare in default UI)
///     × handles edge case (12 ms)       ← per-test fail
class JestParser extends TestOutputParser {
  @override
  String get framework => 'node';

  static final _filePattern = RegExp(
    r'^\s*(PASS|FAIL|SKIP)\s+(.+?)(?:\s+\([^)]+\))?\s*$',
  );

  @override
  List<ParsedResult> feed(String line) {
    final clean = TestOutputParser.stripAnsi(line);
    final m = _filePattern.firstMatch(clean);
    if (m == null) return const [];

    final tag = m.group(1)!;
    final file = (m.group(2) ?? '').trim();
    if (file.isEmpty) return const [];

    final status = switch (tag) {
      'PASS' => TestStatus.passed,
      'FAIL' => TestStatus.failed,
      _ => TestStatus.skipped,
    };
    return [ParsedResult(name: file, status: status)];
  }
}
