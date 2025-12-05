import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/settings/data/repositories/settings_repository.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository();
});

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsModel>(
  SettingsNotifier.new,
);

class SettingsScrollTriggerNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) {
    state = value;
  }
}

final settingsScrollTriggerProvider =
    NotifierProvider<SettingsScrollTriggerNotifier, bool>(
      SettingsScrollTriggerNotifier.new,
    );

class SettingsNotifier extends Notifier<SettingsModel> {
  late SettingsRepository _repository;
  final Completer<void> _initCompleter = Completer<void>();

  Future<void> get ensureInitialized => _initCompleter.future;

  @override
  SettingsModel build() {
    _repository = ref.watch(settingsRepositoryProvider);
    _loadSettings();

    // Listen to Auth changes to sync Premium status from backend
    ref.listen(authServiceProvider.select((s) => s.currentUser), (prev, next) {
      if (next != null && next.isPremium != state.isPremium) {
        debugPrint(
          'Syncing Premium Status from User: ${next.isPremium} (Local was: ${state.isPremium})',
        );
        setIsPremium(next.isPremium);
      }
    });

    return const SettingsModel();
  }

  Future<void> _loadSettings() async {
    final settings = await _repository.loadSettings();
    state = settings;
    if (!_initCompleter.isCompleted) _initCompleter.complete();

    debugPrint('Settings loaded. API Key length: ${state.apiKey.length}');
  }

  Future<void> setTheme(String theme) async {
    state = state.copyWith(themeMode: theme);
    await _repository.saveSettings(state);
  }

  Future<void> setOpenLastProject(bool value) async {
    state = state.copyWith(openLastProject: value);
    await _repository.saveSettings(state);
  }

  Future<void> setAutoCommit(bool value) async {
    state = state.copyWith(autoCommit: value);
    await _repository.saveSettings(state);
  }

  Future<void> setAutoCommitInterval(String value) async {
    state = state.copyWith(autoCommitInterval: value);
    await _repository.saveSettings(state);
  }

  Future<void> setNotifyBeforeAutoCommit(bool value) async {
    state = state.copyWith(notifyBeforeAutoCommit: value);
    await _repository.saveSettings(state);
  }

  Future<void> setDiffTruncationLevel(String value) async {
    state = state.copyWith(diffTruncationLevel: value);
    await _repository.saveSettings(state);
  }

  Future<void> setApiKey(String value) async {
    debugPrint('Setting API Key. Length: ${value.length}');
    state = state.copyWith(apiKey: value);
    await _repository.saveSettings(state);
  }

  Future<void> setFontSize(String value) async {
    state = state.copyWith(fontSize: value);
    await _repository.saveSettings(state);
  }

  Future<void> setWatcherMode(String value) async {
    state = state.copyWith(watcherMode: value);
    await _repository.saveSettings(state);
  }

  Future<void> setCheckForUpdates(bool value) async {
    state = state.copyWith(checkForUpdates: value);
    await _repository.saveSettings(state);
  }

  Future<void> setIsPremium(bool value) async {
    var newState = state.copyWith(isPremium: value);

    if (!value) {
      // Downgrading to free: Reset premium settings to free defaults

      // 1. Reset Diff Truncation Level if > Medium
      if (['High', 'Very High', 'Max'].contains(newState.diffTruncationLevel)) {
        newState = newState.copyWith(diffTruncationLevel: 'Medium');
      }

      // 2. Reset Watcher Mode if 'All Open Tabs'
      if (newState.watcherMode == 'All Open Tabs') {
        newState = newState.copyWith(watcherMode: 'Active Tab Only');
      }

      // 3. Reset Commit Style if not Standard
      if (newState.commitStyle != CommitStyle.standard) {
        newState = newState.copyWith(commitStyle: CommitStyle.standard);
      }
    }

    state = newState;
    await _repository.saveSettings(state);

    // Sync to Firestore
    try {
      await ref.read(authServiceProvider).updatePremiumStatus(value);
    } catch (e) {
      debugPrint('Failed to sync premium status: $e');
    }
  }

  Future<void> setCommitStyle(CommitStyle value) async {
    state = state.copyWith(commitStyle: value);
    await _repository.saveSettings(state);
  }

  Future<void> setCustomCommitPrompt(String value) async {
    state = state.copyWith(customCommitPrompt: value);
    await _repository.saveSettings(state);
  }

  Future<void> clearAllData() async {
    await _repository.clearAllData();
    state = const SettingsModel();
  }
}
