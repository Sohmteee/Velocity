import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';
import 'package:velocity/features/dashboard/presentation/screens/all_projects_screen.dart';
import 'package:velocity/features/dashboard/presentation/screens/clone_repository_screen.dart';
import 'package:velocity/features/dashboard/presentation/screens/connect_to_github_screen.dart';
import 'package:velocity/features/dashboard/presentation/screens/project_screen.dart';
import 'package:velocity/features/dashboard/presentation/widgets/home_dashboard.dart';
import 'package:velocity/features/dashboard/presentation/widgets/project_sidebar.dart';
import 'package:velocity/features/settings/presentation/screens/settings_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  @override
  Widget build(BuildContext context) {
    final activeTabPath = ref.watch(activeTabPathProvider);
    final tabs = ref.watch(projectTabsProvider);
    final selectedIndex = ref.watch(dashboardIndexProvider);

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

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
          _pickProjectFolder();
        },
        const SingleActivator(LogicalKeyboardKey.comma, control: true): () {
          ref.read(dashboardIndexProvider.notifier).setIndex(2);
          ref.read(activeTabPathProvider.notifier).set(null);
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: context.semanticColors.background,
          body: Row(
            children: [
              // Sidebar
              ProjectSidebar(
                selectedIndex: selectedIndex,
                onItemSelected: (index) {
                  ref.read(dashboardIndexProvider.notifier).setIndex(index);
                  if (index == 0 || index == 1) {
                    // Clear active tab when going to Home/All Projects
                    ref.read(activeTabPathProvider.notifier).set(null);
                  }
                },
                onSettings: () {
                  ref.read(dashboardIndexProvider.notifier).setIndex(2);
                  ref.read(activeTabPathProvider.notifier).set(null);
                },
              ),

              // Main Content
              Expanded(
                child: Column(
                  children: [
                    // Content Area
                    Expanded(
                      child: _buildContent(
                        selectedProject,
                        tabs,
                        selectedIndex,
                      ),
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
    int selectedIndex,
  ) {
    if (selectedProject != null) {
      return ProjectScreen(project: selectedProject);
    }

    final recentProjects = ref.watch(recentProjectsProvider);

    switch (selectedIndex) {
      case 0: // Home
        return HomeDashboard(
          recentProjects: recentProjects,
          onProjectSelected: (project) {
            _openProject(project);
          },
          onNewProject: _pickProjectFolder,
          onFileDropped: _addProject,
          onViewAll: () {
            ref.read(dashboardIndexProvider.notifier).setIndex(1);
          },
          onConnectGitHub: () {
            ref.read(dashboardIndexProvider.notifier).setIndex(3);
          },
        );
      case 1: // All Projects
        return AllProjectsScreen(
          onNewProject: _pickProjectFolder,
          onProjectSelected: (project) {
            _openProject(project);
          },
          onConnectGitHub: () {
            ref.read(dashboardIndexProvider.notifier).setIndex(3);
          },
        );
      case 2: // Settings
        return const SettingsScreen();
      case 3: // GitHub Repos
        return ConnectToGithubScreen(
          onBack: () {
            ref
                .read(dashboardIndexProvider.notifier)
                .setIndex(1); // Back to All Projects
          },
        );
      case 4: // Clone Repository
        final args = ref.watch(cloneScreenArgumentsProvider);
        return CloneRepositoryScreen(
          initialUrl: args?.initialUrl,
          selectedRepo: args?.selectedRepo,
          onBack: () {
            // Reset arguments and go back to previous screen (likely Connect to GitHub or Home)
            ref.read(cloneScreenArgumentsProvider.notifier).set(null);
            // Default to Connect to GitHub for now, or we could track previous index
            ref.read(dashboardIndexProvider.notifier).setIndex(3);
          },
        );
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
    final name = p.basename(path);
    final newProject = Project(path: path, name: name, isActive: true);

    // Add to tabs and set as active
    ref.read(projectTabsProvider.notifier).addTab(newProject);
    ref.read(activeTabPathProvider.notifier).set(path);
    ref.read(recentProjectsProvider.notifier).add(newProject);
    ref.read(dashboardIndexProvider.notifier).setIndex(-1);
  }

  void _openProject(Project project) {
    // Add to tabs if not exists (handled by notifier) and set as active
    ref.read(projectTabsProvider.notifier).addTab(project);
    ref.read(activeTabPathProvider.notifier).set(project.path);
    ref.read(recentProjectsProvider.notifier).add(project);
    ref.read(dashboardIndexProvider.notifier).setIndex(-1);
  }
}
