class SettingsModel {
  final String themeMode;
  final bool openLastProject;
  final bool autoCommit;
  final String nudgeInterval;
  final String diffTruncationLevel;
  final String apiKey;

  const SettingsModel({
    this.themeMode = 'Dark',
    this.openLastProject = true,
    this.autoCommit = false,
    this.nudgeInterval = '1 minute',
    this.diffTruncationLevel = 'Medium',
    this.apiKey = '',
  });

  SettingsModel copyWith({
    String? themeMode,
    bool? openLastProject,
    bool? autoCommit,
    String? nudgeInterval,
    String? diffTruncationLevel,
    String? apiKey,
  }) {
    return SettingsModel(
      themeMode: themeMode ?? this.themeMode,
      openLastProject: openLastProject ?? this.openLastProject,
      autoCommit: autoCommit ?? this.autoCommit,
      nudgeInterval: nudgeInterval ?? this.nudgeInterval,
      diffTruncationLevel: diffTruncationLevel ?? this.diffTruncationLevel,
      apiKey: apiKey ?? this.apiKey,
    );
  }
}
