import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';

void main() {
  group('Project construction', () {
    test('creates Project with required fields', () {
      final project = Project(path: '/home/user/repo', name: 'repo');
      expect(project.path, '/home/user/repo');
      expect(project.name, 'repo');
    });

    test('default isActive is false', () {
      final project = Project(path: '/p', name: 'n');
      expect(project.isActive, false);
    });

    test('default isGitRepo is false', () {
      final project = Project(path: '/p', name: 'n');
      expect(project.isGitRepo, false);
    });

    test('default hasCommits is false', () {
      final project = Project(path: '/p', name: 'n');
      expect(project.hasCommits, false);
    });

    test('creates with all booleans true', () {
      final project = Project(
        path: '/p',
        name: 'n',
        isActive: true,
        isGitRepo: true,
        hasCommits: true,
      );
      expect(project.isActive, true);
      expect(project.isGitRepo, true);
      expect(project.hasCommits, true);
    });
  });

  group('fromJson', () {
    test('parses valid JSON with all fields', () {
      final json = {
        'path': '/home/user/project',
        'name': 'project',
        'isActive': true,
        'isGitRepo': true,
        'hasCommits': true,
      };
      final project = Project.fromJson(json);
      expect(project.path, '/home/user/project');
      expect(project.name, 'project');
      expect(project.isActive, true);
      expect(project.isGitRepo, true);
      expect(project.hasCommits, true);
    });

    test('parses JSON with missing optional booleans (defaults to false)', () {
      final json = {'path': '/p', 'name': 'n'};
      final project = Project.fromJson(json);
      expect(project.isActive, false);
      expect(project.isGitRepo, false);
      expect(project.hasCommits, false);
    });

    test('handles null values for boolean fields gracefully', () {
      final json = {
        'path': '/p',
        'name': 'n',
        'isActive': null,
        'isGitRepo': null,
        'hasCommits': null,
      };
      final project = Project.fromJson(json);
      expect(project.isActive, false);
      expect(project.isGitRepo, false);
      expect(project.hasCommits, false);
    });
  });

  group('toJson', () {
    test('serializes to JSON with all fields', () {
      final project = Project(
        path: '/home/user/my-repo',
        name: 'my-repo',
        isActive: true,
        isGitRepo: true,
        hasCommits: false,
      );
      final json = project.toJson();
      expect(json['path'], '/home/user/my-repo');
      expect(json['name'], 'my-repo');
      expect(json['isActive'], true);
      expect(json['isGitRepo'], true);
      expect(json['hasCommits'], false);
    });

    test('roundtrips fromJson/toJson correctly', () {
      final original = Project(
        path: '/test/path',
        name: 'test',
        isActive: true,
        isGitRepo: true,
        hasCommits: true,
      );
      final json = original.toJson();
      final restored = Project.fromJson(json);
      expect(restored.path, original.path);
      expect(restored.name, original.name);
      expect(restored.isActive, original.isActive);
      expect(restored.isGitRepo, original.isGitRepo);
      expect(restored.hasCommits, original.hasCommits);
    });

    test('serializes default boolean values as false', () {
      final project = Project(path: '/p', name: 'n');
      final json = project.toJson();
      expect(json['isActive'], false);
      expect(json['isGitRepo'], false);
      expect(json['hasCommits'], false);
    });
  });

  group('edge cases', () {
    test('path with special characters', () {
      final project = Project(path: r'C:\Users\user name\my project', name: 'my project');
      expect(project.path, r'C:\Users\user name\my project');
    });

    test('path with unicode characters', () {
      final project = Project(path: '/home/用户/项目', name: '项目');
      expect(project.path, '/home/用户/项目');
      expect(project.name, '项目');
    });

    test('empty string name', () {
      final project = Project(path: '/p', name: '');
      expect(project.name, '');
    });

    test('very long path string', () {
      final longPath = '/a' * 500;
      final project = Project(path: longPath, name: 'test');
      expect(project.path, longPath);
    });
  });
}
