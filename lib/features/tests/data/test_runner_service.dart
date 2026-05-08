import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:velocity/features/tests/domain/models/test_command.dart';
import 'package:velocity/features/tests/domain/models/test_event.dart';
import 'package:velocity/features/tests/domain/models/test_run.dart';
import 'package:velocity/features/tests/domain/parsers/parser_registry.dart';
import 'package:velocity/features/tests/domain/parsers/test_output_parser.dart';

/// Spawns and supervises test processes. One service instance lives in a
/// Riverpod provider; each call to [start] returns a run id the UI watches.
///
/// Concurrent runs are first-class — the UI keeps multiple runs in tabs and
/// each has its own process + event stream.
class TestRunnerService {
  /// Bounded log buffer per run so a chatty test suite doesn't OOM us.
  static const int _maxBufferedLines = 5000;

  final Map<String, _RunHandle> _handles = {};
  final StreamController<String> _runUpdates =
      StreamController<String>.broadcast();

  /// Emits run ids whenever a run's state changes (events appended,
  /// status flipped). Notifier providers listen and rebuild.
  Stream<String> get updates => _runUpdates.stream;

  /// Snapshots of all known runs.
  Map<String, TestRun> snapshot() => {
        for (final entry in _handles.entries) entry.key: entry.value.run,
      };

  TestRun? get(String runId) => _handles[runId]?.run;

  /// Spawn [cmd] and start streaming. Returns the new run's id.
  String start(TestCommand cmd) {
    final id = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final initial = TestRun(
      id: id,
      repoPath: cmd.workingDirectory,
      command: cmd,
      status: TestRunStatus.running,
      startedAt: DateTime.now(),
    );

    final handle = _RunHandle(initial);
    _handles[id] = handle;

    Process.start(
      cmd.executable,
      cmd.args,
      workingDirectory: cmd.workingDirectory,
      runInShell: Platform.isWindows, // npm.cmd / pnpm.cmd / etc.
    ).then((process) {
      handle.process = process;

      final parser = parserForFramework(cmd.framework);
      _attachStream(handle, process.stdout, isStderr: false, parser: parser);
      _attachStream(handle, process.stderr, isStderr: true, parser: parser);

      process.exitCode.then((code) {
        // Drain any final parsed results the parser was buffering.
        if (parser != null) {
          final tail = parser.flush();
          if (tail.isNotEmpty) {
            handle.appendParsed(tail);
          }
        }
        handle.finish(code);
        _runUpdates.add(id);
      });
    }).catchError((Object e, StackTrace _) {
      developer.log('TestRunnerService: spawn failed: $e');
      // The executable wasn't on PATH or the cwd was bad — surface to the UI
      // as a stderr line + non-zero exit.
      handle.appendEvent(StderrLine('Couldn\'t start ${cmd.executable}: $e'));
      handle.finish(127); // Convention: 127 = command not found
      _runUpdates.add(id);
    });

    return id;
  }

  /// Stops a running test. The process exit code listener flips status to
  /// `cancelled` if the kill happens while running.
  void cancel(String runId) {
    final handle = _handles[runId];
    if (handle == null) return;
    handle.cancelRequested = true;
    handle.process?.kill();
  }

  /// Removes a run from the map. Caller is expected to have stopped it
  /// already (or it's already finished).
  void clear(String runId) {
    _handles.remove(runId);
    _runUpdates.add(runId);
  }

  /// Removes every finished run, leaving in-flight ones alone.
  void clearFinished() {
    final finishedIds = _handles.entries
        .where((e) => e.value.run.status != TestRunStatus.running)
        .map((e) => e.key)
        .toList();
    for (final id in finishedIds) {
      _handles.remove(id);
      _runUpdates.add(id);
    }
  }

  void _attachStream(
    _RunHandle handle,
    Stream<List<int>> stream,
    {
    required bool isStderr,
    TestOutputParser? parser,
  }) {
    stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
      handle.appendEvent(
        isStderr ? StderrLine(line) : StdoutLine(line),
      );
      if (parser != null) {
        final parsed = parser.feed(line);
        if (parsed.isNotEmpty) {
          handle.appendParsed(parsed);
        }
      }
      _runUpdates.add(handle.run.id);
    }, onDone: () {
      _runUpdates.add(handle.run.id);
    }, onError: (Object e) {
      handle.appendEvent(StderrLine(e.toString()));
      _runUpdates.add(handle.run.id);
    });
  }

  void dispose() {
    for (final h in _handles.values) {
      h.process?.kill();
    }
    _handles.clear();
    _runUpdates.close();
  }
}

class _RunHandle {
  TestRun run;
  Process? process;
  bool cancelRequested = false;

  _RunHandle(this.run);

  void appendEvent(TestEvent event) {
    final events = List<TestEvent>.from(run.events);
    events.add(event);
    if (events.length > TestRunnerService._maxBufferedLines) {
      events.removeRange(
        0,
        events.length - TestRunnerService._maxBufferedLines,
      );
    }
    run = run.copyWith(events: events);
  }

  void appendParsed(List<ParsedResult> parsed) {
    final results = List<ParsedResult>.from(run.parsedResults)..addAll(parsed);
    run = run.copyWith(parsedResults: results);
  }

  void finish(int exitCode) {
    final events = List<TestEvent>.from(run.events)..add(Done(exitCode));
    final status = cancelRequested
        ? TestRunStatus.cancelled
        : (exitCode == 0 ? TestRunStatus.passed : TestRunStatus.failed);
    run = run.copyWith(
      events: events,
      status: status,
      exitCode: exitCode,
      endedAt: DateTime.now(),
    );
  }
}
