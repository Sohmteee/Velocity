import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velocity/features/settings/data/repositories/settings_repository.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  late MockFlutterSecureStorage mockSecureStorage;
  late SettingsRepository repository;

  setUp(() {
    mockSecureStorage = MockFlutterSecureStorage();
    repository = SettingsRepository(mockSecureStorage);
  });

  group('SettingsRepository construction', () {
    test('creates instance', () {
      expect(repository, isA<SettingsRepository>());
    });
  });

  group('SettingsRepository.loadSettings', () {
    test('returns defaults when prefs are empty', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => null);

      final settings = await repository.loadSettings();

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
    });

    test('loads all fields from SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        'theme_mode': 'Dark',
        'open_last_project': false,
        'auto_commit': true,
        'auto_push': true,
        'auto_push_interval': '30 Minutes',
        'notify_before_auto_push': false,
        'notify_after_auto_push': false,
        'diff_truncation_level': 'High',
        'ai_provider': 'openai',
        'font_size': 'Large',
        'watcher_mode': 'All Open Tabs',
        'check_for_updates': false,
        'is_pro': true,
        'commit_style': 'conventional',
        'custom_commit_prompt': 'be concise',
      });
      when(() => mockSecureStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => null);

      final settings = await repository.loadSettings();

      expect(settings.themeMode, 'Dark');
      expect(settings.openLastProject, false);
      expect(settings.autoCommit, true);
      expect(settings.autoPush, true);
      expect(settings.autoPushInterval, '30 Minutes');
      expect(settings.notifyBeforeAutoPush, false);
      expect(settings.notifyAfterAutoPush, false);
      expect(settings.diffTruncationLevel, 'High');
      expect(settings.aiProvider, AIProvider.openai);
      expect(settings.fontSize, 'Large');
      expect(settings.watcherMode, 'All Open Tabs');
      expect(settings.checkForUpdates, false);
      expect(settings.isPro, true);
      expect(settings.commitStyle, CommitStyle.conventional);
      expect(settings.customCommitPrompt, 'be concise');
    });

    test('loads apiConfigs from secure storage JSON', () async {
      SharedPreferences.setMockInitialValues({});
      final configsJson = jsonEncode([
        {'key': 'gemini-key-123', 'provider': 'google'},
        {'key': 'openai-key-456', 'provider': 'openai'},
      ]);
      when(() => mockSecureStorage.read(key: 'api_configs'))
          .thenAnswer((_) async => configsJson);

      final settings = await repository.loadSettings();

      expect(settings.apiConfigs.length, 2);
      expect(settings.apiConfigs[0].key, 'gemini-key-123');
      expect(settings.apiConfigs[0].provider, AIProvider.google);
      expect(settings.apiConfigs[1].key, 'openai-key-456');
      expect(settings.apiConfigs[1].provider, AIProvider.openai);
    });

    test('handles empty secure storage gracefully', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => null);

      final settings = await repository.loadSettings();
      expect(settings.apiConfigs, isEmpty);
    });

    test('handles empty string in secure storage', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.read(key: 'api_configs'))
          .thenAnswer((_) async => '');

      final settings = await repository.loadSettings();
      expect(settings.apiConfigs, isEmpty);
    });

    test('handles whitespace-only string in secure storage', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.read(key: 'api_configs'))
          .thenAnswer((_) async => '   ');

      final settings = await repository.loadSettings();
      expect(settings.apiConfigs, isEmpty);
    });

    test('migrates old Gemini key to apiConfigs', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.read(key: 'api_configs'))
          .thenAnswer((_) async => null);
      when(() => mockSecureStorage.read(key: 'api_key'))
          .thenAnswer((_) async => 'old-gemini-key');
      when(() => mockSecureStorage.read(key: 'openai_api_key'))
          .thenAnswer((_) async => '');

      final settings = await repository.loadSettings();
      expect(settings.apiConfigs.length, 1);
      expect(settings.apiConfigs[0].key, 'old-gemini-key');
      expect(settings.apiConfigs[0].provider, AIProvider.google);
    });

    test('migrates old OpenAI key to apiConfigs', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.read(key: 'api_configs'))
          .thenAnswer((_) async => null);
      when(() => mockSecureStorage.read(key: 'api_key'))
          .thenAnswer((_) async => '');
      when(() => mockSecureStorage.read(key: 'openai_api_key'))
          .thenAnswer((_) async => 'old-openai-key');

      final settings = await repository.loadSettings();
      expect(settings.apiConfigs.length, 1);
      expect(settings.apiConfigs[0].key, 'old-openai-key');
      expect(settings.apiConfigs[0].provider, AIProvider.openai);
    });

    test('migrates both old keys', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.read(key: 'api_configs'))
          .thenAnswer((_) async => null);
      when(() => mockSecureStorage.read(key: 'api_key'))
          .thenAnswer((_) async => 'gemini-key');
      when(() => mockSecureStorage.read(key: 'openai_api_key'))
          .thenAnswer((_) async => 'openai-key');

      final settings = await repository.loadSettings();
      expect(settings.apiConfigs.length, 2);
    });

    test('migrates comma-separated Gemini keys', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.read(key: 'api_configs'))
          .thenAnswer((_) async => null);
      when(() => mockSecureStorage.read(key: 'api_key'))
          .thenAnswer((_) async => 'key1,key2,key3');
      when(() => mockSecureStorage.read(key: 'openai_api_key'))
          .thenAnswer((_) async => '');

      final settings = await repository.loadSettings();
      expect(settings.apiConfigs.length, 3);
      expect(settings.apiConfigs[0].key, 'key1');
      expect(settings.apiConfigs[1].key, 'key2');
      expect(settings.apiConfigs[2].key, 'key3');
    });

    test('handles corrupt JSON in secure storage', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.read(key: 'api_configs'))
          .thenThrow(Exception('Decrypt error'));
      when(() => mockSecureStorage.deleteAll())
          .thenAnswer((_) async {});

      final settings = await repository.loadSettings();
      expect(settings.apiConfigs, isEmpty);
    });

    test('filters out empty keys from apiConfigs', () async {
      SharedPreferences.setMockInitialValues({});
      final configsJson = jsonEncode([
        {'key': 'valid-key', 'provider': 'google'},
        {'key': '', 'provider': 'openai'},
        {'key': '  ', 'provider': 'google'},
      ]);
      when(() => mockSecureStorage.read(key: 'api_configs'))
          .thenAnswer((_) async => configsJson);

      final settings = await repository.loadSettings();
      expect(settings.apiConfigs.length, 1);
      expect(settings.apiConfigs[0].key, 'valid-key');
    });

    test('loads keyboard shortcuts with defaults', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => null);

      final settings = await repository.loadSettings();
      expect(settings.keyboardShortcuts, isNotEmpty);
      expect(
        settings.keyboardShortcuts,
        SettingsModel.defaultShortcuts,
      );
    });

    test('loads saved keyboard shortcuts overriding defaults', () async {
      SharedPreferences.setMockInitialValues({
        'shortcut_commit': 'Ctrl+Shift+C',
      });
      when(() => mockSecureStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => null);

      final settings = await repository.loadSettings();
      // If 'commit' is a valid shortcut key in defaults, it should be overridden
      if (SettingsModel.defaultShortcuts.containsKey('commit')) {
        expect(settings.keyboardShortcuts['commit'], 'Ctrl+Shift+C');
      }
    });

    test('falls back to google when aiProvider is unknown', () async {
      SharedPreferences.setMockInitialValues({
        'ai_provider': 'unknown_provider',
      });
      when(() => mockSecureStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => null);

      final settings = await repository.loadSettings();
      expect(settings.aiProvider, AIProvider.google);
    });

    test('falls back to standard when commitStyle is unknown', () async {
      SharedPreferences.setMockInitialValues({
        'commit_style': 'unknown_style',
      });
      when(() => mockSecureStorage.read(key: any(named: 'key')))
          .thenAnswer((_) async => null);

      final settings = await repository.loadSettings();
      expect(settings.commitStyle, CommitStyle.standard);
    });
  });

  group('SettingsRepository.saveSettings', () {
    test('saves all fields to SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          )).thenAnswer((_) async {});
      when(() => mockSecureStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});

      const settings = SettingsModel(
        themeMode: 'Dark',
        openLastProject: false,
        autoCommit: true,
        autoPush: true,
        autoPushInterval: '1 hour',
        notifyBeforeAutoPush: false,
        notifyAfterAutoPush: false,
        diffTruncationLevel: 'High',
        apiConfigs: [
          ApiKeyConfig(key: 'test-key', provider: AIProvider.google),
        ],
        aiProvider: AIProvider.openai,
        fontSize: 'Large',
        watcherMode: 'All Open Tabs',
        checkForUpdates: false,
        isPro: true,
        commitStyle: CommitStyle.conventional,
        customCommitPrompt: 'custom prompt',
        keyboardShortcuts: {'commit': 'Ctrl+Enter'},
      );

      await repository.saveSettings(settings);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), 'Dark');
      expect(prefs.getBool('open_last_project'), false);
      expect(prefs.getBool('auto_commit'), true);
      expect(prefs.getBool('auto_push'), true);
      expect(prefs.getString('auto_push_interval'), '1 hour');
      expect(prefs.getBool('notify_before_auto_push'), false);
      expect(prefs.getBool('notify_after_auto_push'), false);
      expect(prefs.getString('diff_truncation_level'), 'High');
      expect(prefs.getString('font_size'), 'Large');
      expect(prefs.getString('watcher_mode'), 'All Open Tabs');
      expect(prefs.getBool('check_for_updates'), false);
      expect(prefs.getBool('is_pro'), true);
      expect(prefs.getString('commit_style'), 'conventional');
      expect(prefs.getString('custom_commit_prompt'), 'custom prompt');
      expect(prefs.getString('ai_provider'), 'openai');
    });

    test('saves apiConfigs to secure storage as JSON', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          )).thenAnswer((_) async {});
      when(() => mockSecureStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});

      const settings = SettingsModel(
        apiConfigs: [
          ApiKeyConfig(key: 'key1', provider: AIProvider.google),
          ApiKeyConfig(key: 'key2', provider: AIProvider.openai),
        ],
      );

      await repository.saveSettings(settings);

      final captured = verify(() => mockSecureStorage.write(
            key: 'api_configs',
            value: captureAny(named: 'value'),
          )).captured;
      expect(captured, isNotEmpty);
      final decoded = jsonDecode(captured.last as String);
      expect(decoded, isList);
      expect(decoded.length, 2);
    });

    test('deletes old migration keys after saving', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          )).thenAnswer((_) async {});
      when(() => mockSecureStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});

      await repository.saveSettings(const SettingsModel());

      verify(() => mockSecureStorage.delete(key: 'api_key')).called(1);
      verify(() => mockSecureStorage.delete(key: 'openai_api_key')).called(1);
    });

    test('handles secure storage write error', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          )).thenThrow(Exception('Write failed'));
      when(() => mockSecureStorage.deleteAll())
          .thenAnswer((_) async {});

      // Should not throw - handles error gracefully
      await repository.saveSettings(const SettingsModel());
    });

    test('saves keyboard shortcuts with prefix', () async {
      SharedPreferences.setMockInitialValues({});
      when(() => mockSecureStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          )).thenAnswer((_) async {});
      when(() => mockSecureStorage.delete(key: any(named: 'key')))
          .thenAnswer((_) async {});

      const settings = SettingsModel(
        keyboardShortcuts: {'commit': 'Ctrl+Enter', 'push': 'Ctrl+P'},
      );

      await repository.saveSettings(settings);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('shortcut_commit'), 'Ctrl+Enter');
      expect(prefs.getString('shortcut_push'), 'Ctrl+P');
    });
  });

  group('SettingsRepository.clearAllData', () {
    test('clears prefs and secure storage', () async {
      SharedPreferences.setMockInitialValues({
        'theme_mode': 'Dark',
        'has_seen_onboarding': true,
      });
      when(() => mockSecureStorage.deleteAll())
          .thenAnswer((_) async {});

      await repository.clearAllData();

      final prefs = await SharedPreferences.getInstance();
      // Theme should be cleared
      expect(prefs.getString('theme_mode'), isNull);
      // Onboarding should be preserved
      expect(prefs.getBool('has_seen_onboarding'), true);
      verify(() => mockSecureStorage.deleteAll()).called(1);
    });

    test('preserves onboarding flag', () async {
      SharedPreferences.setMockInitialValues({
        'has_seen_onboarding': true,
        'auto_push': true,
      });
      when(() => mockSecureStorage.deleteAll())
          .thenAnswer((_) async {});

      await repository.clearAllData();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('has_seen_onboarding'), true);
      expect(prefs.getBool('auto_push'), isNull);
    });

    test('preserves false onboarding flag', () async {
      SharedPreferences.setMockInitialValues({
        'has_seen_onboarding': false,
      });
      when(() => mockSecureStorage.deleteAll())
          .thenAnswer((_) async {});

      await repository.clearAllData();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('has_seen_onboarding'), false);
    });
  });

  group('SettingsRepository.getHasSeenOnboarding', () {
    test('returns false when not set', () async {
      SharedPreferences.setMockInitialValues({});
      final result = await repository.getHasSeenOnboarding();
      expect(result, false);
    });

    test('returns true when set', () async {
      SharedPreferences.setMockInitialValues({
        'has_seen_onboarding': true,
      });
      final result = await repository.getHasSeenOnboarding();
      expect(result, true);
    });
  });

  group('SettingsRepository.setHasSeenOnboarding', () {
    test('stores value in SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      await repository.setHasSeenOnboarding(true);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('has_seen_onboarding'), true);
    });

    test('can set to false', () async {
      SharedPreferences.setMockInitialValues({
        'has_seen_onboarding': true,
      });
      await repository.setHasSeenOnboarding(false);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('has_seen_onboarding'), false);
    });
  });
}
