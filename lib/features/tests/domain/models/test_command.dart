/// A command Velocity can run as a test suite. Discovered by
/// `TestCommandDetector` from manifest files in the repo root.
class TestCommand {
  /// Short id, e.g. `flutter`, `npm`, `pytest`. Matches the parser key.
  final String framework;

  /// Display label for the run button — e.g. "Flutter test".
  final String displayName;

  /// Executable to spawn (without args). Looked up on PATH.
  final String executable;

  /// Arguments passed to [executable].
  final List<String> args;

  /// Working directory for the spawn. Always the repo root in v1.
  final String workingDirectory;

  const TestCommand({
    required this.framework,
    required this.displayName,
    required this.executable,
    required this.args,
    required this.workingDirectory,
  });

  /// Human-readable command line (for the UI's run-card subtitle).
  String get displayCommand =>
      args.isEmpty ? executable : '$executable ${args.join(' ')}';

  TestCommand copyWith({
    String? framework,
    String? displayName,
    String? executable,
    List<String>? args,
    String? workingDirectory,
  }) =>
      TestCommand(
        framework: framework ?? this.framework,
        displayName: displayName ?? this.displayName,
        executable: executable ?? this.executable,
        args: args ?? this.args,
        workingDirectory: workingDirectory ?? this.workingDirectory,
      );
}
