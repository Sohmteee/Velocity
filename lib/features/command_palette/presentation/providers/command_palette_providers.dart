import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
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

class RecentCommandsNotifier extends StateNotifier<List<String>> {
  RecentCommandsNotifier() : super([]);

  void addCommand(String id) {
    state = [
      id,
      ...state.where((e) => e != id)
    ].take(5).toList();
  }
}

final recentCommandsProvider = StateNotifierProvider<RecentCommandsNotifier, List<String>>(
  (ref) => RecentCommandsNotifier(),
);

// ---------------------------------------------------------------------------
// Command registry
// ---------------------------------------------------------------------------

final commandRegistryProvider = Provider<List<PaletteCommand>>((ref) {
  final activeTabPath = ref.watch(activeTabPathProvider);
  final tabs = ref.watch(projectTabsProvider);
  final shortcuts = ref.watch(
    settingsProvider.select((s) => s.keyboardShortcuts),
  );
  final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));

  final commands = <PaletteCommand>[];

  // -- Navigation commands (always available) --------------------------------

  commands.addAll([
    PaletteCommand(
      id: 'nav.home',
      label: 'Go to Home',
      category: CommandCategory.navigation,
      icon: Iconsax.home_1_copy,
      execute: (ref, _) {
        ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.home);
        ref.read(activeTabPathProvider.notifier).set(null);
      },
    ),
    PaletteCommand(
      id: 'nav.allProjects',
      label: 'Go to All Projects',
      category: CommandCategory.navigation,
      icon: Iconsax.folder_2_copy,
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
      icon: Iconsax.setting_2_copy,
      execute: (ref, _) {
        ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.settings);
        ref.read(activeTabPathProvider.notifier).set(null);
      },
    ),
    PaletteCommand(
      id: 'nav.notifications',
      label: 'Go to Notifications',
      category: CommandCategory.navigation,
      icon: Iconsax.notification_copy,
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
      icon: Iconsax.profile_circle_copy,
      execute: (ref, _) {
        ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.profile);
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
        icon: Iconsax.code_1_copy,
        execute: (ref, _) {
          ref.read(activeTabPathProvider.notifier).set(project.path);
          ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.project);
        },
      ),
    );
  }

  // -- Git commands (only when a project is active) --------------------------

  if (activeTabPath != null) {
    final remoteUrl = ref.watch(remoteUrlProvider(activeTabPath)).value;
    final branchMap = ref.watch(branchListProvider(activeTabPath)).value;

    commands.addAll([
      PaletteCommand(
        id: 'git.stageAll',
        label: 'Stage All Changes',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['stageAll'],
        icon: Iconsax.add_circle_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state = 'stageAll',
      ),
      PaletteCommand(
        id: 'git.commit',
        label: 'Commit Changes',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['commit'],
        icon: Iconsax.tick_circle_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state = 'commit',
      ),
      PaletteCommand(
        id: 'git.undoCommit',
        label: 'Undo Last Commit',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['undoCommit'],
        icon: Iconsax.undo_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'undoCommit',
      ),
      PaletteCommand(
        id: 'git.stash',
        label: 'Stash Changes',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['stash'],
        icon: Iconsax.archive_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state = 'stash',
      ),
      PaletteCommand(
        id: 'git.unstash',
        label: 'Unstash (Pop Stash)',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['unstash'],
        icon: Iconsax.archive_1_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state = 'unstash',
      ),
      PaletteCommand(
        id: 'git.refresh',
        label: 'Refresh Project',
        category: CommandCategory.git,
        shortcutLabel: 'Ctrl+R',
        icon: Iconsax.refresh_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state = 'refresh',
      ),
      PaletteCommand(
        id: 'git.createBranch',
        label: 'Create Branch',
        category: CommandCategory.git,
        icon: Iconsax.hierarchy_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'createBranch',
      ),
      PaletteCommand(
        id: 'git.viewStats',
        label: 'View Repository Statistics',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['repoStats'],
        icon: Iconsax.chart_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'viewStats',
      ),
      PaletteCommand(
        id: 'git.codeReview',
        label: 'AI Code Review',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['codeReview'],
        icon: Iconsax.code_circle_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'codeReview',
      ),
      PaletteCommand(
        id: 'git.cicd',
        label: 'CI/CD Status',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['ciCd'],
        icon: Iconsax.status_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state = 'cicd',
      ),
      PaletteCommand(
        id: 'git.pullRequests',
        label: 'Pull Requests',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['pullRequests'],
        icon: Iconsax.arrow_swap_horizontal_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'pullRequests',
      ),
      PaletteCommand(
        id: 'git.conflicts',
        label: 'Resolve Merge Conflicts',
        category: CommandCategory.git,
        shortcutLabel: shortcuts['conflicts'],
        icon: Iconsax.warning_2_copy,
        execute: (ref, _) =>
            ref.read(commandPaletteActionProvider.notifier).state =
                'conflicts',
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
          icon: Iconsax.export_1_copy,
          execute: (ref, _) =>
              ref.read(commandPaletteActionProvider.notifier).state = 'push',
        ),
        PaletteCommand(
          id: 'git.pull',
          label: 'Pull from Remote',
          category: CommandCategory.git,
          icon: Iconsax.import_1_copy,
          execute: (ref, _) =>
              ref.read(commandPaletteActionProvider.notifier).state = 'pull',
        ),
      ]);
    }

    // "Switch Branch: <name>" entries
    final localBranches = branchMap?['local'] ?? <String>[];
    for (final branch in localBranches) {
      commands.add(
        PaletteCommand(
          id: 'git.switchBranch.$branch',
          label: 'Switch Branch: $branch',
          category: CommandCategory.git,
          icon: Iconsax.hierarchy_copy,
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
      icon: Iconsax.folder_add_copy,
      execute: (ref, _) =>
          ref.read(addProjectTriggerProvider.notifier).trigger(),
    ),
    PaletteCommand(
      id: 'app.cloneRepo',
      label: 'Clone Repository',
      category: CommandCategory.app,
      icon: Iconsax.cloud_connection_copy,
      execute: (ref, _) {
        ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.cloneRepo);
        ref.read(activeTabPathProvider.notifier).set(null);
      },
    ),
    PaletteCommand(
      id: 'app.toggleSidebar',
      label: 'Toggle Sidebar',
      category: CommandCategory.app,
      icon: Iconsax.menu_copy,
      execute: (ref, _) => ref.read(sidebarCollapsedProvider.notifier).toggle(),
    ),
    if (activeTabPath != null)
      PaletteCommand(
        id: 'app.toggleFileTree',
        label: 'Toggle File Explorer',
        category: CommandCategory.app,
        shortcutLabel: 'Ctrl+B',
        icon: Iconsax.folder_2_copy,
        execute: (ref, _) {
          ref.read(commandPaletteActionProvider.notifier).state = 'toggleFileTree';
        },
      ),
    PaletteCommand(
      id: 'app.keyboardShortcuts',
      label: 'Keyboard Shortcuts',
      category: CommandCategory.app,
      shortcutLabel: shortcuts['keyboardShortcuts'],
      icon: Iconsax.keyboard_copy,
      execute: (ref, _) {
        ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.settings);
        ref.read(activeTabPathProvider.notifier).set(null);
        ref.read(settingsTabProvider.notifier).set(2);
      },
    ),
    PaletteCommand(
      id: 'app.toggleTheme',
      label: 'Toggle Theme (current: $themeMode)',
      category: CommandCategory.app,
      icon: Iconsax.moon_copy,
      execute: (ref, _) {
        final current = ref.read(settingsProvider.select((s) => s.themeMode));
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
    final recentIds = ref.watch(recentCommandsProvider);
    final results = <FilteredCommand>[];

    for (final id in recentIds) {
      final cmd = commands.where((c) => c.id == id).firstOrNull;
      if (cmd != null) {
        results.add((
          command: PaletteCommand(
            id: cmd.id,
            label: cmd.label,
            category: CommandCategory.recent,
            shortcutLabel: cmd.shortcutLabel,
            icon: cmd.icon,
            execute: cmd.execute,
          ),
          match: const FuzzyMatchResult(0, []),
        ));
      }
    }

    results.addAll(commands.map((c) => (command: c, match: const FuzzyMatchResult(0, []))));
    return results;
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
