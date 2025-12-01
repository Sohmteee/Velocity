import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:velocity/core/services/auto_commit_service.dart';
import 'package:velocity/core/services/gemini_service.dart';
import 'package:velocity/core/services/git_service.dart';
import 'package:velocity/features/dashboard/domain/models/github_repo.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';

final gitServiceProvider = Provider<GitService>((ref) {
  return GitService();
});

final geminiServiceProvider = Provider<GeminiService>((ref) {
  return GeminiService();
});

final autoCommitServiceProvider = Provider<AutoCommitService>((ref) {
  final service = AutoCommitService(ref);

  // Listen to git commits to stop timer
  final gitService = ref.watch(gitServiceProvider);
  final sub = gitService.onCommit.listen((path) {
    service.onCommit(path);
  });

  ref.onDispose(() {
    sub.cancel();
  });

  return service;
});

final recentCommitsProvider =
    FutureProvider.family<List<Map<String, String>>, String>((ref, path) async {
      final gitService = ref.watch(gitServiceProvider);
      return await gitService.getRecentCommits(path);
    });

final projectStatusProvider = FutureProvider.family<List<String>, String>((
  ref,
  path,
) async {
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getStatus(path);
});

final currentBranchProvider = FutureProvider.family<String, String>((
  ref,
  path,
) async {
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

final repoCreationDateProvider = FutureProvider.family<DateTime?, String>((
  ref,
  path,
) async {
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getRepoCreationDate(path);
});

final lastFetchDateProvider = FutureProvider.family<DateTime?, String>((
  ref,
  path,
) async {
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getLastFetchDate(path);
});

final syncStatusProvider = FutureProvider.family<Map<String, int>, String>((
  ref,
  path,
) async {
  final gitService = ref.watch(gitServiceProvider);
  return await gitService.getSyncStatus(path);
});

final commitActivityProvider =
    FutureProvider.family<Map<DateTime, int>, String>((ref, path) async {
      // Watch recentCommitsProvider to auto-refresh when commits change
      ref.watch(recentCommitsProvider(path));
      final gitService = ref.watch(gitServiceProvider);
      return await gitService.getCommitActivity(path);
    });

final sortedProjectsProvider = FutureProvider<List<Project>>((ref) async {
  final projects = ref.watch(recentProjectsProvider);
  final futures = projects.map((project) async {
    try {
      final commits = await ref.watch(
        recentCommitsProvider(project.path).future,
      );
      final date = commits.isNotEmpty && commits.first['date'] != null
          ? DateTime.parse(commits.first['date']!)
          : DateTime.fromMillisecondsSinceEpoch(0);
      return MapEntry(project, date);
    } catch (_) {
      return MapEntry(project, DateTime.fromMillisecondsSinceEpoch(0));
    }
  });

  final results = await Future.wait(futures);
  final sorted = results.toList()..sort((a, b) => b.value.compareTo(a.value));

  return sorted.map((e) => e.key).toList();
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
    state = jsonList.map((json) => Project.fromJson(jsonDecode(json))).toList();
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
    state = tabsJson.map((json) => Project.fromJson(jsonDecode(json))).toList();
  }

  Future<void> _saveTabs() async {
    final prefs = await SharedPreferences.getInstance();
    final tabsJson = state
        .map((project) => jsonEncode(project.toJson()))
        .toList();
    await prefs.setStringList(_tabsKey, tabsJson);
  }

  void addTab(Project project) {
    // Remove if exists to bump to end
    state = state.where((p) => p.path != project.path).toList();
    state = [...state, project];

    // Limit to 10 active tabs
    if (state.length > 10) {
      // Remove the oldest (first in list)
      state = state.sublist(1);
    }

    _saveTabs();
  }

  void closeTab(String path) {
    state = state.where((p) => p.path != path).toList();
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
    state = prefs.getString(_activeTabKey);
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

class DashboardIndexNotifier extends Notifier<int> {
  @override
  int build() {
    return 0;
  }

  void setIndex(int index) {
    state = index;
  }
}

final dashboardIndexProvider = NotifierProvider<DashboardIndexNotifier, int>(
  () {
    return DashboardIndexNotifier();
  },
);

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
