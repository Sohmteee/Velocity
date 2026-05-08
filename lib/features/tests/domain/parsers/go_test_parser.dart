import 'package:velocity/features/tests/domain/models/test_event.dart';
import 'package:velocity/features/tests/domain/parsers/test_output_parser.dart';

/// `go test` console parser.
///
/// Recognises:
///
///     --- PASS: TestFoo (0.00s)
///     --- FAIL: TestBar (0.00s)
///     --- SKIP: TestBaz (0.00s)
///
/// `go test -json` would give richer info; deferred to v2.
class GoTestParser extends TestOutputParser {
  @override
  String get framework => 'go';

  static final _pattern = RegExp(
    r'^\s*---\s+(PASS|FAIL|SKIP):\s+(\S+)(?:\s+\(([^)]+)\))?\s*$',
  );

  @override
  List<ParsedResult> feed(String line) {
    final clean = TestOutputParser.stripAnsi(line);
    final m = _pattern.firstMatch(clean);
    if (m == null) return const [];

    final tag = m.group(1)!;
    final name = (m.group(2) ?? '').trim();
    if (name.isEmpty) return const [];

    final status = switch (tag) {
      'PASS' => TestStatus.passed,
      'FAIL' => TestStatus.failed,
      _ => TestStatus.skipped,
    };

    int? durationMs;
    final raw = m.group(3);
    if (raw != null) {
      // raw looks like "0.04s" or "1.23ms"
      final secs = RegExp(r'^([\d.]+)s$').firstMatch(raw);
      final millis = RegExp(r'^([\d.]+)ms$').firstMatch(raw);
      if (secs != null) {
        durationMs = ((double.tryParse(secs.group(1)!) ?? 0) * 1000).round();
      } else if (millis != null) {
        durationMs = (double.tryParse(millis.group(1)!) ?? 0).round();
      }
    }

    return [
      ParsedResult(
        name: name,
        status: status,
        durationMs: durationMs,
      ),
    ];
  }
}
