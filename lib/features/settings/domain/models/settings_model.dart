class SettingsModel {
    this.autoCommit = false,
    this.autoCommitInterval = '15 Minutes',
    this.notifyBeforeAutoCommit = true,
    this.diffTruncationLevel = 'Medium',
    this.apiKey = '',
    this.fontSize = 'Medium',
    this.watcherMode = 'Active Tab Only',
    this.checkForUpdates = true,
  });

  SettingsModel copyWith({
    String? themeMode,
    bool? openLastProject,
    bool? autoCommit,
    String? autoCommitInterval,
    bool? notifyBeforeAutoCommit,
    String? diffTruncationLevel,
    String? apiKey,
    String? fontSize,
    String? watcherMode,
    bool? checkForUpdates,
  }) {
    return SettingsModel(
      themeMode: themeMode ?? this.themeMode,
      openLastProject: openLastProject ?? this.openLastProject,
      autoCommit: autoCommit ?? this.autoCommit,
      autoCommitInterval: autoCommitInterval ?? this.autoCommitInterval,
      notifyBeforeAutoCommit:
          notifyBeforeAutoCommit ?? this.notifyBeforeAutoCommit,
      diffTruncationLevel: diffTruncationLevel ?? this.diffTruncationLevel,
      apiKey: apiKey ?? this.apiKey,
      fontSize: fontSize ?? this.fontSize,
      watcherMode: watcherMode ?? this.watcherMode,
      checkForUpdates: checkForUpdates ?? this.checkForUpdates,
    );
  }
}
