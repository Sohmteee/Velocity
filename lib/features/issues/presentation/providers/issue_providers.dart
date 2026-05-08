import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/features/issues/domain/models/issue_model.dart';

/// Which issue filter tab is selected (mirrors `prFilterProvider`).
final issueFilterProvider = StateProvider<String>((ref) => 'open');

/// Fetches issues for a project path, filtered by [issueFilterProvider].
final issuesProvider =
    FutureProvider.family<List<IssueModel>, String>((ref, path) async {
  final owner = await ref.watch(repoOwnerUsernameProvider(path).future);
  final repoName = await ref.watch(repoNameProvider(path).future);
  final filter = ref.watch(issueFilterProvider);

  if (owner == null || repoName == null) return [];

  final apiService = ref.watch(gitHubApiServiceProvider);
  return apiService.getIssues(owner, repoName, state: filter);
});
