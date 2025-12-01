class SettingsModel {
  final String themeMode;
  final bool openLastProject;
  final bool autoCommit;
  final String autoCommitInterval;
  final bool notifyBeforeAutoCommit;
  final String diffTruncationLevel;
  final String apiKey;
  final String fontSize;

  const SettingsModel({
    this.themeMode = 'Dark',
    this.openLastProject = true,
    this.autoCommit = false,
    this.autoCommitInterval = '1 minute',
    this.notifyBeforeAutoCommit = true,
    this.diffTruncationLevel = 'Medium',
    this.apiKey = '',
    this.fontSize = 'Small',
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
    );
  }
}
