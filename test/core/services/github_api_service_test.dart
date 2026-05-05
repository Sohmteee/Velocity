import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/github_auth_service.dart';

class MockGitHubAuthService extends Mock implements GitHubAuthService {}

class MockHttpClient extends Mock implements http.Client {}

class FakeUri extends Fake implements Uri {}

void main() {
  late MockGitHubAuthService mockAuth;

  setUpAll(() {
    registerFallbackValue(FakeUri());
  });

  setUp(() {
    mockAuth = MockGitHubAuthService();
  });

  group('GitHubApiService.getUserProfile', () {
    test('returns null when no access token', () async {
      when(() => mockAuth.getAccessToken()).thenAnswer((_) async => null);
      final service = GitHubApiService(mockAuth);
      final result = await service.getUserProfile();
      expect(result, isNull);
    });
  });

  group('GitHubApiService.getRepositories', () {
    test('returns empty list when no access token', () async {
      when(() => mockAuth.getAccessToken()).thenAnswer((_) async => null);
      final service = GitHubApiService(mockAuth);
      final result = await service.getRepositories();
      expect(result, isEmpty);
    });
  });

  group('GitHubApiService construction', () {
    test('creates instance with auth service', () {
      final service = GitHubApiService(mockAuth);
      expect(service, isA<GitHubApiService>());
    });
  });
}
