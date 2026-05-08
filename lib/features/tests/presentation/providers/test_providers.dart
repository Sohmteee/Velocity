import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:velocity/features/tests/data/test_runner_service.dart';
import 'package:velocity/features/tests/domain/models/test_command.dart';
import 'package:velocity/features/tests/domain/models/test_run.dart';
import 'package:velocity/features/tests/domain/utils/test_command_detector.dart';

/// Singleton runner service. Lifetime = app session.
final testRunnerServiceProvider = Provider<TestRunnerService>((ref) {
  final svc = TestRunnerService();
  ref.onDispose(svc.dispose);
  return svc;
});

/// Lazy detection of test commands for [repoPath]. Runs once and caches.
/// Invalidate to re-detect (e.g., after `package.json` changes).
final detectedTestCommandsProvider =
    FutureProvider.family<List<TestCommand>, String>((ref, repoPath) async {
  ref.keepAlive();
  return TestCommandDetector().detect(repoPath);
});

/// Active run ids for [repoPath]. Maintained by the test runner screen
/// (`start` adds, tab close removes via `clear`).
final activeTestRunsProvider =
    StateNotifierProvider.family<_ActiveRunsNotifier, List<String>, String>(
  (ref, repoPath) => _ActiveRunsNotifier(repoPath),
);

class _ActiveRunsNotifier extends StateNotifier<List<String>> {
  // ignore: unused_field
  final String _repoPath;
  _ActiveRunsNotifier(this._repoPath) : super(const []);

  void add(String runId) => state = [...state, runId];
  void remove(String runId) => state = state.where((r) => r != runId).toList();
}

/// Reactive view of a single run. Subscribes to the runner service's
/// updates stream so the UI rebuilds whenever events / status / parsed
/// results change.
final testRunProvider =
    StreamProvider.family<TestRun?, String>((ref, runId) async* {
  final svc = ref.watch(testRunnerServiceProvider);
  yield svc.get(runId);
  await for (final updatedId in svc.updates) {
    if (updatedId == runId) yield svc.get(runId);
  }
});
