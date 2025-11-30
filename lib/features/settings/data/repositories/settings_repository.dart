import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:gitpilot/features/settings/domain/models/settings_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsRepository {
  static const String _themeKey = 'theme_mode';
  static const String _openLastProjectKey = 'open_last_project';
  static const String _autoCommitKey = 'auto_commit';
  static const String _nudgeIntervalKey = 'nudge_interval';
  static const String _apiKeyKey = 'api_key';

  final _secureStorage = const FlutterSecureStorage();

  Future<SettingsModel> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    String apiKey = '';

    try {
      apiKey = await _secureStorage.read(key: _apiKeyKey) ?? '';
    } catch (e) {
      // Fallback to shared preferences if secure storage fails
      // ignore: avoid_print
      print('Error reading from secure storage: $e');
      apiKey = prefs.getString(_apiKeyKey) ?? '';
    }

    return SettingsModel(
      themeMode: prefs.getString(_themeKey) ?? 'Dark',
      openLastProject: prefs.getBool(_openLastProjectKey) ?? true,
      autoCommit: prefs.getBool(_autoCommitKey) ?? false,
      nudgeInterval: prefs.getString(_nudgeIntervalKey) ?? '1 minute',
      apiKey: apiKey,
    );
  }

  Future<void> saveSettings(SettingsModel settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, settings.themeMode);
    await prefs.setBool(_openLastProjectKey, settings.openLastProject);
    await prefs.setBool(_autoCommitKey, settings.autoCommit);
    await prefs.setString(_nudgeIntervalKey, settings.nudgeInterval);

    try {
      await _secureStorage.write(key: _apiKeyKey, value: settings.apiKey);
    } catch (e) {
      // Fallback to shared preferences if secure storage fails
      // ignore: avoid_print
      print('Error writing to secure storage: $e');
      await prefs.setString(_apiKeyKey, settings.apiKey);
    }
  }
}
