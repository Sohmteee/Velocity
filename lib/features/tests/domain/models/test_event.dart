/// Stream events emitted by the test runner. The UI subscribes per run.
sealed class TestEvent {
  const TestEvent();
}

/// One stdout line (already stripped of trailing newline + ANSI codes).
class StdoutLine extends TestEvent {
  final String text;
  const StdoutLine(this.text);
}

class StderrLine extends TestEvent {
  final String text;
  const StderrLine(this.text);
}

/// A parsed per-test result, emitted by framework-specific output parsers.
/// Streams continue producing [StdoutLine] alongside [ParsedResult]s — the
/// UI can show either view depending on the user's preference.
class ParsedResult extends TestEvent {
  final String name;
  final TestStatus status;

  /// Optional duration in milliseconds.
  final int? durationMs;

  /// Optional captured stdout/stderr region for this test (e.g. failure
  /// output). Shown when expanded in the parsed view.
  final String? output;

  const ParsedResult({
    required this.name,
    required this.status,
    this.durationMs,
    this.output,
  });
}

enum TestStatus { passed, failed, skipped, running }

/// Process exited. [exitCode] non-zero generally means failure but the
/// final pass/fail count from the parser is the source of truth.
class Done extends TestEvent {
  final int exitCode;
  const Done(this.exitCode);
}
