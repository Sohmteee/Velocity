import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/features/dashboard/domain/models/github_repo.dart';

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
