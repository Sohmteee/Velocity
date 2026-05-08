enum CommitStyle { standard, emoji, conventional, detailed, custom }

enum AIProvider { google, openai }

class ApiKeyConfig {
  final String key;
  final AIProvider provider;

  const ApiKeyConfig({
    required this.key,
    required this.provider,
  });

  Map<String, dynamic> toJson() => {
    'key': key,
    'provider': provider.name,
  };

  factory ApiKeyConfig.fromJson(Map<String, dynamic> json) {
    return ApiKeyConfig(
      key: json['key'] as String,
      provider: AIProvider.values.firstWhere(
        (e) => e.name == json['provider'],
        orElse: () => AIProvider.google,
      ),
    );
  }

  ApiKeyConfig copyWith({
    String? key,
    AIProvider? provider,
  }) {
    return ApiKeyConfig(
      key: key ?? this.key,
      provider: provider ?? this.provider,
    );
  }
}

class SettingsModel {
  final String themeMode;
  final bool openLastProject;
  final bool autoCommit;
  final bool autoPush;
  final String autoPushInterval;
  final bool notifyBeforeAutoPush;
  final bool notifyAfterAutoPush;
  final String diffTruncationLevel;
  final List<ApiKeyConfig> apiConfigs;
  final AIProvider aiProvider;
  final String fontSize;
  final String watcherMode; // 'Active Tab Only' or 'All Open Tabs'
  final bool checkForUpdates;
  final bool isPro;
  final CommitStyle commitStyle;
  final String customCommitPrompt;
  final bool autoFixGitOwnership;
  final String testRunnerView; // 'stream' or 'parsed'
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
    'newProject': 'Ctrl+N',
    'openSettings': 'Ctrl+,',
    'commandPalette': 'F1',
    'fileExplorer': 'Ctrl+B',
    'repoStats': 'Ctrl+Shift+R',
    'codeReview': 'Ctrl+Shift+A',
    'ciCd': 'Ctrl+Shift+I',
    'pullRequests': 'Ctrl+Shift+O',
    'issues': 'Ctrl+Shift+J',
    'conflicts': 'Ctrl+Shift+M',
    'keyboardShortcuts': 'Ctrl+K',
    'runTests': 'Ctrl+Shift+T',
  };

  const SettingsModel({
    this.themeMode = 'System',
    this.openLastProject = true,
    this.autoCommit = false,
    this.autoPush = false,
    this.autoPushInterval = '15 Minutes',
    this.notifyBeforeAutoPush = true,
    this.notifyAfterAutoPush = true,
    this.diffTruncationLevel = 'Medium',
    this.apiConfigs = const [],
    this.aiProvider = AIProvider.google,
    this.fontSize = 'Medium',
    this.watcherMode = 'Active Tab Only',
    this.checkForUpdates = true,
    this.isPro = false,
    this.commitStyle = CommitStyle.standard,
    this.customCommitPrompt = '',
    this.autoFixGitOwnership = false,
    this.testRunnerView = 'stream',
    this.keyboardShortcuts = defaultShortcuts,
  });

  SettingsModel copyWith({
    String? themeMode,
    bool? openLastProject,
    bool? autoCommit,
    bool? autoPush,
    String? autoPushInterval,
    bool? notifyBeforeAutoPush,
    bool? notifyAfterAutoPush,
    String? diffTruncationLevel,
    List<ApiKeyConfig>? apiConfigs,
    AIProvider? aiProvider,
    String? fontSize,
    String? watcherMode,
    bool? checkForUpdates,
    bool? isPro,
    CommitStyle? commitStyle,
    String? customCommitPrompt,
    bool? autoFixGitOwnership,
    String? testRunnerView,
    Map<String, String>? keyboardShortcuts,
  }) {
    return SettingsModel(
      themeMode: themeMode ?? this.themeMode,
      openLastProject: openLastProject ?? this.openLastProject,
      autoCommit: autoCommit ?? this.autoCommit,
      autoPush: autoPush ?? this.autoPush,
      autoPushInterval: autoPushInterval ?? this.autoPushInterval,
      notifyBeforeAutoPush: notifyBeforeAutoPush ?? this.notifyBeforeAutoPush,
      notifyAfterAutoPush: notifyAfterAutoPush ?? this.notifyAfterAutoPush,
      diffTruncationLevel: diffTruncationLevel ?? this.diffTruncationLevel,
      apiConfigs: apiConfigs ?? this.apiConfigs,
      aiProvider: aiProvider ?? this.aiProvider,
      fontSize: fontSize ?? this.fontSize,
      watcherMode: watcherMode ?? this.watcherMode,
      checkForUpdates: checkForUpdates ?? this.checkForUpdates,
      isPro: isPro ?? this.isPro,
      commitStyle: commitStyle ?? this.commitStyle,
      customCommitPrompt: customCommitPrompt ?? this.customCommitPrompt,
      autoFixGitOwnership: autoFixGitOwnership ?? this.autoFixGitOwnership,
      testRunnerView: testRunnerView ?? this.testRunnerView,
      keyboardShortcuts: keyboardShortcuts ?? this.keyboardShortcuts,
    );
  }
}
