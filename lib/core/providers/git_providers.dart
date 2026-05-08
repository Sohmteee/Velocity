import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velocity/core/config/paywall_config.dart';
import 'package:velocity/core/services/auto_commit_service.dart';
import 'package:velocity/core/services/gemini_service.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/openai_service.dart';
import 'package:velocity/core/services/git_service.dart';
import 'package:velocity/core/services/watcher_service.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/domain/models/github_repo.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';
import 'package:velocity/features/auth/presentation/providers/auth_provider.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

Project? _tryDecodeProject(String value) {
  if (value.trim().isEmpty) return null;

  try {
    final decoded = jsonDecode(value);
    if (decoded is Map) {
      return Project.fromJson(Map<String, dynamic>.from(decoded));
    }
  } catch (e) {
    debugPrint('Skipping invalid saved project entry: $e');
  }

  return null;
}

final gitServiceProvider = Provider<GitService>((ref) {
  return GitService();
});

final geminiServiceProvider = Provider<GeminiService>((ref) {
  return GeminiService();
});

final openaiServiceProvider = Provider<OpenAIService>((ref) {
  return OpenAIService();
});

final autoCommitServiceProvider = Provider<AutoCommitService>((ref) {
  final gitService = ref.watch(gitServiceProvider);
  final geminiService = ref.watch(geminiServiceProvider);
  final openaiService = ref.watch(openaiServiceProvider);

  final service = AutoCommitService(
    ref,
    gitService,
    geminiService,
    openaiService,
  );

  // Listen to git commits to stop timer
  final commitSub = gitService.onCommit.listen((path) {
    service.onCommit(path);
  });

  // Listen to watcher events
  final watcherService = ref.watch(watcherServiceProvider);
  final watcherSub = watcherService.events.listen((eventPath) {
    // Ignore .git changes for auto-commit
    if (eventPath.contains('.git') || eventPath.contains(r'\.git')) return;

    // Find which project this event belongs to
    final tabs = ref.read(projectTabsProvider);
    for (final project in tabs) {
      if (eventPath.startsWith(project.path)) {
        service.onProjectChange(project.path);
        break;
      }
    }

    // Also check active tab if not in tabs list (though it should be)
    final activeTab = ref.read(activeTabPathProvider);
    if (activeTab != null && eventPath.startsWith(activeTab)) {
      service.onProjectChange(activeTab);
    }
  });

  ref.onDispose(() {
    commitSub.cancel();
    watcherSub.cancel();
  });

  return service;
});

final pushTimerExpirationsProvider = StreamProvider<Map<String, DateTime>>((
  ref,
) {
  final service = ref.watch(autoCommitServiceProvider);
  return service.timerExpirationsStream;
});

final pushCountdownProvider = StreamProvider.family<String?, String>((
  ref,
  path,
) async* {
  // Re-emit whenever the expiration Changes
  final expirations = ref.watch(pushTimerExpirationsProvider).value ?? {};
  final expiration = expirations[path];

  if (expiration == null) {
    yield null;
    return;
  }

  while (true) {
    final now = DateTime.now();
    final remaining = expiration.difference(now);

    if (remaining.isNegative) {
      yield null;
      break;
    }

    final minutes = remaining.inMinutes;
    final seconds = remaining.inSeconds % 60;

    final minStr = minutes == 1 ? 'min' : 'mins';
    final secStr = seconds == 1 ? 'sec' : 'secs';

    if (minutes > 0) {
      yield 'Pushing in $minutes $minStr $seconds $secStr';
    } else {
      yield 'Pushing in $seconds $secStr';
    }

    await Future.delayed(const Duration(seconds: 1));
  }
});

final recentCommitsProvider =
    FutureProvider.family<List<Map<String, String>>, String>((ref, path) async {
      // Keep alive to avoid re-fetching on every widget rebuild
      ref.keepAlive();
      final gitService = ref.watch(gitServiceProvider);
      return await gitService.getRecentCommits(path);
    });

final projectWatcherProvider = StreamProvider.family<String, String>((
  ref,
  projectPath,
) {
  final watcherService = ref.watch(watcherServiceProvider);
  return watcherService.events.where(
    (eventPath) => eventPath.startsWith(projectPath),
  );
});

final projectStatusProvider = FutureProvider.family<List<String>, String>((
  ref,
  path,
) async {
  ref.keepAlive();
  // Don't watch projectWatcherProvider here - it causes infinite rebuild loops
  // Instead, rely on explicit invalidation when files change
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getStatus(path);
});

final diffStatsProvider = FutureProvider.family<Map<String, dynamic>, String>((
  ref,
  path,
) async {
  ref.keepAlive();
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getDiffStats(path);
});

final trackedFilesProvider = FutureProvider.family<List<String>, String>((
  ref,
  path,
) async {
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getTrackedFiles(path);
});

final contributorStatsProvider =
    FutureProvider.family<List<Map<String, String>>, String>((ref, path) async {
  ref.keepAlive();
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getContributorStats(path);
});

final mostChangedFilesProvider =
    FutureProvider.family<List<Map<String, String>>, String>((ref, path) async {
  ref.keepAlive();
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getMostChangedFiles(path);
});

final currentBranchProvider = FutureProvider.family<String, String>((
  ref,
  path,
) async {
  ref.keepAlive();
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getCurrentBranch(path);
});

final remoteUrlProvider = FutureProvider.family<String?, String>((
  ref,
  path,
) async {
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getRemote(path);
});

/// Extracts the GitHub username (repo owner) from the remote URL
final repoOwnerUsernameProvider = FutureProvider.family<String?, String>((
  ref,
  path,
) async {
  final remoteUrl = await ref.watch(remoteUrlProvider(path).future);
  if (remoteUrl == null) return null;

  // Handle formats:
  // - https://github.com/username/repo.git
  // - git@github.com:username/repo.git
  final httpsMatch = RegExp(r'github\.com[/:]([^/]+)/').firstMatch(remoteUrl);
  if (httpsMatch != null) {
    return httpsMatch.group(1);
  }
  return null;
});

/// Extracts the repo name from the remote URL
final repoNameProvider = FutureProvider.family<String?, String>((
  ref,
  path,
) async {
  final remoteUrl = await ref.watch(remoteUrlProvider(path).future);
  if (remoteUrl == null) return null;

  // Handle formats:
  // - https://github.com/username/repo.git
  // - git@github.com:username/repo.git
  final match = RegExp(r'github\.com[/:]([^/]+)/([^/]+?)(?:\.git)?$')
      .firstMatch(remoteUrl);
  if (match != null) {
    return match.group(2);
  }
  return null;
});

/// Builds a lookup map from git author name/email → GitHub login (username).
///
/// Sources (in priority order):
/// 1. The authenticated user's own profile — guaranteed correct mapping
/// 2. GitHub commits API — returns git identity + GitHub login for each commit
/// 3. Noreply email extraction — works without any API call
///
/// Returns a map like: {'Sohmtee': 'Sohmteee', 'sohmteecodes@gmail.com': 'Sohmteee'}
final githubContributorMapProvider =
    FutureProvider.family<Map<String, String>, String>((ref, path) async {
  ref.keepAlive();

  final Map<String, String> lookupMap = {};

  // 1. Use the authenticated user's profile — this is always correct
  final currentUser = ref.watch(currentUserProvider);
  if (currentUser != null && currentUser.githubProfileUrl != null) {
    // Extract username from profile URL: "https://github.com/Sohmteee" → "Sohmteee"
    final profileUrl = currentUser.githubProfileUrl!;
    final ghUsername = profileUrl.split('/').last;
    if (ghUsername.isNotEmpty) {
      // Map the user's display name and email to their GitHub username
      if (currentUser.displayName != null) {
        lookupMap[currentUser.displayName!] = ghUsername;
      }
      if (currentUser.email != null) {
        lookupMap[currentUser.email!] = ghUsername;
      }
      lookupMap[ghUsername] = ghUsername;
      lookupMap[ghUsername.toLowerCase()] = ghUsername;
    }
  }

  // 2. Try GitHub commits API — gives us direct name/email → login mappings
  final owner = await ref.watch(repoOwnerUsernameProvider(path).future);
  final repoName = await ref.watch(repoNameProvider(path).future);

  if (owner != null && repoName != null) {
    final apiService = ref.watch(gitHubApiServiceProvider);
    final apiMap = await apiService.getAuthorLoginMap(owner, repoName);
    // Don't overwrite the authenticated user's mapping
    for (final entry in apiMap.entries) {
      lookupMap.putIfAbsent(entry.key, () => entry.value);
    }
  }

  // 3. If still missing entries, fall back to noreply email extraction from git
  final gitService = ref.watch(gitServiceProvider);
  final localContributors = await gitService.getContributorStats(path);

  for (final local in localContributors) {
    final email = local['email'] ?? '';
    final name = local['name'] ?? '';

    if (!lookupMap.containsKey(name) &&
        email.contains('@users.noreply.github.com')) {
      final username =
          email.split('@').first.replaceAll(RegExp(r'^\d+\+'), '');
      lookupMap[name] = username;
      lookupMap[email] = username;
    }
  }

  return lookupMap;
});

final repoCreationDateProvider = FutureProvider.family<DateTime?, String>((
  ref,
  path,
) async {
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getRepoCreationDate(path);
});

// Sync status provider - tracks ahead/behind commits relative to remote
// NOTE: This does NOT fetch - it only reads local refs. Call fetchRemoteProvider first.
final syncStatusProvider = FutureProvider.family<Map<String, int>?, String>((
  ref,
  path,
) async {
  ref.keepAlive(); // Cache the result
  final gitService = ref.watch(gitServiceProvider);
  try {
    // Get current branch
    final branch = await gitService.getCurrentBranch(path);

    // Get ahead/behind counts using existing local refs
    final result = await gitService.runGitCommand([
      'rev-list',
      '--left-right',
      '--count',
      '$branch...origin/$branch',
    ], path);

    final parts = result.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return {
        'ahead': int.tryParse(parts[0]) ?? 0,
        'behind': int.tryParse(parts[1]) ?? 0,
      };
    }
    return {'ahead': 0, 'behind': 0};
  } catch (e) {
    debugPrint('SyncStatus Error: $e');
    return null;
  }
});

/// Explicit fetch provider - call this only when user requests sync
/// or periodically (every 60 seconds max)
final fetchRemoteProvider = FutureProvider.family<void, String>((
  ref,
  path,
) async {
  final gitService = ref.watch(gitServiceProvider);
  try {
    await gitService.runGitCommand(['fetch', 'origin'], path);
    // After fetch, invalidate sync status to show new ahead/behind
    ref.invalidate(syncStatusProvider(path));
  } catch (e) {
    debugPrint('Fetch Error: $e');
  }
});

final commitActivityProvider = FutureProvider.family<Map<String, int>, String>((
  ref,
  path,
) async {
  ref.keepAlive(); // Cache - this is expensive to compute
  // Don't watch recentCommitsProvider - rely on explicit invalidation
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getCommitActivity(path);
});

final totalCommitCountProvider = FutureProvider.family<int, String>((
  ref,
  path,
) async {
  ref.keepAlive(); // Cache - rarely changes
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getTotalCommitCount(path);
});

// ============================================================
// STASH AND BRANCH PROVIDERS
// ============================================================

/// Provider for stash list
final stashListProvider =
    FutureProvider.family<List<Map<String, String>>, String>((ref, path) async {
      final gitService = ref.watch(gitServiceProvider);
      return await gitService.stashList(path);
    });

/// Provider for branch list (local and remote)
final branchListProvider =
    FutureProvider.family<Map<String, List<String>>, String>((ref, path) async {
      final gitService = ref.watch(gitServiceProvider);
      return await gitService.listBranches(path);
    });

final sortedProjectsProvider = FutureProvider<List<Project>>((ref) async {
  ref.keepAlive(); // Cache results to avoid re-sorting on every rebuild
  final projects = ref.watch(recentProjectsProvider);

  // Fetch commit dates in batches of 3 to avoid thundering herd
  final results = <MapEntry<Project, DateTime>>[];
  for (var i = 0; i < projects.length; i += 3) {
    final batch = projects.skip(i).take(3);
    final batchResults = await Future.wait(batch.map((project) async {
      try {
        final commits = await ref
            .watch(recentCommitsProvider(project.path).future)
            .timeout(
              const Duration(seconds: 5),
              onTimeout: () => <Map<String, String>>[],
            );
        final date = commits.isNotEmpty && commits.first['date'] != null
            ? DateTime.parse(commits.first['date']!)
            : DateTime.fromMillisecondsSinceEpoch(0);
        return MapEntry(project, date);
      } catch (_) {
        return MapEntry(project, DateTime.fromMillisecondsSinceEpoch(0));
      }
    }));
    results.addAll(batchResults);
  }

  results.sort((a, b) => b.value.compareTo(a.value));
  return results.map((e) => e.key).toList();
});

// Recent Projects Management
class RecentProjectsNotifier extends Notifier<List<Project>> {
  static const String _recentKey = 'recent_projects_history';

  @override
  List<Project> build() {
    _loadRecent();
    return [];
  }

  Future<void> _loadRecent() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = prefs.getStringList(_recentKey) ?? [];
    final projects = jsonList
        .map(_tryDecodeProject)
        .whereType<Project>()
        .toList();

    // Filter out non-existent paths and non-git repos
    state = projects.where((p) {
      final dir = Directory(p.path);
      final gitDir = Directory('${p.path}/.git');
      return dir.existsSync() && gitDir.existsSync();
    }).toList();

    // If we filtered any out, save the clean list
    if (state.length != jsonList.length) {
      _saveRecent();
    }
  }

  Future<void> _saveRecent() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = state
        .map((project) => jsonEncode(project.toJson()))
        .toList();
    await prefs.setStringList(_recentKey, jsonList);
  }

  void add(Project project) {
    // Remove if exists to bump to top (start of list for recent)
    // Actually, for "recent", we usually want the newest at the top (index 0)
    // or we can just append and let the sorter handle it.
    // But let's keep a simple list where index 0 is most recent added.

    // Remove existing
    final filtered = state.where((p) => p.path != project.path).toList();

    // Add to start
    state = [project, ...filtered];

    // Limit to, say, 20 recent projects to keep it clean
    if (state.length > 20) {
      state = state.sublist(0, 20);
    }

    _saveRecent();
  }

  void remove(String path) {
    state = state.where((p) => p.path != path).toList();
    _saveRecent();
  }
}

final recentProjectsProvider =
    NotifierProvider<RecentProjectsNotifier, List<Project>>(() {
      return RecentProjectsNotifier();
    });

// Tab Management
class ProjectTabsNotifier extends Notifier<List<Project>> {
  static const String _tabsKey = 'open_project_tabs';

  @override
  List<Project> build() {
    _loadTabs();
    return [];
  }

  Future<void> _loadTabs() async {
    final prefs = await SharedPreferences.getInstance();
    final tabsJson = prefs.getStringList(_tabsKey) ?? [];
    final projects = tabsJson
        .map(_tryDecodeProject)
        .whereType<Project>()
        .toList();

    // Filter out non-existent paths and non-git repos
    state = projects.where((p) {
      final dir = Directory(p.path);
      final gitDir = Directory('${p.path}/.git');
      return dir.existsSync() && gitDir.existsSync();
    }).toList();

    // If we filtered any out, save the clean list
    if (state.length != tabsJson.length) {
      _saveTabs();
    }
  }

  Future<void> _saveTabs() async {
    final prefs = await SharedPreferences.getInstance();
    final tabsJson = state
        .map((project) => jsonEncode(project.toJson()))
        .toList();
    await prefs.setStringList(_tabsKey, tabsJson);
  }

  bool addTab(Project project) {
    // If already exists, just activate it without moving position
    if (state.any((p) => p.path == project.path)) {
      _saveTabs();
      return true;
    }

    // Check limits for new tabs
    final settings = ref.read(settingsProvider);
    final maxTabs = isProUnlocked(settings) ? 10 : 3;

    if (state.length >= maxTabs) {
      return false;
    }

    state = [...state, project];
    _saveTabs();
    return true;
  }

  bool isLimitReached() {
    final settings = ref.read(settingsProvider);
    final maxTabs = isProUnlocked(settings) ? 10 : 3;
    return state.length >= maxTabs;
  }

  void removeOldest() {
    if (state.isNotEmpty) {
      state = state.sublist(1);
      _saveTabs();
    }
  }

  void closeTab(String path) {
    state = state.where((p) => p.path != path).toList();
    _saveTabs();
  }

  void setTabs(List<Project> tabs) {
    state = tabs;
    _saveTabs();
  }
}

final projectTabsProvider =
    NotifierProvider<ProjectTabsNotifier, List<Project>>(() {
      return ProjectTabsNotifier();
    });

class ActiveTabPathNotifier extends Notifier<String?> {
  static const String _activeTabKey = 'active_tab_path';

  @override
  String? build() {
    _loadActiveTab();
    return null;
  }

  Future<void> _loadActiveTab() async {
    final prefs = await SharedPreferences.getInstance();
    // Check if we should open last project
    final openLast = prefs.getBool('open_last_project') ?? true;
    if (!openLast) {
      state = null;
      return;
    }
    final path = prefs.getString(_activeTabKey);

    if (path != null && !Directory(path).existsSync()) {
      // Path no longer exists
      state = null;
      await prefs.remove(_activeTabKey);
    } else if (path != null) {
      state = path;
      // Also set the dashboard tab to project so Home isn't highlighted
      ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.project);
    } else {
      state = null;
    }
  }

  Future<void> set(String? path) async {
    state = path;
    final prefs = await SharedPreferences.getInstance();
    if (path != null) {
      await prefs.setString(_activeTabKey, path);
    } else {
      await prefs.remove(_activeTabKey);
    }
  }
}

final activeTabPathProvider = NotifierProvider<ActiveTabPathNotifier, String?>(
  () {
    return ActiveTabPathNotifier();
  },
);

class DashboardTabNotifier extends Notifier<DashboardTab> {
  @override
  DashboardTab build() {
    return DashboardTab.home;
  }

  void setTab(DashboardTab tab) {
    state = tab;
  }
}

final dashboardTabProvider =
    NotifierProvider<DashboardTabNotifier, DashboardTab>(() {
      return DashboardTabNotifier();
    });

class CloneScreenArguments {
  final String? initialUrl;
  final GitHubRepo? selectedRepo;

  CloneScreenArguments({this.initialUrl, this.selectedRepo});
}

class CloneScreenArgumentsNotifier extends Notifier<CloneScreenArguments?> {
  @override
  CloneScreenArguments? build() {
    return null;
  }

  void set(CloneScreenArguments? args) {
    state = args;
  }
}

final cloneScreenArgumentsProvider =
    NotifierProvider<CloneScreenArgumentsNotifier, CloneScreenArguments?>(() {
      return CloneScreenArgumentsNotifier();
    });

class AddProjectTriggerNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void trigger() {
    state++;
  }
}

final addProjectTriggerProvider =
    NotifierProvider<AddProjectTriggerNotifier, int>(() {
      return AddProjectTriggerNotifier();
    });

// Watcher Management
final watcherServiceProvider = Provider<WatcherService>((ref) {
  final service = WatcherService();
  ref.onDispose(() => service.dispose());
  return service;
});

final watcherManagerProvider = NotifierProvider<WatcherManagerNotifier, void>(
  () {
    return WatcherManagerNotifier();
  },
);

class WatcherManagerNotifier extends Notifier<void> {
  @override
  void build() {
    final watcherService = ref.watch(watcherServiceProvider);
    final settings = ref.watch(settingsProvider);
    final tabs = ref.watch(projectTabsProvider);
    final activeTab = ref.watch(activeTabPathProvider);

    // Determine which paths should be watched
    final Set<String> desiredPaths = {};

    if (settings.watcherMode == 'All Open Tabs') {
      for (final project in tabs) {
        desiredPaths.add(project.path);
      }
    } else {
      // Active Tab Only
      if (activeTab != null) {
        desiredPaths.add(activeTab);
      }
    }

    // Start watching
    for (final path in desiredPaths) {
      if (Directory(path).existsSync()) {
        watcherService.watch(path);
      } else {
        debugPrint('WatcherManager: Skipping non-existent path: $path');
      }
    }

    // Cleanup on dispose (when dependencies change or app closes)
    ref.onDispose(() {
      for (final path in desiredPaths) {
        watcherService.stopWatching(path);
      }
    });
  }
}
