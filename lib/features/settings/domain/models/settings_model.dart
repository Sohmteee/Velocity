enum CommitStyle { standard, emoji, conventional, detailed, custom }

class SettingsModel {
  final String themeMode;
  final bool openLastProject;
  final bool autoCommit;
  final String autoCommitInterval;
  final bool notifyBeforeAutoCommit;
  final String diffTruncationLevel;
  final String apiKey;
  final String fontSize;
  final String watcherMode; // 'Active Tab Only' or 'All Open Tabs'
  final bool checkForUpdates;
  final bool isPremium;
  final CommitStyle commitStyle;
  final String customCommitPrompt;

  const SettingsModel({
    this.themeMode = 'System',
    this.openLastProject = true,
    this.autoCommit = false,
    this.autoCommitInterval = '15 Minutes',
    this.notifyBeforeAutoCommit = true,
    this.diffTruncationLevel = 'Medium',
    this.apiKey = '',
    this.fontSize = 'Medium',
    this.watcherMode = 'Active Tab Only',
    this.checkForUpdates = true,
    this.isPremium = false,
    this.commitStyle = CommitStyle.standard,
    this.customCommitPrompt = '',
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
    bool? isPremium,
    CommitStyle? commitStyle,
    String? customCommitPrompt,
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
      isPremium: isPremium ?? this.isPremium,
      commitStyle: commitStyle ?? this.commitStyle,
      customCommitPrompt: customCommitPrompt ?? this.customCommitPrompt,
    );
  }
}
