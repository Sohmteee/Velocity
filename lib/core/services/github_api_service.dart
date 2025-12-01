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

  Future<Map<String, dynamic>?> getUserProfile() async {
    final token = await _authService.getAccessToken();
    if (token == null) return null;

    final response = await http.get(
      Uri.https('api.github.com', '/user'),
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github.v3+json',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }
    return null;
  }

  Future<List<GitHubRepo>> getRepositories({
    int page = 1,
    int perPage = 30,
  }) async {
    final token = await _authService.getAccessToken();
    if (token == null) return [];

    final response = await http.get(
      Uri.https('api.github.com', '/user/repos', {
        'page': page.toString(),
        'per_page': perPage.toString(),
        'sort': 'updated',
      }),
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github.v3+json',
      },
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((json) => GitHubRepo.fromJson(json)).toList();
    }
    return [];
  }
}
