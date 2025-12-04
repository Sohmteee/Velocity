import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

class SettingsRepository {
  static const String _themeKey = 'theme_mode';
  static const String _openLastProjectKey = 'open_last_project';
  static const String _autoCommitKey = 'auto_commit';
  static const String _autoCommitIntervalKey = 'auto_commit_interval';
  static const String _notifyBeforeAutoCommitKey = 'notify_before_auto_commit';
  static const String _diffTruncationLevelKey = 'diff_truncation_level';
  static const String _apiKeyKey = 'api_key';
  static const String _fontSizeKey = 'font_size';
  static const String _watcherModeKey = 'watcher_mode';
  static const String _checkForUpdatesKey = 'check_for_updates';
  static const String _hasSeenOnboardingKey = 'has_seen_onboarding';
  static const String _isPremiumKey = 'is_premium';
  static const String _commitStyleKey = 'commit_style';
  static const String _customCommitPromptKey = 'custom_commit_prompt';

  final _secureStorage = const FlutterSecureStorage();

  Future<SettingsModel> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    String apiKey = '';

    try {
      apiKey = await _secureStorage.read(key: _apiKeyKey) ?? '';
    } catch (e) {
      // Fallback to shared preferences if secure storage fails
      debugPrint('Error reading from secure storage: $e');
      apiKey = prefs.getString(_apiKeyKey) ?? '';
    }

    // Load Commit Style
    final commitStyleString = prefs.getString(_commitStyleKey) ?? 'standard';
    final commitStyle = CommitStyle.values.firstWhere(
      (e) => e.name == commitStyleString,
      orElse: () => CommitStyle.standard,
    );

    return SettingsModel(
      themeMode: prefs.getString(_themeKey) ?? 'System',
      openLastProject: prefs.getBool(_openLastProjectKey) ?? true,
      autoCommit: prefs.getBool(_autoCommitKey) ?? false,
      autoCommitInterval:
          prefs.getString(_autoCommitIntervalKey) ?? '15 Minutes',
      notifyBeforeAutoCommit: prefs.getBool(_notifyBeforeAutoCommitKey) ?? true,
      diffTruncationLevel: prefs.getString(_diffTruncationLevelKey) ?? 'Medium',
      apiKey: apiKey,
      fontSize: prefs.getString(_fontSizeKey) ?? 'Medium',
      watcherMode: prefs.getString(_watcherModeKey) ?? 'Active Tab Only',
      checkForUpdates: prefs.getBool(_checkForUpdatesKey) ?? true,
      isPremium: prefs.getBool(_isPremiumKey) ?? false,
      commitStyle: commitStyle,
      customCommitPrompt: prefs.getString(_customCommitPromptKey) ?? '',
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
    await prefs.setString(_autoCommitIntervalKey, settings.autoCommitInterval);
    await prefs.setBool(
      _notifyBeforeAutoCommitKey,
      settings.notifyBeforeAutoCommit,
    );
    await prefs.setString(
      _diffTruncationLevelKey,
      settings.diffTruncationLevel,
    );
    await prefs.setString(_fontSizeKey, settings.fontSize);
    await prefs.setString(_watcherModeKey, settings.watcherMode);
    await prefs.setBool(_checkForUpdatesKey, settings.checkForUpdates);
    await prefs.setBool(_isPremiumKey, settings.isPremium);
    await prefs.setString(_commitStyleKey, settings.commitStyle.name);
    await prefs.setString(_customCommitPromptKey, settings.customCommitPrompt);

    try {
      await _secureStorage.write(key: _apiKeyKey, value: settings.apiKey);
    } catch (e) {
      // Fallback to shared preferences if secure storage fails
      debugPrint('Error writing to secure storage: $e');
      await prefs.setString(_apiKeyKey, settings.apiKey);
    }
  }

  Future<void> clearAllData() async {
    final prefs = await SharedPreferences.getInstance();

    // Preserve onboarding flag
    final hasSeenOnboarding = prefs.getBool(_hasSeenOnboardingKey) ?? false;

    await prefs.clear();
    await _secureStorage.deleteAll();

    // Restore onboarding flag
    await prefs.setBool(_hasSeenOnboardingKey, hasSeenOnboarding);
  }
}
