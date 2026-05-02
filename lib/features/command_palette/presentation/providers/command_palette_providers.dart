import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/providers/ui_providers.dart';
import 'package:velocity/features/command_palette/domain/models/palette_command.dart';
import 'package:velocity/features/command_palette/domain/utils/fuzzy_match.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

// ---------------------------------------------------------------------------
// State providers
// ---------------------------------------------------------------------------

final commandPaletteQueryProvider = StateProvider<String>((ref) => '');

/// Set this to a command ID string to delegate an action to ProjectScreen
/// (e.g. 'commit', 'createBranch'). ProjectScreen listens and resets to null.
final commandPaletteActionProvider = StateProvider<String?>((ref) => null);

// ---------------------------------------------------------------------------
// Command registry
// ---------------------------------------------------------------------------

final commandRegistryProvider = Provider<List<PaletteCommand>>((ref) {
  final activeTabPath = ref.watch(activeTabPathProvider);
  final tabs = ref.watch(projectTabsProvider);
  final shortcuts =
      ref.watch(settingsProvider.select((s) => s.keyboardShortcuts));
  final themeMode =
      ref.watch(settingsProvider.select((s) => s.themeMode));

  final commands = <PaletteCommand>[];

  // -- Navigation commands (always available) --------------------------------

  commands.addAll([
    PaletteCommand(
      id: 'nav.home',
      label: 'Go to Home',
      category: CommandCategory.navigation,
      icon: Icons.home_outlined,
      execute: (ref, _) {
        ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.home);
        ref.read(activeTabPathProvider.notifier).set(null);
      },
    ),
    PaletteCommand(
      id: 'nav.allProjects',
      label: 'Go to All Projects',
      category: CommandCategory.navigation,
      icon: Icons.folder_outlined,
      execute: (ref, _) {
        ref
            .read(dashboardTabProvider.notifier)
            .setTab(DashboardTab.allProjects);
        ref.read(activeTabPathProvider.notifier).set(null);
      },
    ),
    PaletteCommand(
      id: 'nav.settings',
      label: 'Go to Settings',
      category: CommandCategory.navigation,
      shortcutLabel: shortcuts['openSettings'],
      icon: Icons.settings_outlined,
      execute: (ref, _) {
        ref
            .read(dashboardTabProvider.notifier)
            .setTab(DashboardTab.settings);
        ref.read(activeTabPathProvider.notifier).set(null);
      },
    ),
    PaletteCommand(
      id: 'nav.notifications',
      label: 'Go to Notifications',
      category: CommandCategory.navigation,
      icon: Icons.notifications_outlined,
      execute: (ref, _) {
        ref
            .read(dashboardTabProvider.notifier)
            .setTab(DashboardTab.notifications);
        ref.read(activeTabPathProvider.notifier).set(null);
      },
    ),
    PaletteCommand(
      id: 'nav.profile',
      label: 'Go to Profile',
      category: CommandCategory.navigation,
      icon: Icons.person_outlined,
      execute: (ref, _) {
        ref
            .read(dashboardTabProvider.notifier)
            .setTab(DashboardTab.profile);
        ref.read(activeTabPathProvider.notifier).set(null);
      },
    ),
  ]);

  // "Switch to: <project>" entries
  for (var i = 0; i < tabs.length; i++) {
    final project = tabs[i];
    final shortcut = i < 9
        ? 'Shift+${i + 1}'
        : i == 9
            ? 'Shift+0'
            : null;
    commands.add(
      PaletteCommand(
        id: 'nav.project.${project.path}',
        label: 'Switch to: ${project.name}',
        category: CommandCategory.navigation,
        shortcutLabel: shortcut,
        icon: Icons.source_outlined,
        execute: (ref, _) {
          ref.read(activeTabPathProvider.notifier).set(project.path);
          ref
              .read(dashboardTabProvider.notifier)
              .setTab(DashboardTab.project);
        },
      ),
    );
  }

  // -- Git commands (only when a project is active) --------------------------

  if (activeTabPath != null) {
    final remoteUrl =
        ref.watch(remoteUrlProvider(activeTabPath)).valueOrNull;
    final branchMap =
        ref.watch(branchListProvider(activeTabPath)).valueOrNull;

    commands.addAll([
      PaletteCommand(
        id: 'git.stageAll',
        label: 'Stage All Changes',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['stageAll'],
        icon: Icons.add_circle_outline,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'stageAll',
      ),
      PaletteCommand(
        id: 'git.commit',
        label: 'Commit Changes',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['commit'],
        icon: Icons.check_circle_outline,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'commit',
      ),
      PaletteCommand(
        id: 'git.undoCommit',
        label: 'Undo Last Commit',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['undoCommit'],
        icon: Icons.undo,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'undoCommit',
      ),
      PaletteCommand(
        id: 'git.stash',
        label: 'Stash Changes',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['stash'],
        icon: Icons.archive_outlined,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state = 'stash',
      ),
      PaletteCommand(
        id: 'git.unstash',
        label: 'Unstash (Pop Stash)',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['unstash'],
        icon: Icons.unarchive_outlined,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'unstash',
      ),
      PaletteCommand(
        id: 'git.refresh',
        label: 'Refresh Project',
        category: CommandCategory.git,
        shortcutLabel: 'Ctrl+R',
        icon: Icons.refresh,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'refresh',
      ),
      PaletteCommand(
        id: 'git.createBranch',
        label: 'Create Branch',
        category: CommandCategory.git,
        icon: Icons.alt_route,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'createBranch',
      ),
    ]);

    // Push / Pull — only when a remote is configured
    if (remoteUrl != null) {
      commands.addAll([
        PaletteCommand(
          id: 'git.push',
          label: 'Push to Remote',
          category: CommandCategory.git,
          shortcutLabel: shortcuts['push'],
          icon: Icons.upload_outlined,
          execute: (ref, _) =>
              ref.read(commandPaletteActionProvider.notifier).state = 'push',
        ),
        PaletteCommand(
          id: 'git.pull',
          label: 'Pull from Remote',
          category: CommandCategory.git,
          icon: Icons.download_outlined,
          execute: (ref, _) =>
              ref.read(commandPaletteActionProvider.notifier).state = 'pull',
        ),
      ]);
    }

    // "Switch Branch: <name>" entries
    final localBranches =
        (branchMap?['local'] as List<String>?) ?? <String>[];
    for (final branch in localBranches) {
      commands.add(
        PaletteCommand(
          id: 'git.switchBranch.$branch',
          label: 'Switch Branch: $branch',
          category: CommandCategory.git,
          icon: Icons.alt_route,
          execute: (ref, _) {
            ref.read(commandPaletteActionProvider.notifier).state =
                'switchBranch:$branch';
          },
        ),
      );
    }
  }

  // -- App commands (always available) ---------------------------------------

  commands.addAll([
    PaletteCommand(
      id: 'app.newProject',
      label: 'New Project',
      category: CommandCategory.app,
      shortcutLabel: shortcuts['newProject'],
      icon: Icons.create_new_folder_outlined,
      execute: (ref, _) =>
          ref.read(addProjectTriggerProvider.notifier).trigger(),
    ),
    PaletteCommand(
      id: 'app.cloneRepo',
      label: 'Clone Repository',
      category: CommandCategory.app,
      icon: Icons.cloud_download_outlined,
      execute: (ref, _) {
        ref
            .read(dashboardTabProvider.notifier)
            .setTab(DashboardTab.cloneRepo);
        ref.read(activeTabPathProvider.notifier).set(null);
      },
    ),
    PaletteCommand(
      id: 'app.toggleSidebar',
      label: 'Toggle Sidebar',
      category: CommandCategory.app,
      icon: Icons.side_navigation_outlined,
      execute: (ref, _) =>
          ref.read(sidebarCollapsedProvider.notifier).toggle(),
    ),
    PaletteCommand(
      id: 'app.toggleTheme',
      label: 'Toggle Theme (current: $themeMode)',
      category: CommandCategory.app,
      icon: Icons.dark_mode_outlined,
      execute: (ref, _) {
        final current =
            ref.read(settingsProvider.select((s) => s.themeMode));
        final next = switch (current) {
          'Light' => 'Dark',
          'Dark' => 'System',
          _ => 'Light',
        };
        ref.read(settingsProvider.notifier).setTheme(next);
      },
    ),
  ]);

  return commands;
});

// ---------------------------------------------------------------------------
// Filtered commands — fuzzy-matched and sorted
// ---------------------------------------------------------------------------

typedef FilteredCommand = ({PaletteCommand command, FuzzyMatchResult match});

final filteredCommandsProvider = Provider<List<FilteredCommand>>((ref) {
  final query = ref.watch(commandPaletteQueryProvider);
  final commands = ref.watch(commandRegistryProvider);

  if (query.isEmpty) {
    // Show all commands grouped by category (navigation first, then git, then app)
    return commands
        .map((c) => (command: c, match: const FuzzyMatchResult(0, [])))
        .toList();
  }

  final results = <FilteredCommand>[];
  for (final cmd in commands) {
    final result = fuzzyMatch(query, cmd.label);
    if (result != null) {
      results.add((command: cmd, match: result));
    }
  }

  // Sort by score descending
  results.sort((a, b) => b.match.score.compareTo(a.match.score));

  return results;
});
