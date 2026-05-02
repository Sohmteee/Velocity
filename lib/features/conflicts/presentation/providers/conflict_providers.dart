import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/features/conflicts/domain/models/conflict_models.dart';

/// Provider that checks for conflicted files in a project.
final conflictedFilesProvider =
    FutureProvider.family<List<String>, String>((ref, path) async {
  final gitService = ref.watch(gitServiceProvider);
  return gitService.getConflictedFiles(path);
});

/// Provider that loads and parses a single conflicted file.
///
/// The parameter is `repoPath|||filePath` (joined with |||).
final conflictFileProvider =
    FutureProvider.family<ConflictFile, String>((ref, key) async {
  final parts = key.split('|||');
  final repoPath = parts[0];
  final filePath = parts[1];

  final gitService = ref.watch(gitServiceProvider);
  final content = await gitService.readConflictedFile(repoPath, filePath);
  return ConflictFile.parse(filePath, content);
});
