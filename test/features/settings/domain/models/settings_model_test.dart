import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

void main() {
  group('SettingsModel construction', () {
    test('default values are correct', () {
      const settings = SettingsModel();
      expect(settings.themeMode, 'System');
      expect(settings.openLastProject, true);
      expect(settings.autoCommit, false);
      expect(settings.autoPush, false);
      expect(settings.autoPushInterval, '15 Minutes');
      expect(settings.notifyBeforeAutoPush, true);
      expect(settings.notifyAfterAutoPush, true);
      expect(settings.diffTruncationLevel, 'Medium');
      expect(settings.apiConfigs, isEmpty);
      expect(settings.aiProvider, AIProvider.google);
      expect(settings.fontSize, 'Medium');
      expect(settings.watcherMode, 'Active Tab Only');
      expect(settings.checkForUpdates, true);
      expect(settings.isPro, false);
      expect(settings.commitStyle, CommitStyle.standard);
      expect(settings.customCommitPrompt, '');
      expect(settings.autoFixGitOwnership, false);
      expect(settings.keyboardShortcuts, SettingsModel.defaultShortcuts);
    });

    test('const constructor works', () {
      const settings = SettingsModel();
      expect(settings, isA<SettingsModel>());
    });
  });

  group('copyWith', () {
    test('copies with single field changed', () {
      const original = SettingsModel();
      final copy = original.copyWith(themeMode: 'Dark');
      expect(copy.themeMode, 'Dark');
      expect(copy.openLastProject, true); // unchanged
    });

    test('copies with multiple fields changed', () {
      const original = SettingsModel();
      final copy = original.copyWith(
        autoCommit: true,
        autoPush: true,
        isPro: true,
      );
      expect(copy.autoCommit, true);
      expect(copy.autoPush, true);
      expect(copy.isPro, true);
      expect(copy.themeMode, 'System'); // unchanged
    });

    test('returns identical model when no arguments provided', () {
      const original = SettingsModel();
      final copy = original.copyWith();
      expect(copy.themeMode, original.themeMode);
      expect(copy.openLastProject, original.openLastProject);
      expect(copy.autoCommit, original.autoCommit);
      expect(copy.autoPush, original.autoPush);
      expect(copy.isPro, original.isPro);
    });

    test('correctly copies apiConfigs list', () {
      const config = ApiKeyConfig(key: 'abc', provider: AIProvider.google);
      const original = SettingsModel(apiConfigs: [config]);
      final copy = original.copyWith(
        apiConfigs: [
          config,
          const ApiKeyConfig(key: 'def', provider: AIProvider.openai),
        ],
      );
      expect(copy.apiConfigs.length, 2);
      expect(copy.apiConfigs[1].key, 'def');
    });

    test('correctly copies keyboardShortcuts map', () {
      const original = SettingsModel();
      final customShortcuts = {...SettingsModel.defaultShortcuts, 'custom': 'Ctrl+X'};
      final copy = original.copyWith(keyboardShortcuts: customShortcuts);
      expect(copy.keyboardShortcuts['custom'], 'Ctrl+X');
      expect(copy.keyboardShortcuts['stageAll'], 'Ctrl+S');
    });
  });

  group('defaultShortcuts', () {
    test('contains all 19 expected shortcuts', () {
      expect(SettingsModel.defaultShortcuts.length, 19);
    });

    test('stageAll is Ctrl+S', () {
      expect(SettingsModel.defaultShortcuts['stageAll'], 'Ctrl+S');
    });

    test('commandPalette is F1', () {
      expect(SettingsModel.defaultShortcuts['commandPalette'], 'F1');
    });

    test('keyboardShortcuts is Ctrl+K', () {
      expect(SettingsModel.defaultShortcuts['keyboardShortcuts'], 'Ctrl+K');
    });

    test('contains all expected keys', () {
      final keys = SettingsModel.defaultShortcuts.keys.toSet();
      expect(keys, containsAll([
        'stageAll', 'commit', 'push', 'undoCommit', 'stash', 'unstash',
        'closeTab', 'newProject', 'openSettings', 'commandPalette',
        'fileExplorer', 'repoStats', 'codeReview', 'ciCd',
        'pullRequests', 'issues', 'conflicts', 'keyboardShortcuts',
        'runTests',
      ]));
    });
  });

  group('ApiKeyConfig', () {
    test('construction with all fields', () {
      const config = ApiKeyConfig(key: 'my-key', provider: AIProvider.openai);
      expect(config.key, 'my-key');
      expect(config.provider, AIProvider.openai);
    });

    test('toJson serialization', () {
      const config = ApiKeyConfig(key: 'k', provider: AIProvider.google);
      final json = config.toJson();
      expect(json['key'], 'k');
      expect(json['provider'], 'google');
    });

    test('fromJson deserialization', () {
      final config = ApiKeyConfig.fromJson({'key': 'abc', 'provider': 'openai'});
      expect(config.key, 'abc');
      expect(config.provider, AIProvider.openai);
    });

    test('fromJson with unknown provider defaults to google', () {
      final config = ApiKeyConfig.fromJson({'key': 'x', 'provider': 'unknown'});
      expect(config.provider, AIProvider.google);
    });

    test('copyWith changes key', () {
      const config = ApiKeyConfig(key: 'old', provider: AIProvider.google);
      final updated = config.copyWith(key: 'new');
      expect(updated.key, 'new');
      expect(updated.provider, AIProvider.google);
    });

    test('copyWith changes provider', () {
      const config = ApiKeyConfig(key: 'k', provider: AIProvider.google);
      final updated = config.copyWith(provider: AIProvider.openai);
      expect(updated.key, 'k');
      expect(updated.provider, AIProvider.openai);
    });

    test('roundtrip toJson/fromJson', () {
      const original = ApiKeyConfig(key: 'test-key', provider: AIProvider.openai);
      final json = original.toJson();
      final restored = ApiKeyConfig.fromJson(json);
      expect(restored.key, original.key);
      expect(restored.provider, original.provider);
    });
  });

  group('CommitStyle enum', () {
    test('has 5 values', () {
      expect(CommitStyle.values.length, 5);
    });

    test('contains all expected values', () {
      expect(CommitStyle.values, containsAll([
        CommitStyle.standard,
        CommitStyle.emoji,
        CommitStyle.conventional,
        CommitStyle.detailed,
        CommitStyle.custom,
      ]));
    });
  });

  group('AIProvider enum', () {
    test('has 2 values', () {
      expect(AIProvider.values.length, 2);
    });

    test('contains google and openai', () {
      expect(AIProvider.values, contains(AIProvider.google));
      expect(AIProvider.values, contains(AIProvider.openai));
    });
  });
}
