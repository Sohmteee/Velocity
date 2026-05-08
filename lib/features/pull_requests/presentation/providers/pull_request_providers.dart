import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/features/pull_requests/domain/models/pr_comment_model.dart';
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

/// Tuple-style key for per-PR comment fetches.
class PrCommentsKey {
  final String path;
  final int number;
  const PrCommentsKey(this.path, this.number);

  @override
  bool operator ==(Object other) =>
      other is PrCommentsKey && other.path == path && other.number == number;

  @override
  int get hashCode => Object.hash(path, number);
}

/// Bundle of conversation + inline review comments for a PR.
class PrCommentsBundle {
  final List<PrIssueComment> conversation;
  final List<PrReviewComment> review;
  const PrCommentsBundle(this.conversation, this.review);
}

/// Fetches both the conversation comments and the inline review comments for
/// a PR in parallel. Returned as a single bundle so the UI can render them
/// together once both arrive.
final prCommentsProvider =
    FutureProvider.family<PrCommentsBundle, PrCommentsKey>((ref, key) async {
  final owner = await ref.watch(repoOwnerUsernameProvider(key.path).future);
  final repoName = await ref.watch(repoNameProvider(key.path).future);

  if (owner == null || repoName == null) {
    return const PrCommentsBundle([], []);
  }

  final api = ref.watch(gitHubApiServiceProvider);
  final results = await Future.wait([
    api.getIssueComments(owner, repoName, key.number),
    api.getReviewComments(owner, repoName, key.number),
  ]);
  return PrCommentsBundle(
    results[0] as List<PrIssueComment>,
    results[1] as List<PrReviewComment>,
  );
});
