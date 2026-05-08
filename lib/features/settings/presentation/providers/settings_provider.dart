import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/secure_storage_service.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/auth/domain/models/user_model.dart';
import 'package:velocity/features/settings/data/repositories/settings_repository.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return SettingsRepository(storage);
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

/// Which settings tab to open (0=General, 1=AI, 2=Shortcuts, 3=About).
/// Set before navigating to settings to land on a specific tab.
class SettingsTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void set(int value) {
    state = value;
  }
}

final settingsTabProvider = NotifierProvider<SettingsTabNotifier, int>(
  SettingsTabNotifier.new,
);

class SettingsNotifier extends Notifier<SettingsModel> {
  late SettingsRepository _repository;
  final Completer<void> _initCompleter = Completer<void>();
  StreamSubscription<User?>? _authSubscription;

  Future<void> get ensureInitialized => _initCompleter.future;

  @override
  SettingsModel build() {
    _repository = ref.watch(settingsRepositoryProvider);
    _loadSettings();

    // Listen to Auth stream changes to sync Pro status from backend
    // We use the stream directly since the AuthService provider doesn't rebuild on user changes
    final authService = ref.read(authServiceProvider);
    _authSubscription = authService.authStateChanges.listen((user) {
      // Don't react to auth changes until settings have loaded from storage.
      // Otherwise, the default isPro:false triggers a false "downgrade" cascade.
      if (!_initCompleter.isCompleted) return;

      debugPrint(
        'Settings: Auth stream changed. user: ${user?.displayName}, isPro: ${user?.isPro}, state.isPro: ${state.isPro}',
      );
      if (user == null) {
        // User logged out or unauthenticated - reset to free features
        if (state.isPro) {
          debugPrint(
            'Settings: User logged out - resetting Pro status to false',
          );
          setIsPro(false);
        }
      } else if (user.isPro != state.isPro) {
        // User is authenticated - sync Pro status from Firestore
        debugPrint(
          'Settings: Syncing Pro Status from stream: ${user.isPro} (Local was: ${state.isPro})',
        );
        setIsPro(user.isPro);
      }
    });

    // Cancel subscription when provider is disposed
    ref.onDispose(() {
      _authSubscription?.cancel();
    });

    return const SettingsModel();
  }

  Future<void> _loadSettings() async {
    final settings = await _repository.loadSettings();
    state = settings;
    if (!_initCompleter.isCompleted) _initCompleter.complete();

    debugPrint('Settings loaded. API Key configs: ${state.apiConfigs.length}');

    // After loading, sync isPro from current auth user (in case auth loaded first)
    _syncProStatusFromAuth();
  }

  /// Syncs the isPro status from the current authenticated user
  /// If no user is authenticated, resets to free (isPro = false)
  void _syncProStatusFromAuth() {
    if (!_initCompleter.isCompleted) return;
    final currentUser = ref.read(authServiceProvider).currentUser;
    debugPrint(
      'Settings: Checking current auth user for isPro sync. User: ${currentUser?.displayName}, isPro: ${currentUser?.isPro}',
    );

    if (currentUser == null) {
      // No authenticated user - ensure we're on free features
      if (state.isPro) {
        debugPrint(
          'Settings: No authenticated user - resetting isPro to false',
        );
        setIsPro(false);
      }
    } else if (currentUser.isPro != state.isPro) {
      debugPrint(
        'Settings: Syncing isPro from auth: ${currentUser.isPro} (was: ${state.isPro})',
      );
      setIsPro(currentUser.isPro);
    }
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

  Future<void> setAutoPush(bool value) async {
    state = state.copyWith(autoPush: value);
    await _repository.saveSettings(state);
  }

  Future<void> setAutoPushInterval(String value) async {
    state = state.copyWith(autoPushInterval: value);
    await _repository.saveSettings(state);
  }

  Future<void> setNotifyBeforeAutoPush(bool value) async {
    state = state.copyWith(notifyBeforeAutoPush: value);
    await _repository.saveSettings(state);
  }

  Future<void> setNotifyAfterAutoPush(bool value) async {
    state = state.copyWith(notifyAfterAutoPush: value);
    await _repository.saveSettings(state);
  }

  Future<void> setDiffTruncationLevel(String value) async {
    state = state.copyWith(diffTruncationLevel: value);
    await _repository.saveSettings(state);
  }

  Future<void> setApiConfigs(List<ApiKeyConfig> configs) async {
    debugPrint('Updating API Key configs. Count: ${configs.length}');
    state = state.copyWith(apiConfigs: configs);
    await _repository.saveSettings(state);
  }

  Future<void> reorderApiConfigs(int oldIndex, int newIndex) async {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final List<ApiKeyConfig> configs = List.from(state.apiConfigs);
    if (oldIndex >= 0 && oldIndex < configs.length) {
      final ApiKeyConfig item = configs.removeAt(oldIndex);
      configs.insert(newIndex, item);
      state = state.copyWith(apiConfigs: configs);
      await _repository.saveSettings(state);
    }
  }

  Future<void> setAiProvider(AIProvider value) async {
    debugPrint('Setting AI Provider to: ${value.name}');
    state = state.copyWith(aiProvider: value);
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

  Future<void> setTestRunnerView(String value) async {
    state = state.copyWith(testRunnerView: value);
    await _repository.saveSettings(state);
  }

  Future<void> setIsPro(bool value) async {
    debugPrint(
      'setIsPro called with value: $value (current state.isPro: ${state.isPro})',
    );
    var newState = state.copyWith(isPro: value);

    if (!value) {
      // Downgrading to free: Reset pro settings to free defaults
      debugPrint('Downgrading to free - resetting pro settings...');

      // 1. Reset Diff Truncation Level if > Medium (Medium is highest free option)
      if (['High', 'Very High', 'Max'].contains(newState.diffTruncationLevel)) {
        debugPrint(
          'Resetting diffTruncationLevel from ${newState.diffTruncationLevel} to Medium',
        );
        newState = newState.copyWith(diffTruncationLevel: 'Medium');
      }

      // 2. Reset Watcher Mode if 'All Open Tabs' (Active Tab Only is free option)
      if (newState.watcherMode == 'All Open Tabs') {
        debugPrint(
          'Resetting watcherMode from All Open Tabs to Active Tab Only',
        );
        newState = newState.copyWith(watcherMode: 'Active Tab Only');
      }

      // 3. Reset Commit Style if not Standard (Standard is free option)
      if (newState.commitStyle != CommitStyle.standard) {
        debugPrint(
          'Resetting commitStyle from ${newState.commitStyle} to Standard',
        );
        newState = newState.copyWith(commitStyle: CommitStyle.standard);
      }

      debugPrint(
        'Downgrade complete. New settings: diffTruncation=${newState.diffTruncationLevel}, watcherMode=${newState.watcherMode}, commitStyle=${newState.commitStyle}',
      );
    }

    state = newState;
    await _repository.saveSettings(state);

    // Sync to Firestore
    try {
      await ref.read(authServiceProvider).updateProStatus(value);
    } catch (e) {
      debugPrint('Failed to sync pro status: $e');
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

  Future<void> setAutoFixGitOwnership(bool value) async {
    state = state.copyWith(autoFixGitOwnership: value);
    await _repository.saveSettings(state);
  }

  Future<void> setKeyboardShortcuts(Map<String, String> shortcuts) async {
    state = state.copyWith(keyboardShortcuts: shortcuts);
    await _repository.saveSettings(state);
  }

  Future<void> clearAllData() async {
    await _repository.clearAllData();
    state = const SettingsModel();
  }
}
