import 'package:velocity/features/tests/domain/models/test_command.dart';
import 'package:velocity/features/tests/domain/models/test_event.dart';

/// Lifecycle states for a test run.
enum TestRunStatus { running, passed, failed, cancelled }

/// One in-flight or completed test invocation. The runner service owns
/// the underlying process; this snapshot is what the UI watches.
class TestRun {
  final String id;
  final String repoPath;
  final TestCommand command;
  final TestRunStatus status;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int? exitCode;

  /// Captured stdout/stderr lines, in arrival order. Bounded — old lines
  /// are dropped past `maxBufferedLines` to keep memory usage sane on
  /// chatty test suites.
  final List<TestEvent> events;

  /// Per-test parsed results (when a parser is available for this framework).
  final List<ParsedResult> parsedResults;

  const TestRun({
    required this.id,
    required this.repoPath,
    required this.command,
    required this.status,
    required this.startedAt,
    this.endedAt,
    this.exitCode,
    this.events = const [],
    this.parsedResults = const [],
  });

  Duration get duration => (endedAt ?? DateTime.now()).difference(startedAt);

  int get passedCount =>
      parsedResults.where((r) => r.status == TestStatus.passed).length;
  int get failedCount =>
      parsedResults.where((r) => r.status == TestStatus.failed).length;
  int get skippedCount =>
      parsedResults.where((r) => r.status == TestStatus.skipped).length;

  TestRun copyWith({
    TestRunStatus? status,
    DateTime? endedAt,
    int? exitCode,
    List<TestEvent>? events,
    List<ParsedResult>? parsedResults,
  }) =>
      TestRun(
        id: id,
        repoPath: repoPath,
        command: command,
        status: status ?? this.status,
        startedAt: startedAt,
        endedAt: endedAt ?? this.endedAt,
        exitCode: exitCode ?? this.exitCode,
        events: events ?? this.events,
        parsedResults: parsedResults ?? this.parsedResults,
      );
}
