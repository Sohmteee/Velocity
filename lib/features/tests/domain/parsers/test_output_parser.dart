import 'package:velocity/features/tests/domain/models/test_event.dart';

/// Stateful per-line parser that converts test-runner stdout into
/// [ParsedResult]s. Implementations hold whatever state they need across
/// lines (buffered failure context, current-test name, etc.).
///
/// Each call to [feed] returns 0..N parsed results extracted from this one
/// line. The runner pipes every line through here; non-matching lines just
/// produce an empty list.
abstract class TestOutputParser {
  /// Framework id this parser handles (matches `TestCommand.framework`).
  String get framework;

  /// Process one stdout/stderr line. Returns parsed results (usually 0 or 1).
  List<ParsedResult> feed(String line);

  /// Called on Done — gives the parser a chance to emit any remaining
  /// buffered results (e.g. a failure block whose output was still being
  /// captured).
  List<ParsedResult> flush() => const [];

  /// Strip ANSI color codes that some runners emit. Cheap regex — fine to
  /// run on every line. Subclasses use this on incoming lines.
  static final _ansiPattern = RegExp(r'\x1B\[[0-9;]*[mK]');
  static String stripAnsi(String s) => s.replaceAll(_ansiPattern, '');
}
