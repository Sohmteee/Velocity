import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/dashboard/domain/models/github_repo.dart';

void main() {
  group('GitHubRepo.fromJson', () {
    Map<String, dynamic> _validJson() => {
          'name': 'my-repo',
          'full_name': 'user/my-repo',
          'description': 'A cool project',
          'clone_url': 'https://github.com/user/my-repo.git',
          'private': false,
          'language': 'Dart',
          'updated_at': '2024-06-15T10:30:00Z',
          'stargazers_count': 42,
          'default_branch': 'develop',
          'owner': {
            'login': 'user',
            'type': 'User',
          },
        };

    test('parses complete valid JSON', () {
      final repo = GitHubRepo.fromJson(_validJson());
      expect(repo.name, 'my-repo');
      expect(repo.fullName, 'user/my-repo');
      expect(repo.description, 'A cool project');
      expect(repo.cloneUrl, 'https://github.com/user/my-repo.git');
      expect(repo.isPrivate, false);
      expect(repo.language, 'Dart');
      expect(repo.updatedAt, DateTime.utc(2024, 6, 15, 10, 30));
      expect(repo.stargazersCount, 42);
      expect(repo.defaultBranch, 'develop');
      expect(repo.ownerLogin, 'user');
      expect(repo.ownerType, 'User');
    });

    test('handles null description', () {
      final json = _validJson()..['description'] = null;
      final repo = GitHubRepo.fromJson(json);
      expect(repo.description, isNull);
    });

    test('handles null language', () {
      final json = _validJson()..['language'] = null;
      final repo = GitHubRepo.fromJson(json);
      expect(repo.language, isNull);
    });

    test('defaults stargazersCount to 0 when missing', () {
      final json = _validJson()..remove('stargazers_count');
      final repo = GitHubRepo.fromJson(json);
      expect(repo.stargazersCount, 0);
    });

    test('defaults stargazersCount to 0 when null', () {
      final json = _validJson()..['stargazers_count'] = null;
      final repo = GitHubRepo.fromJson(json);
      expect(repo.stargazersCount, 0);
    });

    test('defaults defaultBranch to main when missing', () {
      final json = _validJson()..remove('default_branch');
      final repo = GitHubRepo.fromJson(json);
      expect(repo.defaultBranch, 'main');
    });

    test('defaults defaultBranch to main when null', () {
      final json = _validJson()..['default_branch'] = null;
      final repo = GitHubRepo.fromJson(json);
      expect(repo.defaultBranch, 'main');
    });

    test('extracts ownerLogin from nested owner object', () {
      final repo = GitHubRepo.fromJson(_validJson());
      expect(repo.ownerLogin, 'user');
    });

    test('extracts ownerType from nested owner object', () {
      final json = _validJson();
      (json['owner'] as Map<String, dynamic>)['type'] = 'Organization';
      final repo = GitHubRepo.fromJson(json);
      expect(repo.ownerType, 'Organization');
    });

    test('defaults ownerType to User when owner.type is missing', () {
      final json = _validJson();
      (json['owner'] as Map<String, dynamic>).remove('type');
      final repo = GitHubRepo.fromJson(json);
      expect(repo.ownerType, 'User');
    });

    test('defaults ownerLogin to empty string when owner is null', () {
      final json = _validJson()..['owner'] = null;
      final repo = GitHubRepo.fromJson(json);
      expect(repo.ownerLogin, '');
    });

    test('defaults ownerType to User when owner is null', () {
      final json = _validJson()..['owner'] = null;
      final repo = GitHubRepo.fromJson(json);
      expect(repo.ownerType, 'User');
    });

    test('handles private=true correctly', () {
      final json = _validJson()..['private'] = true;
      final repo = GitHubRepo.fromJson(json);
      expect(repo.isPrivate, true);
    });
  });

  group('GitHubOrg.fromJson', () {
    test('parses complete JSON', () {
      final org = GitHubOrg.fromJson({
        'login': 'my-org',
        'avatar_url': 'https://avatars.githubusercontent.com/u/123',
        'description': 'Our org',
      });
      expect(org.login, 'my-org');
      expect(org.avatarUrl, 'https://avatars.githubusercontent.com/u/123');
      expect(org.description, 'Our org');
    });

    test('handles null avatarUrl', () {
      final org = GitHubOrg.fromJson({
        'login': 'org',
        'avatar_url': null,
        'description': null,
      });
      expect(org.avatarUrl, isNull);
    });

    test('handles null description', () {
      final org = GitHubOrg.fromJson({
        'login': 'org',
        'avatar_url': 'url',
        'description': null,
      });
      expect(org.description, isNull);
    });
  });
}
