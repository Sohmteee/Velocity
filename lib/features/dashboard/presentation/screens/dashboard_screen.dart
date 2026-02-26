import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/keyboard_shortcuts_service.dart';
import 'package:velocity/core/services/update_service.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';
import 'package:velocity/features/dashboard/presentation/screens/all_projects_screen.dart';
import 'package:velocity/features/dashboard/presentation/screens/clone_repository_screen.dart';
import 'package:velocity/features/dashboard/presentation/screens/connect_to_github_screen.dart';
import 'package:velocity/features/dashboard/presentation/screens/project_screen.dart';
import 'package:velocity/features/dashboard/presentation/widgets/home_dashboard.dart';
import 'package:velocity/features/dashboard/presentation/widgets/project_sidebar.dart';
import 'package:velocity/features/dashboard/presentation/widgets/tab_limit_warning_dialog.dart';
import 'package:velocity/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:velocity/features/profile/presentation/screens/profile_screen.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';
import 'package:velocity/features/settings/presentation/screens/settings_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    // Check for updates after the first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateService().checkForUpdates(context, ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeTabPath = ref.watch(activeTabPathProvider);
    final tabs = ref.watch(projectTabsProvider);
    final selectedTab = ref.watch(dashboardTabProvider);

    // Ensure WatcherManager is active
    ref.watch(watcherManagerProvider);

    ref.listen(addProjectTriggerProvider, (previous, next) {
      if (next > (previous ?? 0)) {
        _pickProjectFolder();
      }
    });

    // If there's an active tab, show the project screen
    final selectedProject = activeTabPath != null
        ? tabs.firstWhere(
            (p) => p.path == activeTabPath,
            orElse: () => Project(
              path: activeTabPath,
              name: p.basename(activeTabPath),
              isActive: true,
            ),
          )
        : null;

    final keyboardShortcuts = ref.watch(
      settingsProvider.select((s) => s.keyboardShortcuts),
    );

    Map<ShortcutActivator, VoidCallback> buildGlobalShortcuts() {
      final bindings = <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
          _pickProjectFolder();
        },
      };

      // Fallback default if not mapped otherwise
      bindings[const SingleActivator(
        LogicalKeyboardKey.comma,
        control: true,
      )] = () {
        ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.settings);
        ref.read(activeTabPathProvider.notifier).set(null);
      };

      // Apply customize shortcuts
      for (final entry in keyboardShortcuts.entries) {
        if (entry.key == 'openSettings') {
          final keySet = KeyboardShortcutsService.parseShortcut(entry.value);
          if (keySet != null) {
            bindings[keySet] = () {
              ref
                  .read(dashboardTabProvider.notifier)
                  .setTab(DashboardTab.settings);
              ref.read(activeTabPathProvider.notifier).set(null);
            };
          }
        }
      }

      return bindings;
    }

    return CallbackShortcuts(
      bindings: buildGlobalShortcuts(),
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: context.semanticColors.background,
          body: Row(
            children: [
              // Sidebar
              ProjectSidebar(
                selectedTab: selectedTab,
                onItemSelected: (tab) {
                  ref.read(dashboardTabProvider.notifier).setTab(tab);
                  if (tab == DashboardTab.home ||
                      tab == DashboardTab.allProjects ||
                      tab == DashboardTab.settings ||
                      tab == DashboardTab.notifications ||
                      tab == DashboardTab.profile) {
                    // Clear active tab when going to Home/All Projects/Settings/Notifications/Profile
                    ref.read(activeTabPathProvider.notifier).set(null);
                  }
                },
                onSettings: () {
                  ref
                      .read(dashboardTabProvider.notifier)
                      .setTab(DashboardTab.settings);
                  ref.read(activeTabPathProvider.notifier).set(null);
                },
              ),

              // Main Content
              Expanded(
                child: Column(
                  children: [
                    // Content Area
                    Expanded(
                      child: _buildContent(selectedProject, tabs, selectedTab),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    Project? selectedProject,
    List<Project> tabs,
    DashboardTab selectedTab,
  ) {
    if (selectedProject != null) {
      return ProjectScreen(
        key: ValueKey(selectedProject.path),
        project: selectedProject,
      );
    }

    final recentProjects = ref.watch(recentProjectsProvider);

    switch (selectedTab) {
      case DashboardTab.home: // Home
        return HomeDashboard(
          recentProjects: recentProjects,
          onProjectSelected: (project) {
            _openProject(project);
          },
          onNewProject: _pickProjectFolder,
          onFileDropped: _addProject,
          onViewAll: () {
            ref
                .read(dashboardTabProvider.notifier)
                .setTab(DashboardTab.allProjects);
          },
          onConnectGitHub: () {
            ref
                .read(dashboardTabProvider.notifier)
                .setTab(DashboardTab.githubRepos);
          },
        );
      case DashboardTab.allProjects: // All Projects
        return AllProjectsScreen(
          onNewProject: _pickProjectFolder,
          onProjectSelected: (project) {
            _openProject(project);
          },
          onConnectGitHub: () {
            ref
                .read(dashboardTabProvider.notifier)
                .setTab(DashboardTab.githubRepos);
          },
        );
      case DashboardTab.settings: // Settings
        return const SettingsScreen();
      case DashboardTab.githubRepos: // GitHub Repos
        return ConnectToGithubScreen(
          onBack: () {
            ref
                .read(dashboardTabProvider.notifier)
                .setTab(DashboardTab.allProjects); // Back to All Projects
          },
        );
      case DashboardTab.cloneRepo: // Clone Repository
        final args = ref.watch(cloneScreenArgumentsProvider);
        return CloneRepositoryScreen(
          initialUrl: args?.initialUrl,
          selectedRepo: args?.selectedRepo,
          onBack: () {
            // Reset arguments and go back to previous screen (likely Connect to GitHub or Home)
            ref.read(cloneScreenArgumentsProvider.notifier).set(null);
            // Default to Connect to GitHub for now, or we could track previous index
            ref
                .read(dashboardTabProvider.notifier)
                .setTab(DashboardTab.githubRepos);
          },
        );
      case DashboardTab.notifications:
        return const NotificationsScreen();
      case DashboardTab.profile:
        return const ProfileScreen();
      default:
        return const SizedBox.shrink();
    }
  }

  Future<void> _pickProjectFolder() async {
    final String? selectedDirectory = await FilePicker.platform
        .getDirectoryPath();
    if (selectedDirectory != null) {
      _addProject(selectedDirectory);
    }
  }

  void _addProject(String path) {
    _handleTabOpening(
      Project(path: path, name: p.basename(path), isActive: true),
    );
  }

  void _openProject(Project project) {
    _handleTabOpening(project);
  }

  Future<void> _handleTabOpening(Project project) async {
    final notifier = ref.read(projectTabsProvider.notifier);

    // First try to add ordinarily
    final success = notifier.addTab(project);

    if (success) {
      _activateProject(project);
    } else {
      // Limit reached, show dialog
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (context) => TabLimitWarningDialog(
          onCancel: () => Navigator.of(context).pop(),
          onConfirm: () {
            Navigator.of(context).pop();
            // Remove oldest and try again
            notifier.removeOldest();
            notifier.addTab(project);
            _activateProject(project);
          },
        ),
      );
    }
  }

  void _activateProject(Project project) {
    ref.read(activeTabPathProvider.notifier).set(project.path);
    ref.read(recentProjectsProvider.notifier).add(project);
    ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.project);
  }
}
