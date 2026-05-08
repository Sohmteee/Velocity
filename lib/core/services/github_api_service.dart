import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/features/ci_cd/domain/models/workflow_run.dart';
import 'package:velocity/features/dashboard/domain/models/github_repo.dart';
import 'package:velocity/features/issues/domain/models/issue_model.dart';
import 'package:velocity/features/pull_requests/domain/models/pr_comment_model.dart';
import 'package:velocity/features/pull_requests/domain/models/pull_request_model.dart';

final gitHubApiServiceProvider = Provider<GitHubApiService>((ref) {
  final authService = ref.watch(gitHubAuthServiceProvider);
  return GitHubApiService(authService);
});

class GitHubApiService {
  final GitHubAuthService _authService;

  GitHubApiService(this._authService);

  Map<String, String> _authHeaders(String token) => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github.v3+json',
      };

  Future<Map<String, dynamic>?> getUserProfile() async {
    final token = await _authService.getAccessToken();
    if (token == null) return null;

    final response = await http.get(
      Uri.https('api.github.com', '/user'),
      headers: _authHeaders(token),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      developer.log('GitHubApiService: Failed to get user profile. Status: ${response.statusCode}, Body: ${response.body}');
    }
    return null;
  }

  /// Fetches all user-accessible repositories across every page.
  ///
  /// [perPage] controls how many repos are fetched per HTTP request (max 100).
  /// Pagination continues until a page returns fewer items than [perPage].
  Future<List<GitHubRepo>> getRepositories({int perPage = 100}) async {
    final token = await _authService.getAccessToken();
    if (token == null) return [];

    final allRepos = <GitHubRepo>[];
    int page = 1;

    while (true) {
      final response = await http.get(
        Uri.https('api.github.com', '/user/repos', {
          'page': page.toString(),
          'per_page': perPage.toString(),
          'sort': 'updated',
          'affiliation': 'owner,collaborator,organization_member',
        }),
        headers: _authHeaders(token),
      );

      if (response.statusCode != 200) break;

      final List<dynamic> data = jsonDecode(response.body);
      allRepos.addAll(data.map((json) => GitHubRepo.fromJson(json)));

      if (data.length < perPage) break; // last page
      page++;
    }

    return allRepos;
  }

  /// Builds a mapping from git author name/email → GitHub login by fetching
  /// recent commits from the GitHub API.
  ///
  /// Each commit response contains both the git identity (name, email) and the
  /// GitHub user (login). One API call gives us mappings for all recent authors.
  ///
  /// Works without auth for public repos (rate-limited to 60 req/hr).
  /// With auth, rate limit is 5000 req/hr and private repos are accessible.
  Future<Map<String, String>> getAuthorLoginMap(
    String owner,
    String repo,
  ) async {
    final token = await _authService.getAccessToken();

    final headers = token != null
        ? _authHeaders(token)
        : <String, String>{'Accept': 'application/vnd.github.v3+json'};

    final Map<String, String> mapping = {};

    try {
      final response = await http.get(
        Uri.https('api.github.com', '/repos/$owner/$repo/commits', {
          'per_page': '100',
        }),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        for (final commit in data) {
          // commit.author is the GitHub user (may be null for non-GitHub users)
          final ghAuthor = commit['author'];
          if (ghAuthor == null) continue;
          final login = ghAuthor['login'] as String?;
          if (login == null || login.isEmpty) continue;

          // commit.commit.author has the git identity (name + email)
          final gitAuthor = commit['commit']?['author'];
          if (gitAuthor == null) continue;

          final name = gitAuthor['name'] as String?;
          final email = gitAuthor['email'] as String?;

          if (name != null && name.isNotEmpty) {
            mapping[name] = login;
          }
          if (email != null && email.isNotEmpty) {
            mapping[email] = login;
          }
        }
      }
    } catch (_) {
      // Silently fail — caller will fall back to git data
    }

    return mapping;
  }

  /// Fetches recent GitHub Actions workflow runs for a repository.
  ///
  /// Returns up to [perPage] runs (default 20). Works without auth for
  /// public repos but needs a token for private repos.
  Future<List<WorkflowRun>> getWorkflowRuns(
    String owner,
    String repo, {
    int perPage = 20,
  }) async {
    final token = await _authService.getAccessToken();

    final headers = token != null
        ? _authHeaders(token)
        : <String, String>{'Accept': 'application/vnd.github.v3+json'};

    try {
      final response = await http.get(
        Uri.https('api.github.com', '/repos/$owner/$repo/actions/runs', {
          'per_page': perPage.toString(),
        }),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final runs = data['workflow_runs'] as List<dynamic>? ?? [];
        return runs
            .map((r) => WorkflowRun.fromJson(r as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Silently fail — caller shows empty state
    }

    return [];
  }

  /// Fetches pull requests for a repository.
  ///
  /// [state] can be 'open', 'closed', or 'all' (default 'all').
  /// Returns up to [perPage] PRs (default 30).
  Future<List<PullRequestModel>> getPullRequests(
    String owner,
    String repo, {
    String state = 'all',
    int perPage = 30,
  }) async {
    final token = await _authService.getAccessToken();

    final headers = token != null
        ? _authHeaders(token)
        : <String, String>{'Accept': 'application/vnd.github.v3+json'};

    try {
      final response = await http.get(
        Uri.https('api.github.com', '/repos/$owner/$repo/pulls', {
          'state': state,
          'per_page': perPage.toString(),
          'sort': 'updated',
          'direction': 'desc',
        }),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data
            .map((pr) =>
                PullRequestModel.fromJson(pr as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Silently fail — caller shows empty state
    }

    return [];
  }

  /// Fetches issues for a repository.
  ///
  /// GitHub's `/issues` endpoint also returns PRs (a PR is just an issue
  /// with a `pull_request` field). We filter those out so the panel shows
  /// only true issues.
  Future<List<IssueModel>> getIssues(
    String owner,
    String repo, {
    String state = 'open',
    int perPage = 30,
  }) async {
    final token = await _authService.getAccessToken();

    final headers = token != null
        ? _authHeaders(token)
        : <String, String>{'Accept': 'application/vnd.github.v3+json'};

    try {
      final response = await http.get(
        Uri.https('api.github.com', '/repos/$owner/$repo/issues', {
          'state': state,
          'per_page': perPage.toString(),
          'sort': 'updated',
          'direction': 'desc',
        }),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data
            .where((j) =>
                (j as Map<String, dynamic>)['pull_request'] == null)
            .map((j) => IssueModel.fromJson(j as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Silently fail — caller shows empty state
    }

    return [];
  }

  /// Inline review comments threaded into a PR's diff.
  /// Returns up to 100 — fine for typical PRs.
  Future<List<PrReviewComment>> getReviewComments(
    String owner,
    String repo,
    int number,
  ) async {
    final token = await _authService.getAccessToken();
    final headers = token != null
        ? _authHeaders(token)
        : <String, String>{'Accept': 'application/vnd.github.v3+json'};

    try {
      final response = await http.get(
        Uri.https(
          'api.github.com',
          '/repos/$owner/$repo/pulls/$number/comments',
          {'per_page': '100'},
        ),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data
            .map((c) => PrReviewComment.fromJson(c as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Caller renders an empty state.
    }
    return [];
  }

  /// Top-level conversation comments on a PR (GitHub treats PRs as issues
  /// for the conversation tab — these are the *issue* comments).
  Future<List<PrIssueComment>> getIssueComments(
    String owner,
    String repo,
    int number,
  ) async {
    final token = await _authService.getAccessToken();
    final headers = token != null
        ? _authHeaders(token)
        : <String, String>{'Accept': 'application/vnd.github.v3+json'};

    try {
      final response = await http.get(
        Uri.https(
          'api.github.com',
          '/repos/$owner/$repo/issues/$number/comments',
          {'per_page': '100'},
        ),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data
            .map((c) => PrIssueComment.fromJson(c as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Caller renders an empty state.
    }
    return [];
  }

  /// Fetches the organizations the authenticated user belongs to.
  Future<List<GitHubOrg>> getOrganizations() async {
    final token = await _authService.getAccessToken();
    if (token == null) return [];

    final allOrgs = <GitHubOrg>[];
    int page = 1;

    while (true) {
      final response = await http.get(
        Uri.https('api.github.com', '/user/orgs', {
          'page': page.toString(),
          'per_page': '100',
        }),
        headers: _authHeaders(token),
      );

      if (response.statusCode != 200) break;

      final List<dynamic> data = jsonDecode(response.body);
      allOrgs.addAll(data.map((json) => GitHubOrg.fromJson(json)));

      if (data.length < 100) break;
      page++;
    }

    return allOrgs;
  }
}
