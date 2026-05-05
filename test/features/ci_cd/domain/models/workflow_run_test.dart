import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/ci_cd/domain/models/workflow_run.dart';

void main() {
  group('RunStatus enum', () {
    test('has 3 values', () {
      expect(RunStatus.values.length, 3);
    });

    test('contains queued, inProgress, completed', () {
      expect(RunStatus.values, containsAll([
        RunStatus.queued,
        RunStatus.inProgress,
        RunStatus.completed,
      ]));
    });
  });

  group('RunConclusion enum', () {
    test('has 8 values', () {
      expect(RunConclusion.values.length, 8);
    });
  });

  group('WorkflowRun.fromJson', () {
    Map<String, dynamic> _validJson() => {
          'id': 123,
          'name': 'CI Build',
          'head_branch': 'main',
          'event': 'push',
          'status': 'completed',
          'conclusion': 'success',
          'html_url': 'https://github.com/user/repo/actions/runs/123',
          'created_at': '2024-06-15T10:00:00Z',
          'updated_at': '2024-06-15T10:05:00Z',
          'run_number': 42,
          'head_commit': {'message': 'Fix tests'},
          'head_sha': 'abc1234567890def',
        };

    test('parses complete valid JSON', () {
      final run = WorkflowRun.fromJson(_validJson());
      expect(run.id, 123);
      expect(run.name, 'CI Build');
      expect(run.headBranch, 'main');
      expect(run.event, 'push');
      expect(run.status, RunStatus.completed);
      expect(run.conclusion, RunConclusion.success);
      expect(run.htmlUrl, 'https://github.com/user/repo/actions/runs/123');
      expect(run.createdAt, DateTime.utc(2024, 6, 15, 10));
      expect(run.updatedAt, DateTime.utc(2024, 6, 15, 10, 5));
      expect(run.runNumber, 42);
      expect(run.headCommitMessage, 'Fix tests');
      expect(run.headSha, 'abc1234567890def');
    });

    test('defaults name to Workflow when null', () {
      final json = _validJson()..['name'] = null;
      final run = WorkflowRun.fromJson(json);
      expect(run.name, 'Workflow');
    });

    test('defaults headBranch to empty string when null', () {
      final json = _validJson()..['head_branch'] = null;
      final run = WorkflowRun.fromJson(json);
      expect(run.headBranch, '');
    });

    test('defaults event to empty string when null', () {
      final json = _validJson()..['event'] = null;
      final run = WorkflowRun.fromJson(json);
      expect(run.event, '');
    });

    test('defaults htmlUrl to empty string when null', () {
      final json = _validJson()..['html_url'] = null;
      final run = WorkflowRun.fromJson(json);
      expect(run.htmlUrl, '');
    });

    test('defaults runNumber to 0 when null', () {
      final json = _validJson()..['run_number'] = null;
      final run = WorkflowRun.fromJson(json);
      expect(run.runNumber, 0);
    });

    test('extracts headCommitMessage from nested head_commit.message', () {
      final run = WorkflowRun.fromJson(_validJson());
      expect(run.headCommitMessage, 'Fix tests');
    });

    test('handles null head_commit gracefully', () {
      final json = _validJson()..['head_commit'] = null;
      final run = WorkflowRun.fromJson(json);
      expect(run.headCommitMessage, isNull);
    });

    test('handles null updated_at', () {
      final json = _validJson()..['updated_at'] = null;
      final run = WorkflowRun.fromJson(json);
      expect(run.updatedAt, isNull);
    });

    // Status parsing
    test('parses status "queued" correctly', () {
      final json = _validJson()..['status'] = 'queued';
      expect(WorkflowRun.fromJson(json).status, RunStatus.queued);
    });

    test('parses status "waiting" as queued', () {
      final json = _validJson()..['status'] = 'waiting';
      expect(WorkflowRun.fromJson(json).status, RunStatus.queued);
    });

    test('parses status "pending" as queued', () {
      final json = _validJson()..['status'] = 'pending';
      expect(WorkflowRun.fromJson(json).status, RunStatus.queued);
    });

    test('parses status "requested" as queued', () {
      final json = _validJson()..['status'] = 'requested';
      expect(WorkflowRun.fromJson(json).status, RunStatus.queued);
    });

    test('parses status "in_progress" as inProgress', () {
      final json = _validJson()..['status'] = 'in_progress';
      expect(WorkflowRun.fromJson(json).status, RunStatus.inProgress);
    });

    test('parses unknown status as completed', () {
      final json = _validJson()..['status'] = 'anything_else';
      expect(WorkflowRun.fromJson(json).status, RunStatus.completed);
    });

    test('parses null status as completed', () {
      final json = _validJson()..['status'] = null;
      expect(WorkflowRun.fromJson(json).status, RunStatus.completed);
    });

    // Conclusion parsing
    test('parses conclusion "success"', () {
      final json = _validJson()..['conclusion'] = 'success';
      expect(WorkflowRun.fromJson(json).conclusion, RunConclusion.success);
    });

    test('parses conclusion "failure"', () {
      final json = _validJson()..['conclusion'] = 'failure';
      expect(WorkflowRun.fromJson(json).conclusion, RunConclusion.failure);
    });

    test('parses conclusion "cancelled"', () {
      final json = _validJson()..['conclusion'] = 'cancelled';
      expect(WorkflowRun.fromJson(json).conclusion, RunConclusion.cancelled);
    });

    test('parses conclusion "skipped"', () {
      final json = _validJson()..['conclusion'] = 'skipped';
      expect(WorkflowRun.fromJson(json).conclusion, RunConclusion.skipped);
    });

    test('parses conclusion "timed_out" as timedOut', () {
      final json = _validJson()..['conclusion'] = 'timed_out';
      expect(WorkflowRun.fromJson(json).conclusion, RunConclusion.timedOut);
    });

    test('parses conclusion "action_required" as actionRequired', () {
      final json = _validJson()..['conclusion'] = 'action_required';
      expect(WorkflowRun.fromJson(json).conclusion, RunConclusion.actionRequired);
    });

    test('parses conclusion "neutral"', () {
      final json = _validJson()..['conclusion'] = 'neutral';
      expect(WorkflowRun.fromJson(json).conclusion, RunConclusion.neutral);
    });

    test('parses null conclusion as null', () {
      final json = _validJson()..['conclusion'] = null;
      expect(WorkflowRun.fromJson(json).conclusion, isNull);
    });

    test('parses unknown conclusion as unknown', () {
      final json = _validJson()..['conclusion'] = 'some_new_value';
      expect(WorkflowRun.fromJson(json).conclusion, RunConclusion.unknown);
    });
  });

  group('shortSha', () {
    test('returns first 7 chars of headSha', () {
      final run = WorkflowRun.fromJson({
        'id': 1,
        'created_at': '2024-01-01T00:00:00Z',
        'status': 'completed',
        'head_sha': 'abc1234567890def',
      });
      expect(run.shortSha, 'abc1234');
    });

    test('returns empty string when headSha is null', () {
      final run = WorkflowRun.fromJson({
        'id': 1,
        'created_at': '2024-01-01T00:00:00Z',
        'status': 'completed',
        'head_sha': null,
      });
      expect(run.shortSha, '');
    });

    test('returns full sha when shorter than 7 chars', () {
      final run = WorkflowRun.fromJson({
        'id': 1,
        'created_at': '2024-01-01T00:00:00Z',
        'status': 'completed',
        'head_sha': 'abc',
      });
      // headSha!.length < 7, so the condition fails: returns headSha ?? ''
      expect(run.shortSha, 'abc');
    });
  });

  group('statusLabel', () {
    test('returns "Queued" when status is queued', () {
      final run = WorkflowRun.fromJson({
        'id': 1,
        'created_at': '2024-01-01T00:00:00Z',
        'status': 'queued',
      });
      expect(run.statusLabel, 'Queued');
    });

    test('returns "In Progress" when status is inProgress', () {
      final run = WorkflowRun.fromJson({
        'id': 1,
        'created_at': '2024-01-01T00:00:00Z',
        'status': 'in_progress',
      });
      expect(run.statusLabel, 'In Progress');
    });

    test('returns "Passed" for success conclusion', () {
      final run = WorkflowRun.fromJson({
        'id': 1,
        'created_at': '2024-01-01T00:00:00Z',
        'status': 'completed',
        'conclusion': 'success',
      });
      expect(run.statusLabel, 'Passed');
    });

    test('returns "Failed" for failure conclusion', () {
      final run = WorkflowRun.fromJson({
        'id': 1,
        'created_at': '2024-01-01T00:00:00Z',
        'status': 'completed',
        'conclusion': 'failure',
      });
      expect(run.statusLabel, 'Failed');
    });

    test('returns "Unknown" for null conclusion when completed', () {
      final run = WorkflowRun.fromJson({
        'id': 1,
        'created_at': '2024-01-01T00:00:00Z',
        'status': 'completed',
        'conclusion': null,
      });
      expect(run.statusLabel, 'Unknown');
    });

    test('returns "Cancelled" for cancelled conclusion', () {
      final run = WorkflowRun.fromJson({
        'id': 1,
        'created_at': '2024-01-01T00:00:00Z',
        'status': 'completed',
        'conclusion': 'cancelled',
      });
      expect(run.statusLabel, 'Cancelled');
    });

    test('returns "Timed Out" for timedOut conclusion', () {
      final run = WorkflowRun.fromJson({
        'id': 1,
        'created_at': '2024-01-01T00:00:00Z',
        'status': 'completed',
        'conclusion': 'timed_out',
      });
      expect(run.statusLabel, 'Timed Out');
    });
  });
}
