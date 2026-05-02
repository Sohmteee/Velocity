import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/features/pull_requests/domain/models/pull_request_model.dart';

/// Which PR filter tab is selected.
final prFilterProvider = StateProvider<String>((ref) => 'open');

/// Fetches pull requests for a project path, filtered by the current tab.
final pullRequestsProvider =
    FutureProvider.family<List<PullRequestModel>, String>((ref, path) async {
  final owner = await ref.watch(repoOwnerUsernameProvider(path).future);
  final repoName = await ref.watch(repoNameProvider(path).future);
  final filter = ref.watch(prFilterProvider);

  if (owner == null || repoName == null) return [];

  final apiService = ref.watch(gitHubApiServiceProvider);
  return apiService.getPullRequests(owner, repoName, state: filter);
});
