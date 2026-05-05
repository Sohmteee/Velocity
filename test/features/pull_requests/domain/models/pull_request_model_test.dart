import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/pull_requests/domain/models/pull_request_model.dart';

void main() {
  group('PrState enum', () {
    test('has 3 values', () {
      expect(PrState.values.length, 3);
    });

    test('contains open, closed, merged', () {
      expect(PrState.values, containsAll([PrState.open, PrState.closed, PrState.merged]));
    });
  });

  group('PrLabel.fromJson', () {
    test('parses valid JSON', () {
      final label = PrLabel.fromJson({'name': 'bug', 'color': 'ff0000'});
      expect(label.name, 'bug');
      expect(label.color, 'ff0000');
    });

    test('defaults name to empty string when null', () {
      final label = PrLabel.fromJson({'name': null, 'color': 'aaa'});
      expect(label.name, '');
    });

    test('defaults color to 888888 when null', () {
      final label = PrLabel.fromJson({'name': 'x', 'color': null});
      expect(label.color, '888888');
    });
  });

  group('PrUser.fromJson', () {
    test('parses valid JSON', () {
      final user = PrUser.fromJson({
        'login': 'octocat',
        'avatar_url': 'https://avatars.githubusercontent.com/u/1',
      });
      expect(user.login, 'octocat');
      expect(user.avatarUrl, 'https://avatars.githubusercontent.com/u/1');
    });

    test('defaults login to empty string when null', () {
      final user = PrUser.fromJson({'login': null, 'avatar_url': 'url'});
      expect(user.login, '');
    });

    test('defaults avatarUrl to empty string when null', () {
      final user = PrUser.fromJson({'login': 'u', 'avatar_url': null});
      expect(user.avatarUrl, '');
    });
  });

  group('PullRequestModel.fromJson', () {
    Map<String, dynamic> _validJson() => {
          'number': 42,
          'title': 'Fix bug',
          'state': 'open',
          'user': {'login': 'author', 'avatar_url': 'https://avatar.url'},
          'html_url': 'https://github.com/user/repo/pull/42',
          'created_at': '2024-06-01T12:00:00Z',
          'updated_at': '2024-06-02T12:00:00Z',
          'merged_at': null,
          'closed_at': null,
          'head': {'ref': 'feature-branch'},
          'base': {'ref': 'main'},
          'labels': [
            {'name': 'bug', 'color': 'ff0000'},
          ],
          'requested_reviewers': [
            {'login': 'reviewer1', 'avatar_url': 'url1'},
          ],
          'assignees': [
            {'login': 'assignee1', 'avatar_url': 'url2'},
          ],
          'comments': 5,
          'additions': 10,
          'deletions': 3,
          'changed_files': 2,
          'draft': false,
          'body': 'PR description',
        };

    test('parses complete valid JSON', () {
      final pr = PullRequestModel.fromJson(_validJson());
      expect(pr.number, 42);
      expect(pr.title, 'Fix bug');
      expect(pr.state, PrState.open);
      expect(pr.author.login, 'author');
      expect(pr.htmlUrl, 'https://github.com/user/repo/pull/42');
      expect(pr.headBranch, 'feature-branch');
      expect(pr.baseBranch, 'main');
      expect(pr.labels.length, 1);
      expect(pr.labels[0].name, 'bug');
      expect(pr.reviewers.length, 1);
      expect(pr.assignees.length, 1);
      expect(pr.comments, 5);
      expect(pr.additions, 10);
      expect(pr.deletions, 3);
      expect(pr.changedFiles, 2);
      expect(pr.draft, false);
      expect(pr.body, 'PR description');
    });

    test('determines state as merged when merged_at is present', () {
      final json = _validJson()
        ..['state'] = 'closed'
        ..['merged_at'] = '2024-06-03T12:00:00Z';
      final pr = PullRequestModel.fromJson(json);
      expect(pr.state, PrState.merged);
      expect(pr.mergedAt, isNotNull);
    });

    test('determines state as closed when state=closed and no merged_at', () {
      final json = _validJson()
        ..['state'] = 'closed'
        ..['merged_at'] = null;
      final pr = PullRequestModel.fromJson(json);
      expect(pr.state, PrState.closed);
    });

    test('determines state as open when state=open', () {
      final json = _validJson()..['state'] = 'open';
      final pr = PullRequestModel.fromJson(json);
      expect(pr.state, PrState.open);
    });

    test('defaults title to empty string when null', () {
      final json = _validJson()..['title'] = null;
      final pr = PullRequestModel.fromJson(json);
      expect(pr.title, '');
    });

    test('handles missing user object', () {
      final json = _validJson()..['user'] = null;
      final pr = PullRequestModel.fromJson(json);
      expect(pr.author.login, '');
    });

    test('parses head.ref for headBranch', () {
      final pr = PullRequestModel.fromJson(_validJson());
      expect(pr.headBranch, 'feature-branch');
    });

    test('parses base.ref for baseBranch', () {
      final pr = PullRequestModel.fromJson(_validJson());
      expect(pr.baseBranch, 'main');
    });

    test('defaults headBranch to empty string when head is null', () {
      final json = _validJson()..['head'] = null;
      final pr = PullRequestModel.fromJson(json);
      expect(pr.headBranch, '');
    });

    test('defaults baseBranch to empty string when base is null', () {
      final json = _validJson()..['base'] = null;
      final pr = PullRequestModel.fromJson(json);
      expect(pr.baseBranch, '');
    });

    test('parses labels array', () {
      final pr = PullRequestModel.fromJson(_validJson());
      expect(pr.labels.length, 1);
      expect(pr.labels[0].name, 'bug');
      expect(pr.labels[0].color, 'ff0000');
    });

    test('handles empty labels', () {
      final json = _validJson()..['labels'] = [];
      final pr = PullRequestModel.fromJson(json);
      expect(pr.labels, isEmpty);
    });

    test('handles null labels', () {
      final json = _validJson()..['labels'] = null;
      final pr = PullRequestModel.fromJson(json);
      expect(pr.labels, isEmpty);
    });

    test('parses requested_reviewers', () {
      final pr = PullRequestModel.fromJson(_validJson());
      expect(pr.reviewers.length, 1);
      expect(pr.reviewers[0].login, 'reviewer1');
    });

    test('parses assignees', () {
      final pr = PullRequestModel.fromJson(_validJson());
      expect(pr.assignees.length, 1);
      expect(pr.assignees[0].login, 'assignee1');
    });

    test('defaults comments to 0', () {
      final json = _validJson()..['comments'] = null;
      final pr = PullRequestModel.fromJson(json);
      expect(pr.comments, 0);
    });

    test('defaults additions/deletions/changedFiles to 0', () {
      final json = _validJson()
        ..['additions'] = null
        ..['deletions'] = null
        ..['changed_files'] = null;
      final pr = PullRequestModel.fromJson(json);
      expect(pr.additions, 0);
      expect(pr.deletions, 0);
      expect(pr.changedFiles, 0);
    });

    test('defaults draft to false', () {
      final json = _validJson()..['draft'] = null;
      final pr = PullRequestModel.fromJson(json);
      expect(pr.draft, false);
    });

    test('handles null body', () {
      final json = _validJson()..['body'] = null;
      final pr = PullRequestModel.fromJson(json);
      expect(pr.body, isNull);
    });

    test('handles updatedAt parsing', () {
      final pr = PullRequestModel.fromJson(_validJson());
      expect(pr.updatedAt, DateTime.utc(2024, 6, 2, 12));
    });

    test('handles null updatedAt', () {
      final json = _validJson()..['updated_at'] = null;
      final pr = PullRequestModel.fromJson(json);
      expect(pr.updatedAt, isNull);
    });
  });

  group('stateLabel', () {
    test('returns "Draft" when open and draft=true', () {
      final pr = PullRequestModel(
        number: 1,
        title: 'PR',
        state: PrState.open,
        author: const PrUser(login: 'u', avatarUrl: ''),
        htmlUrl: '',
        createdAt: DateTime(2024),
        headBranch: '',
        baseBranch: '',
        labels: const [],
        reviewers: const [],
        assignees: const [],
        comments: 0,
        draft: true,
      );
      expect(pr.stateLabel, 'Draft');
    });

    test('returns "Open" when open and draft=false', () {
      final pr = PullRequestModel(
        number: 1,
        title: 'PR',
        state: PrState.open,
        author: const PrUser(login: 'u', avatarUrl: ''),
        htmlUrl: '',
        createdAt: DateTime(2024),
        headBranch: '',
        baseBranch: '',
        labels: const [],
        reviewers: const [],
        assignees: const [],
        comments: 0,
        draft: false,
      );
      expect(pr.stateLabel, 'Open');
    });

    test('returns "Closed" for closed state', () {
      final json = {
        'number': 1,
        'state': 'closed',
        'created_at': '2024-01-01T00:00:00Z',
        'head': {'ref': 'b'},
        'base': {'ref': 'main'},
      };
      final pr = PullRequestModel.fromJson(json);
      expect(pr.stateLabel, 'Closed');
    });

    test('returns "Merged" for merged state', () {
      final json = {
        'number': 1,
        'state': 'closed',
        'merged_at': '2024-01-02T00:00:00Z',
        'created_at': '2024-01-01T00:00:00Z',
        'head': {'ref': 'b'},
        'base': {'ref': 'main'},
      };
      final pr = PullRequestModel.fromJson(json);
      expect(pr.stateLabel, 'Merged');
    });
  });
}
