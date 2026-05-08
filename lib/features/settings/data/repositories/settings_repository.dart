import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

class SettingsRepository {
  static const String _themeKey = 'theme_mode';
  static const String _openLastProjectKey = 'open_last_project';
  static const String _autoCommitKey = 'auto_commit';
  static const String _autoPushKey = 'auto_push';
  static const String _autoPushIntervalKey = 'auto_push_interval';
  static const String _notifyBeforeAutoPushKey = 'notify_before_auto_push';
  static const String _notifyAfterAutoPushKey = 'notify_after_auto_push';
  static const String _diffTruncationLevelKey = 'diff_truncation_level';
  static const String _apiConfigsKey = 'api_configs';
  static const String _apiKeyKey = 'api_key'; // For migration
  static const String _openAiApiKeyKey = 'openai_api_key'; // For migration
  static const String _aiProviderKey = 'ai_provider';
  static const String _fontSizeKey = 'font_size';
  static const String _watcherModeKey = 'watcher_mode';
  static const String _checkForUpdatesKey = 'check_for_updates';
  static const String _hasSeenOnboardingKey = 'has_seen_onboarding';
  static const String _isProKey = 'is_pro';
  static const String _commitStyleKey = 'commit_style';
  static const String _customCommitPromptKey = 'custom_commit_prompt';
  static const String _testRunnerViewKey = 'test_runner_view';
  static const String _keyboardShortcutsPrefix = 'shortcut_';

  final FlutterSecureStorage _secureStorage;
  
  SettingsRepository(this._secureStorage);

  Future<SettingsModel> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    List<ApiKeyConfig> apiConfigs = [];

    try {
      final configsJson = await _secureStorage.read(key: _apiConfigsKey);
      if (configsJson != null && configsJson.trim().isNotEmpty) {
        final decoded = jsonDecode(configsJson);
        if (decoded is List) {
          apiConfigs = decoded
              .whereType<Map>()
              .map((e) => ApiKeyConfig.fromJson(Map<String, dynamic>.from(e)))
              .where((config) => config.key.trim().isNotEmpty)
              .toList();
        }
      } else {
        // Migration logic
        final oldGeminiKey = await _secureStorage.read(key: _apiKeyKey) ?? '';
        final oldOpenAiKey =
            await _secureStorage.read(key: _openAiApiKeyKey) ?? '';

        if (oldGeminiKey.isNotEmpty) {
          // Handle multi-key string migration if it was stored that way
          final keys = oldGeminiKey
              .split(RegExp(r'[,\n]'))
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty);
          for (final key in keys) {
            apiConfigs.add(ApiKeyConfig(key: key, provider: AIProvider.google));
          }
        }
        if (oldOpenAiKey.isNotEmpty) {
          apiConfigs.add(
            ApiKeyConfig(key: oldOpenAiKey, provider: AIProvider.openai),
          );
        }
      }
    } catch (e) {
      debugPrint('Error reading from secure storage: $e');
      try {
        await _secureStorage.deleteAll();
      } catch (_) {}
    }

    // Load AI Provider
    final aiProviderString = prefs.getString(_aiProviderKey) ?? 'google';
    final aiProvider = AIProvider.values.firstWhere(
      (e) => e.name == aiProviderString,
      orElse: () => AIProvider.google,
    );

    // Load Commit Style
    final commitStyleString = prefs.getString(_commitStyleKey) ?? 'standard';
    final commitStyle = CommitStyle.values.firstWhere(
      (e) => e.name == commitStyleString,
      orElse: () => CommitStyle.standard,
    );

    // Load keyboard shortcuts
    final keyboardShortcuts = <String, String>{};
    keyboardShortcuts.addAll(SettingsModel.defaultShortcuts);
    for (final key in SettingsModel.defaultShortcuts.keys) {
      final savedValue = prefs.getString('$_keyboardShortcutsPrefix$key');
      if (savedValue != null) {
        keyboardShortcuts[key] = savedValue;
      }
    }

    return SettingsModel(
      themeMode: prefs.getString(_themeKey) ?? 'System',
      openLastProject: prefs.getBool(_openLastProjectKey) ?? true,
      autoCommit: prefs.getBool(_autoCommitKey) ?? false,
      autoPush: prefs.getBool(_autoPushKey) ?? false,
      autoPushInterval: prefs.getString(_autoPushIntervalKey) ?? '15 Minutes',
      notifyBeforeAutoPush: prefs.getBool(_notifyBeforeAutoPushKey) ?? true,
      notifyAfterAutoPush: prefs.getBool(_notifyAfterAutoPushKey) ?? true,
      diffTruncationLevel: prefs.getString(_diffTruncationLevelKey) ?? 'Medium',
      apiConfigs: apiConfigs,
      aiProvider: aiProvider,
      fontSize: prefs.getString(_fontSizeKey) ?? 'Medium',
      watcherMode: prefs.getString(_watcherModeKey) ?? 'Active Tab Only',
      checkForUpdates: prefs.getBool(_checkForUpdatesKey) ?? true,
      isPro: prefs.getBool(_isProKey) ?? false,
      commitStyle: commitStyle,
      customCommitPrompt: prefs.getString(_customCommitPromptKey) ?? '',
      testRunnerView: prefs.getString(_testRunnerViewKey) ?? 'stream',
      keyboardShortcuts: keyboardShortcuts,
    );
  }

  Future<bool> getHasSeenOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_hasSeenOnboardingKey) ?? false;
  }

  Future<void> setHasSeenOnboarding(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hasSeenOnboardingKey, value);
  }

  Future<void> saveSettings(SettingsModel settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, settings.themeMode);
    await prefs.setBool(_openLastProjectKey, settings.openLastProject);
    await prefs.setBool(_autoCommitKey, settings.autoCommit);
    await prefs.setBool(_autoPushKey, settings.autoPush);
    await prefs.setString(_autoPushIntervalKey, settings.autoPushInterval);
    await prefs.setBool(
      _notifyBeforeAutoPushKey,
      settings.notifyBeforeAutoPush,
    );
    await prefs.setBool(_notifyAfterAutoPushKey, settings.notifyAfterAutoPush);
    await prefs.setString(
      _diffTruncationLevelKey,
      settings.diffTruncationLevel,
    );
    await prefs.setString(_fontSizeKey, settings.fontSize);
    await prefs.setString(_watcherModeKey, settings.watcherMode);
    await prefs.setBool(_checkForUpdatesKey, settings.checkForUpdates);
    await prefs.setBool(_isProKey, settings.isPro);
    await prefs.setString(_commitStyleKey, settings.commitStyle.name);
    await prefs.setString(_customCommitPromptKey, settings.customCommitPrompt);
    await prefs.setString(_testRunnerViewKey, settings.testRunnerView);
    await prefs.setString(_aiProviderKey, settings.aiProvider.name);

    // Save keyboard shortcuts
    for (final entry in settings.keyboardShortcuts.entries) {
      await prefs.setString(
        '$_keyboardShortcutsPrefix${entry.key}',
        entry.value,
      );
    }

    final configsJson = jsonEncode(
      settings.apiConfigs.map((e) => e.toJson()).toList(),
    );

    try {
      await _secureStorage.write(key: _apiConfigsKey, value: configsJson);

      // Clean up old keys if they exist
      await _secureStorage.delete(key: _apiKeyKey);
      await _secureStorage.delete(key: _openAiApiKeyKey);
    } catch (e) {
      debugPrint('Error writing to secure storage: $e');
      try {
        await _secureStorage.deleteAll();
        await _secureStorage.write(key: _apiConfigsKey, value: configsJson);
      } catch (_) {}
    }
  }

  Future<void> clearAllData() async {
    final prefs = await SharedPreferences.getInstance();
    final hasSeenOnboarding = prefs.getBool(_hasSeenOnboardingKey) ?? false;

    await prefs.clear();
    await _secureStorage.deleteAll();
    await prefs.setBool(_hasSeenOnboardingKey, hasSeenOnboarding);
  }
}
