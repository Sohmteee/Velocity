enum CommitStyle { standard, emoji, conventional, detailed, custom }

class SettingsModel {
  final String themeMode;
  final bool openLastProject;
  final bool autoCommit;
  final bool autoPush;
  final String autoPushInterval;
  final bool notifyBeforeAutoPush;
  final String diffTruncationLevel;
  final String apiKey;
  final String fontSize;
  final String watcherMode; // 'Active Tab Only' or 'All Open Tabs'
  final bool checkForUpdates;
  final bool isPro;
  final CommitStyle commitStyle;
  final String customCommitPrompt;
  final Map<String, String> keyboardShortcuts;

  /// Default keyboard shortcuts
  static const Map<String, String> defaultShortcuts = {
    'stageAll': 'Ctrl+S',
    'commit': 'Ctrl+Shift+C',
    'push': 'Ctrl+Shift+P',
    'undoCommit': 'Ctrl+Z',
    'stash': 'Ctrl+Shift+S',
    'unstash': 'Ctrl+Shift+U',
    'closeTab': 'Ctrl+W',
    'openSettings': 'Ctrl+,',
  };

  const SettingsModel({
    this.themeMode = 'System',
    this.openLastProject = true,
    this.autoCommit = false,
    this.autoPush = false,
    this.autoPushInterval = '15 Minutes',
    this.notifyBeforeAutoPush = true,
    this.diffTruncationLevel = 'Medium',
    this.apiKey = '',
    this.fontSize = 'Medium',
    this.watcherMode = 'Active Tab Only',
    this.checkForUpdates = true,
    this.isPro = false,
    this.commitStyle = CommitStyle.standard,
    this.customCommitPrompt = '',
    this.keyboardShortcuts = defaultShortcuts,
  });

  SettingsModel copyWith({
    String? themeMode,
    bool? openLastProject,
    bool? autoCommit,
    bool? autoPush,
    String? autoPushInterval,
    bool? notifyBeforeAutoPush,
    String? diffTruncationLevel,
    String? apiKey,
    String? fontSize,
    String? watcherMode,
    bool? checkForUpdates,
    bool? isPro,
    CommitStyle? commitStyle,
    String? customCommitPrompt,
    Map<String, String>? keyboardShortcuts,
  }) {
    return SettingsModel(
      themeMode: themeMode ?? this.themeMode,
      openLastProject: openLastProject ?? this.openLastProject,
      autoCommit: autoCommit ?? this.autoCommit,
      autoPush: autoPush ?? this.autoPush,
      autoPushInterval: autoPushInterval ?? this.autoPushInterval,
      notifyBeforeAutoPush: notifyBeforeAutoPush ?? this.notifyBeforeAutoPush,
      diffTruncationLevel: diffTruncationLevel ?? this.diffTruncationLevel,
      apiKey: apiKey ?? this.apiKey,
      fontSize: fontSize ?? this.fontSize,
      watcherMode: watcherMode ?? this.watcherMode,
      checkForUpdates: checkForUpdates ?? this.checkForUpdates,
      isPro: isPro ?? this.isPro,
      commitStyle: commitStyle ?? this.commitStyle,
      customCommitPrompt: customCommitPrompt ?? this.customCommitPrompt,
      keyboardShortcuts: keyboardShortcuts ?? this.keyboardShortcuts,
    );
  }
}
