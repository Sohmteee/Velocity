import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/features/ci_cd/domain/models/workflow_run.dart';

/// Fetches the latest GitHub Actions workflow runs for a project path.
///
/// Depends on [repoOwnerUsernameProvider] and [repoNameProvider] to resolve
/// the GitHub owner/repo from the local git remote URL.
final workflowRunsProvider =
    FutureProvider.family<List<WorkflowRun>, String>((ref, path) async {
  final owner = await ref.watch(repoOwnerUsernameProvider(path).future);
  final repoName = await ref.watch(repoNameProvider(path).future);

  if (owner == null || repoName == null) return [];

  final apiService = ref.watch(gitHubApiServiceProvider);
  return apiService.getWorkflowRuns(owner, repoName);
});
