import 'package:velocity/features/settings/domain/models/settings_model.dart';

/// Exception thrown when API quota is exceeded
class QuotaExceededException implements Exception {
  final String message;
  QuotaExceededException([
    this.message =
        "Oops! We've hit the API limit. Please wait a moment or check your subscription settings.",
  ]);

  @override
  String toString() => message;
}
/// Exception thrown when network request times out
class AiNetworkTimeoutException implements Exception {
  final String message;
  AiNetworkTimeoutException([
    this.message =
        'The AI service is taking a bit longer than usual. Please check your connection and try again.',
  ]);

  @override
  String toString() => message;
}


abstract class AiService {
  Future<String> generateCommitMessage(
    String apiKey,
    String diff, {
    int truncationLimit = 5000,
    CommitStyle style = CommitStyle.standard,
    String? customPrompt,
  });

  /// Resolve a merge-conflicted file. Receives the full file content with
  /// `<<<<<<<` / `=======` / `>>>>>>>` markers and the file's path (for
  /// language hints). Should return ONLY the resolved file content — no
  /// markdown fences, no commentary, no leading explanation.
  ///
  /// Implementations should throw [QuotaExceededException] /
  /// [AiNetworkTimeoutException] for known transient failures so the UI
  /// can show the right copy.
  Future<String> resolveConflict(
    String apiKey,
    String filePath,
    String conflictedContent,
  );
}
