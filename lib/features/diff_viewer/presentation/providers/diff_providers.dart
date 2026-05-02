import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/features/diff_viewer/domain/models/diff_line.dart';
import 'package:velocity/features/diff_viewer/domain/utils/diff_parser.dart';

/// Parameter for requesting a file diff.
typedef FileDiffParams = ({String repoPath, String filePath, bool staged});

/// Provider that fetches and parses a file diff.
final fileDiffProvider =
    FutureProvider.family<FileDiff, FileDiffParams>((ref, params) async {
  final gitService = ref.watch(gitServiceProvider);
  final rawDiff = await gitService.getFileDiff(
    params.repoPath,
    params.filePath,
    staged: params.staged,
  );

  return DiffParser.parse(rawDiff, params.filePath);
});
