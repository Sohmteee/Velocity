import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_iconly/flutter_iconly.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/providers/ui_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';
import 'package:velocity/features/auth/presentation/widgets/pro_features_dialog.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/presentation/providers/project_initialization_provider.dart';
import 'package:velocity/features/feedback/presentation/widgets/feedback_dialog.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with SingleTickerProviderStateMixin {
  // State variables for toggles and inputs
  List<TextEditingController> _apiKeysControllers = [];
  List<AIProvider> _apiProviders = [];
  List<bool> _apiKeysVisibility = [];
  final GlobalKey _apiKeyInputKey = GlobalKey(); // Key for targeted scrolling

  final ScrollController _scrollController = ScrollController();
  Timer? _debounceTimer;

  final TextEditingController _customPromptController = TextEditingController();
  Timer? _customPromptDebounceTimer;

  late final TabController _tabController;

  static const _tabLabels = ['General', 'AI', 'Shortcuts', 'About'];

  @override
  void initState() {
    super.initState();

    // Read the requested tab index
    final initialTab = ref.read(settingsTabProvider);
    
    // Reset it after the frame builds to avoid "modify provider during build" errors
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(settingsTabProvider.notifier).set(0);
    });

    _tabController = TabController(
      length: _tabLabels.length,
      vsync: this,
      initialIndex: initialTab.clamp(0, _tabLabels.length - 1),
    );

    // Initialize controller with current settings
    final settings = ref.read(settingsProvider);
    _initializeApiConfigs(settings.apiConfigs);
    _customPromptController.text = settings.customCommitPrompt;

    // Check if we need to scroll to API key section
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(settingsScrollTriggerProvider)) {
        _handleScrollTrigger();
      }
    });
  }

  void _handleScrollTrigger() {
    // Reset the trigger
    ref.read(settingsScrollTriggerProvider.notifier).set(false);
    // Switch to AI tab and scroll to the API key input
    _tabController.animateTo(1);
    Future.delayed(const Duration(milliseconds: 300), () {
      final context = _apiKeyInputKey.currentContext;
      if (context != null) {
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
          alignment: 0.5, // Center it in the viewport
        );
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    for (var controller in _apiKeysControllers) {
      controller.dispose();
    }
    _customPromptController.dispose();
    _scrollController.dispose();
    _debounceTimer?.cancel();
    _customPromptDebounceTimer?.cancel();
    super.dispose();
  }

  void _initializeApiConfigs(List<ApiKeyConfig> configs) {
    // Ensure there is at least one empty box if the list is empty
    if (configs.isEmpty) {
      configs = [const ApiKeyConfig(key: '', provider: AIProvider.google)];
    }

    _apiKeysControllers = configs
        .map((c) => TextEditingController(text: c.key))
        .toList();
    _apiProviders = configs.map((c) => c.provider).toList();
    _apiKeysVisibility = List.generate(configs.length, (_) => false);
  }

  void _saveApiKeys() {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();

    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      final List<ApiKeyConfig> configs = [];
      for (int i = 0; i < _apiKeysControllers.length; i++) {
        final text = _apiKeysControllers[i].text.trim();
        // We now save empty keys as well to preserve the user's list structure
        // especially during reordering and adding new slots.
        configs.add(ApiKeyConfig(key: text, provider: _apiProviders[i]));
      }
      ref.read(settingsProvider.notifier).setApiConfigs(configs);
    });
  }

  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      if (oldIndex < newIndex) {
        newIndex -= 1;
      }
      final controller = _apiKeysControllers.removeAt(oldIndex);
      _apiKeysControllers.insert(newIndex, controller);

      final provider = _apiProviders.removeAt(oldIndex);
      _apiProviders.insert(newIndex, provider);

      final visibility = _apiKeysVisibility.removeAt(oldIndex);
      _apiKeysVisibility.insert(newIndex, visibility);

      _saveApiKeys();
    });
  }

  void _onCustomPromptChanged(String value) {
    if (_customPromptDebounceTimer?.isActive ?? false) {
      _customPromptDebounceTimer!.cancel();
    }

    _customPromptDebounceTimer = Timer(const Duration(milliseconds: 500), () {
      ref.read(settingsProvider.notifier).setCustomCommitPrompt(value);
    });
  }

  void _showProDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const ProFeaturesDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final settingsNotifier = ref.read(settingsProvider.notifier);

    // Listen for tab change requests from command palette
    ref.listen<int>(settingsTabProvider, (previous, next) {
      if (next > 0) {
        _tabController.animateTo(next.clamp(0, _tabLabels.length - 1));
        // Reset to 0 after processing the request
        ref.read(settingsTabProvider.notifier).set(0);
      }
    });

    ref.listen<SettingsModel>(settingsProvider, (previous, next) {
      // Sync local state if settings changed from outside (e.g. cloud sync)
      bool needsSync = false;
      if (next.apiConfigs.length != _apiKeysControllers.length) {
        needsSync = true;
      } else {
        for (int i = 0; i < next.apiConfigs.length; i++) {
          if (next.apiConfigs[i].key != _apiKeysControllers[i].text ||
              next.apiConfigs[i].provider != _apiProviders[i]) {
            needsSync = true;
            break;
          }
        }
      }

      if (needsSync) {
        setState(() {
          for (var c in _apiKeysControllers) {
            c.dispose();
          }
          _initializeApiConfigs(next.apiConfigs);
        });
      }

      if (next.customCommitPrompt != _customPromptController.text) {
        _customPromptController.text = next.customCommitPrompt;
      }
    });

    ref.listen<bool>(settingsScrollTriggerProvider, (previous, next) {
      if (next) {
        _handleScrollTrigger();
      }
    });

    // Listen for external tab navigation requests (e.g. Ctrl+K)
    ref.listen<int>(settingsTabProvider, (previous, next) {
      if (next != 0 && _tabController.index != next) {
        _tabController.animateTo(next.clamp(0, _tabLabels.length - 1));
        // Defer provider modification to avoid "modified while building" error
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ref.read(settingsTabProvider.notifier).set(0);
        });
      }
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Padding(
          padding: EdgeInsets.fromLTRB(32.w, 32.w, 32.w, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Settings',
                style: TextStyle(
                  color: context.semanticColors.textPrimary,
                  fontSize: 24.sp,
                  fontWeight: FontWeight.w900,
                ),
              ),
              8.sH,
              Text(
                'Your changes are saved automatically.',
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 14.sp,
                ),
              ),
            ],
          ),
        ),

        // Tab bar
        Padding(
          padding: EdgeInsets.fromLTRB(32.w, 24.h, 32.w, 0),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: context.semanticColors.textPrimary,
            unselectedLabelColor: context.semanticColors.textSecondary,
            labelStyle: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w400,
            ),
            indicatorColor: context.semanticColors.primary,
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: context.semanticColors.border,
            overlayColor: WidgetStateProperty.all(Colors.transparent),
            padding: EdgeInsets.zero,
            labelPadding: EdgeInsets.symmetric(horizontal: 16.w),
            tabs: _tabLabels
                .map((label) => Tab(height: 36.h, text: label))
                .toList(),
          ),
        ),

        // Tab content
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              // ── Tab 0: General ──
              _buildTabContent([
                _buildSection(
                  title: 'General',
                  children: [
                    _buildDropdownRow(
                      title: 'Theme',
                      subtitle: 'Choose your preferred interface theme.',
                      value: settings.themeMode,
                      items: ['System', 'Light', 'Dark'],
                      onChanged: (val) => settingsNotifier.setTheme(val!),
                    ),
                    Divider(
                      color: context.semanticColors.border,
                      height: 32.h,
                    ),
                    _buildDropdownRow(
                      title: 'Font Size',
                      subtitle: 'Adjust the application text size.',
                      value: settings.fontSize,
                      items: ['Small', 'Medium', 'Large'],
                      onChanged: (val) => settingsNotifier.setFontSize(val!),
                    ),
                    Divider(
                      color: context.semanticColors.border,
                      height: 32.h,
                    ),
                    _buildToggleRow(
                      title: 'Check for Updates',
                      subtitle:
                          'Automatically check for new versions on startup.',
                      value: settings.checkForUpdates,
                      onChanged: (val) =>
                          settingsNotifier.setCheckForUpdates(val),
                    ),
                    Divider(
                      color: context.semanticColors.border,
                      height: 32.h,
                    ),
                    _buildDropdownRow(
                      title: 'Test Runner View',
                      subtitle:
                          'Choose between raw streaming output or a parsed per-test summary.',
                      value: settings.testRunnerView == 'parsed'
                          ? 'Parsed'
                          : 'Stream',
                      items: const ['Stream', 'Parsed'],
                      onChanged: (val) {
                        if (val == null) return;
                        settingsNotifier.setTestRunnerView(
                          val == 'Parsed' ? 'parsed' : 'stream',
                        );
                      },
                    ),
                  ],
                ),
                16.sH,
                _buildSection(
                  title: 'Project Management',
                  children: [
                    _buildToggleRow(
                      title: 'Automatically open last project on launch',
                      subtitle:
                          'Save time by jumping right back into your work.',
                      value: settings.openLastProject,
                      onChanged: (val) =>
                          settingsNotifier.setOpenLastProject(val),
                    ),
                    Divider(
                      color: context.semanticColors.border,
                      height: 32.h,
                    ),
                    _buildToggleRow(
                      title: 'Auto-resolve Git ownership issues',
                      subtitle:
                          'Automatically fix "dubious ownership" errors for trusted projects.',
                      value: settings.autoFixGitOwnership,
                      onChanged: (val) =>
                          settingsNotifier.setAutoFixGitOwnership(val),
                    ),
                    Divider(
                      color: context.semanticColors.border,
                      height: 32.h,
                    ),
                    _buildDropdownRow(
                      title: 'Watcher Mode',
                      subtitle: 'Choose how file changes are monitored.',
                      value: settings.watcherMode,
                      items: ['Active Tab Only', 'All Open Tabs'],
                      onChanged: (val) {
                        if (!settings.isPro && val == 'All Open Tabs') {
                          _showProDialog(context);
                          return;
                        }
                        settingsNotifier.setWatcherMode(val!);
                      },
                      itemBuilder: (context, item) {
                        final isLocked =
                            !settings.isPro && item == 'All Open Tabs';
                        return DropdownMenuItem<String>(
                          value: item,
                          enabled: !isLocked,
                          child: Padding(
                            padding: 4.padH,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  item,
                                  style: TextStyle(
                                    color: isLocked
                                        ? context.semanticColors.textSecondary
                                        : context.semanticColors.textPrimary,
                                  ),
                                ),
                                if (isLocked) _buildProBadge(context),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    Divider(
                      color: context.semanticColors.border,
                      height: 32.h,
                    ),
                    _buildToggleRow(
                      title: 'Generate AI message & auto commit',
                      subtitle:
                          'Changes will be automatically committed with an AI generated message.',
                      value: settings.autoCommit,
                      onChanged: (val) => settingsNotifier.setAutoCommit(val),
                    ),
                    Divider(
                      color: context.semanticColors.border,
                      height: 32.h,
                    ),
                    _buildToggleRow(
                      title: 'Auto-Push',
                      subtitle:
                          'Automatically trigger a push process after a set interval.',
                      value: settings.autoPush,
                      onChanged: (val) => settingsNotifier.setAutoPush(val),
                    ),
                    if (settings.autoPush) ...[
                      Divider(
                        color: context.semanticColors.border,
                        height: 32.h,
                      ),
                      _buildDropdownRow(
                        title: 'Auto-Push Interval',
                        subtitle: 'How often to automatically apply changes.',
                        value: settings.autoPushInterval,
                        items: [
                          'Off',
                          '1 Minute',
                          '2 Minutes',
                          '5 Minutes',
                          '10 Minutes',
                          '15 Minutes',
                          '20 Minutes',
                          '30 Minutes',
                          '1 Hour',
                        ],
                        onChanged: (val) =>
                            settingsNotifier.setAutoPushInterval(val!),
                      ),
                      Divider(
                        color: context.semanticColors.border,
                        height: 32.h,
                      ),
                      _buildToggleRow(
                        title: 'Notify before auto-pushing',
                        subtitle:
                            'Ask for confirmation before applying changes automatically.',
                        value: settings.notifyBeforeAutoPush,
                        onChanged: (val) =>
                            settingsNotifier.setNotifyBeforeAutoPush(val),
                      ),
                      Divider(
                        color: context.semanticColors.border,
                        height: 32.h,
                      ),
                      _buildToggleRow(
                        title: 'Notify after auto-pushing',
                        subtitle:
                            'Show a notification when changes are successfully pushed.',
                        value: settings.notifyAfterAutoPush,
                        onChanged: (val) =>
                            settingsNotifier.setNotifyAfterAutoPush(val),
                      ),
                    ],
                  ],
                ),
              ]),

              // ── Tab 1: AI ──
              _buildTabContent([
                _buildSection(
                  title: 'AI Assistant',
                  children: [
                    _buildApiKeysEditor(),
                    Divider(
                      color: context.semanticColors.border,
                      height: 32.h,
                    ),
                    _buildDropdownRow(
                      title: 'Diff Truncation Level',
                      subtitle:
                          'Controls how much context is sent to AI. Higher levels provide more context but use more tokens.',
                      value: settings.diffTruncationLevel,
                      items: ['Low', 'Medium', 'High', 'Very High', 'Max'],
                      onChanged: (val) {
                        if (!settings.isPro &&
                            ['High', 'Very High', 'Max'].contains(val)) {
                          _showProDialog(context);
                          return;
                        }
                        settingsNotifier.setDiffTruncationLevel(val!);
                      },
                      itemBuilder: (context, item) {
                        final isLocked =
                            !settings.isPro &&
                            ['High', 'Very High', 'Max'].contains(item);
                        return DropdownMenuItem<String>(
                          value: item,
                          enabled: !isLocked,
                          child: Padding(
                            padding: 4.padH,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  item,
                                  style: TextStyle(
                                    color: isLocked
                                        ? context.semanticColors.textSecondary
                                        : context.semanticColors.textPrimary,
                                  ),
                                ),
                                if (isLocked) _buildProBadge(context),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    Divider(
                      color: context.semanticColors.border,
                      height: 32.h,
                    ),
                    _buildCommitStyleSelector(
                      context,
                      settings,
                      settingsNotifier,
                    ),
                  ],
                ),
              ]),

              // ── Tab 2: Shortcuts ──
              _buildTabContent([
                _buildSection(
                  title: 'Keyboard Shortcuts',
                  children: [
                    ..._buildShortcutRows(context, settings, settingsNotifier),
                    Divider(
                      color: context.semanticColors.border,
                      height: 24.h,
                    ),
                    Padding(
                      padding: EdgeInsets.only(bottom: 8.h),
                      child: Text(
                        'Tab Navigation (Fixed)',
                        style: TextStyle(
                          color: context.semanticColors.textSecondary,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    ..._buildFixedShortcutRows(context),
                    12.sH,
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {
                          settingsNotifier.setKeyboardShortcuts(
                            SettingsModel.defaultShortcuts,
                          );
                          SnackbarUtils.showSuccess(
                            context,
                            message: 'Shortcuts reset to defaults',
                          );
                        },
                        icon: Icon(Iconsax.refresh_copy, size: 14.sp),
                        label: Text(
                          'Reset to Defaults',
                          style: TextStyle(fontSize: 12.sp),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: context.semanticColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ]),

              // ── Tab 3: About ──
              _buildTabContent([
                _buildSection(
                  title: 'Support',
                  children: [
                    _buildActionRow(
                      title: 'Send Feedback',
                      subtitle: 'Report bugs or request new features.',
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (context) => const FeedbackDialog(),
                        );
                      },
                    ),
                  ],
                ),
                16.sH,
                _buildSection(
                  title: 'Danger Zone',
                  children: [
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border.all(
                          color: Colors.red.withOpacity(0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Clear Data',
                            style: TextStyle(
                              color: Colors.red,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          8.sH,
                          Text(
                            'This will permanently delete all your local data, including settings, recent projects, and active tabs. This action cannot be undone.',
                            style: TextStyle(
                              color: context.semanticColors.textSecondary,
                              fontSize: 12.sp,
                            ),
                          ),
                          16.sH,
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () =>
                                  _showDeleteConfirmation(context, ref),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(vertical: 12.h),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6.r),
                                ),
                              ),
                              child: Text(
                                'Clear Data',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }

  /// Wraps a list of section widgets in a scrollable padded container
  Widget _buildTabContent(List<Widget> children) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(32.w, 24.h, 32.w, 32.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Future<void> _showDeleteConfirmation(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.semanticColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
        insetPadding: 24.padAll,
        contentPadding: 18.padAll,
        actionsPadding: 14.padAll,
        constraints: BoxConstraints(maxWidth: 600.w),
        titleTextStyle: GoogleFonts.lexend(
          color: context.semanticColors.textPrimary,
          fontSize: 20.sp,
          fontWeight: FontWeight.bold,
        ),
        contentTextStyle: GoogleFonts.lexend(
          color: context.semanticColors.textPrimary,
          fontSize: 16.sp,
        ),

        title: const Text('Clear Data?'),
        content: const Text(
          'This action cannot be undone. All your settings, projects, and history will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: TextStyle(fontSize: 16.sp)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text('Clear', style: TextStyle(fontSize: 16.sp)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(settingsProvider.notifier).clearAllData();
      if (context.mounted) {
        // Refresh app state and go to home
        SnackbarUtils.showSuccess(
          context,
          message: 'All data cleared. App refreshed.',
        );
        // Reset navigation and state
        ref.invalidate(recentProjectsProvider);
        ref.invalidate(projectTabsProvider);
        ref.invalidate(activeTabPathProvider);
        ref.invalidate(dashboardTabProvider);
        ref.invalidate(projectInitializationProvider);
        ref.invalidate(sidebarCollapsedProvider);

        // Ensure we go home
        ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.home);
      }
    }
  }

  Widget _buildCommitStyleSelector(
    BuildContext context,
    SettingsModel settings,
    SettingsNotifier notifier,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Commit Style',
          style: TextStyle(
            color: context.semanticColors.textPrimary,
            fontSize: 13.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
        4.sH,
        Text(
          'Choose the personality for AI-generated commit messages.',
          style: TextStyle(
            color: context.semanticColors.textSecondary,
            fontSize: 11.sp,
          ),
        ),
        16.sH,
        ...CommitStyle.values.map((style) {
          final isSelected = settings.commitStyle == style;
          final isLocked = !settings.isPro && style != CommitStyle.standard;

          String title;
          String description;

          switch (style) {
            case CommitStyle.standard:
              title = 'Standard';
              description = 'Clear and concise commit messages.';
              break;
            case CommitStyle.emoji:
              title = 'Emoji';
              description = 'Adds expressive emojis to your commits. 🎨';
              break;
            case CommitStyle.conventional:
              title = 'Conventional';
              description =
                  'Follows the Conventional Commits standard (feat, fix, chore).';
              break;
            case CommitStyle.detailed:
              title = 'Detailed';
              description =
                  'Generates comprehensive explanations of your changes.';
              break;
            case CommitStyle.custom:
              title = 'Custom';
              description = 'Uses your custom prompt instructions.';
              break;
          }

          return Padding(
            padding: EdgeInsets.only(bottom: 8.h),
            child: Container(
              decoration: BoxDecoration(
                color: isSelected
                    ? context.semanticColors.primary.withOpacity(0.1)
                    : context.semanticColors.sidebarBackground,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(
                  color: isSelected
                      ? context.semanticColors.primary
                      : context.semanticColors.border,
                ),
              ),
              child: Column(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        if (isLocked) {
                          _showProDialog(context);
                          return;
                        }
                        notifier.setCommitStyle(style);
                      },
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(8.r),
                        topRight: Radius.circular(8.r),
                        bottomLeft: Radius.circular(
                          isSelected && style == CommitStyle.custom ? 0 : 8.r,
                        ),
                        bottomRight: Radius.circular(
                          isSelected && style == CommitStyle.custom ? 0 : 8.r,
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(12.w),
                        child: Row(
                          children: [
                            // Radio Button
                            Container(
                              width: 18.w,
                              height: 18.w,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? context.semanticColors.primary
                                      : context.semanticColors.textSecondary,
                                  width: 2,
                                ),
                              ),
                              child: isSelected
                                  ? Center(
                                      child: Container(
                                        width: 10.w,
                                        height: 10.w,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: context.semanticColors.primary,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                            12.sW,
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        title,
                                        style: TextStyle(
                                          color: context
                                              .semanticColors
                                              .textPrimary,
                                          fontSize: 13.sp,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (isLocked) ...[
                                        8.sW,

                                        _buildProBadge(context),
                                      ],
                                    ],
                                  ),
                                  2.sH,
                                  Text(
                                    description,
                                    style: TextStyle(
                                      color:
                                          context.semanticColors.textSecondary,
                                      fontSize: 11.sp,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (isSelected && style == CommitStyle.custom)
                    Padding(
                      padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 12.w),
                      child: TextField(
                        controller: _customPromptController,
                        onChanged: _onCustomPromptChanged,
                        style: TextStyle(
                          color: context.semanticColors.textPrimary,
                          fontSize: 13.sp,
                        ),
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText:
                              'Enter your custom instructions for the AI...',
                          hintStyle: TextStyle(
                            color: context.semanticColors.textSecondary,
                            fontSize: 13.sp,
                          ),
                          filled: true,
                          fillColor: context.semanticColors.background,
                          contentPadding: EdgeInsets.all(12.w),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6.r),
                            borderSide: BorderSide(
                              color: context.semanticColors.border,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6.r),
                            borderSide: BorderSide(
                              color: context.semanticColors.border,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6.r),
                            borderSide: BorderSide(
                              color: context.semanticColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildProBadge(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: context.semanticColors.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4.r),
        border: Border.all(
          color: context.semanticColors.primary.withOpacity(0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(
            "assets/svg/lock.svg",
            height: 10.sp,
            colorFilter: ColorFilter.mode(
              context.semanticColors.primary,
              BlendMode.srcIn,
            ),
          ),
          4.sW,
          Text(
            'PRO',
            style: TextStyle(
              fontSize: 9.sp,
              fontWeight: FontWeight.bold,
              color: context.semanticColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionRow({
    required String title,
    required String subtitle,
    // required IconData icon,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          hoverColor: Colors.transparent,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          borderRadius: BorderRadius.circular(8.r),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 8.h),
            child: Row(
              children: [
                // Container(
                //   padding: EdgeInsets.all(8.w),
                //   decoration: BoxDecoration(
                //     color: context.semanticColors.sidebarBackground,
                //     borderRadius: BorderRadius.circular(8.r),
                //     border: Border.all(color: context.semanticColors.border),
                //   ),
                //   child: Icon(
                //     IconlyLight.chat,
                //     size: 20.sp,
                //     color: context.semanticColors.textPrimary,
                //   ),
                // ),
                // 16.sW,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: context.semanticColors.textPrimary,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      4.sH,
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: context.semanticColors.textSecondary,
                          fontSize: 11.sp,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Iconsax.arrow_right_3_copy,
                  size: 20.sp,
                  color: context.semanticColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: context.semanticColors.cardBackground.withOpacity(0.5),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: context.semanticColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: context.semanticColors.textPrimary,
              fontSize: 14.sp, // Reduced font size
              fontWeight: FontWeight.bold,
            ),
          ),
          24.sH,
          ...children,
        ],
      ),
    );
  }

  Widget _buildDropdownRow({
    required String title,
    required String subtitle,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    DropdownMenuItem<String> Function(BuildContext, String)? itemBuilder,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 13.sp, // Reduced font size
                fontWeight: FontWeight.w500,
              ),
            ),
            4.sH,
            Text(
              subtitle,
              style: TextStyle(
                color: context.semanticColors.textSecondary,
                fontSize: 11.sp, // Reduced font size
              ),
            ),
          ],
        ),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: 8.w,
            vertical: 2.h,
          ), // Reduced vertical padding
          decoration: BoxDecoration(
            color: context.semanticColors.sidebarBackground,
            borderRadius: BorderRadius.circular(6.r),
            border: Border.all(color: context.semanticColors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: value,
                  dropdownColor: context.semanticColors.background,
                  focusColor: context.semanticColors.background,
                  icon: const SizedBox.shrink(),
                  style: TextStyle(
                    color: context.semanticColors.textPrimary,
                    fontSize: 13.sp,
                  ),
                  onChanged: onChanged,
                  isDense: true,
                  items: items.map((String item) {
                    if (itemBuilder != null) {
                      return itemBuilder(context, item);
                    }
                    return DropdownMenuItem<String>(
                      value: item,
                      child: Padding(
                        padding: 4.padH,
                        child: Center(child: Text(item)),
                      ),
                    );
                  }).toList(),
                ),
              ),
              Icon(
                Iconsax.arrow_down_1_copy,
                color: context.semanticColors.textSecondary,
                size: 16.sp,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildToggleRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 13.sp, // Reduced font size
                fontWeight: FontWeight.w500,
              ),
            ),
            4.sH,
            Text(
              subtitle,
              style: TextStyle(
                color: context.semanticColors.textSecondary,
                fontSize: 11.sp, // Reduced font size
              ),
            ),
          ],
        ),
        _FluentSwitch(value: value, onChanged: onChanged),
      ],
    );
  }

  Widget _buildApiKeysEditor() {
    return Container(
      key: _apiKeyInputKey,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Provider Keys',
                  style: TextStyle(
                    color: context.semanticColors.textPrimary,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                4.sH,
                Text(
                  'Manage your AI keys (up to 5).\nSelect a provider and enter its key.',
                  style: TextStyle(
                    color: context.semanticColors.textSecondary,
                    fontSize: 11.sp,
                  ),
                ),
              ],
            ),
          ),
          16.sW,
          SizedBox(
            width: 380.w, // Slightly wider for dropdown
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _apiKeysControllers.length,
                  onReorder: _onReorder,
                  buildDefaultDragHandles: false,
                  proxyDecorator: (child, index, animation) {
                    return Material(
                      color: Colors.transparent,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8.r),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: child,
                      ),
                    );
                  },
                  itemBuilder: (context, i) {
                    return Padding(
                      key: ObjectKey(_apiKeysControllers[i]), // Using ObjectKey with the controller is more stable for reordering
                      padding: EdgeInsets.only(bottom: 8.h),
                      child: Row(
                        children: [
                          ReorderableDragStartListener(
                            index: i,
                            child: Padding(
                              padding: EdgeInsets.only(right: 8.w),
                              child: Icon(
                                Iconsax.menu_copy,
                                size: 20.sp,
                                color: context.semanticColors.textSecondary,
                              ),
                            ),
                          ),
                          // Provider Selection Dropdown
                          Container(
                            height: 36.h,
                            padding: EdgeInsets.symmetric(horizontal: 8.w),
                            decoration: BoxDecoration(
                              color: context.semanticColors.sidebarBackground,
                              borderRadius: BorderRadius.circular(6.r),
                              border: Border.all(
                                  color: context.semanticColors.border),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<AIProvider>(
                                value: _apiProviders[i],
                                dropdownColor:
                                    context.semanticColors.background,
                                icon: Icon(
                                  Iconsax.arrow_down_1_copy,
                                  size: 14.sp,
                                  color: context.semanticColors.textSecondary,
                                ),
                                style: TextStyle(
                                  color: context.semanticColors.textPrimary,
                                  fontSize: 12.sp,
                                ),
                                onChanged: (AIProvider? value) {
                                  if (value != null) {
                                    setState(() {
                                      _apiProviders[i] = value;
                                      _saveApiKeys();
                                    });
                                  }
                                },
                                items: AIProvider.values.map((p) {
                                  return DropdownMenuItem(
                                    value: p,
                                    child: Text(p == AIProvider.google
                                        ? 'Gemini'
                                        : 'OpenAI'),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                          8.sW,
                          Expanded(
                            child: TextField(
                              controller: _apiKeysControllers[i],
                              onChanged: (_) {
                                setState(
                                  () {},
                                ); // Trigger rebuild to update add button state
                                _saveApiKeys();
                              },
                              obscureText: !_apiKeysVisibility[i],
                              textAlignVertical: TextAlignVertical.center,
                              style: TextStyle(
                                color: context.semanticColors.textPrimary,
                                fontSize: 13.sp,
                              ),
                              decoration: InputDecoration(
                                hintText: _apiProviders[i] == AIProvider.google
                                    ? 'AIzaSy...'
                                    : 'sk-...',
                                hintStyle: TextStyle(
                                  color: context.semanticColors.textSecondary,
                                  fontSize: 13.sp,
                                ),
                                filled: true,
                                isDense: true,
                                fillColor:
                                    context.semanticColors.sidebarBackground,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12.w,
                                  vertical: 12.h,
                                ),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _apiKeysVisibility[i]
                                        ? IconlyLight.show
                                        : IconlyLight.hide,
                                    color: context.semanticColors.textSecondary,
                                    size: 20.sp,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _apiKeysVisibility[i] =
                                          !_apiKeysVisibility[i];
                                    });
                                  },
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6.r),
                                  borderSide: BorderSide(
                                    color: context.semanticColors.border,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6.r),
                                  borderSide: BorderSide(
                                    color: context.semanticColors.border,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6.r),
                                  borderSide: BorderSide(
                                    color: context.semanticColors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_apiKeysControllers.length > 1) ...[
                            8.sW,
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _apiKeysControllers[i].dispose();
                                  _apiKeysControllers.removeAt(i);
                                  _apiProviders.removeAt(i);
                                  _apiKeysVisibility.removeAt(i);
                                  _saveApiKeys();
                                });
                              },
                              icon: Icon(
                                Iconsax.trash_copy,
                                color: Colors.red.withOpacity(0.8),
                                size: 20.sp,
                              ),
                              tooltip: 'Remove Key',
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
                if (_apiKeysControllers.length < 5)
                  Builder(
                    builder: (context) {
                      final canAddNew = _apiKeysControllers.every((c) {
                        final text = c.text.trim();
                        return text.isNotEmpty && text.length >= 20;
                      });

                      return TextButton.icon(
                        onPressed: canAddNew
                            ? () {
                                setState(() {
                                  _apiKeysControllers.add(
                                    TextEditingController(),
                                  );
                                  _apiProviders.add(AIProvider.google);
                                  _apiKeysVisibility.add(false);
                                });
                              }
                            : null,
                        icon: Icon(Iconsax.add_copy, size: 16.sp),
                        label: Text(
                          'Add API Key',
                          style: TextStyle(fontSize: 12.sp),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: context.semanticColors.primary,
                          disabledForegroundColor: context
                              .semanticColors
                              .textSecondary
                              .withOpacity(0.5),
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 4.h,
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Helper to build the list of keyboard shortcut rows
  List<Widget> _buildShortcutRows(
    BuildContext context,
    SettingsModel settings,
    SettingsNotifier notifier,
  ) {
    final shortcutLabels = {
      'stageAll': 'Stage All Changes',
      'commit': 'Open Commit Dialog',
      'push': 'Push to Remote',
      'undoCommit': 'Undo Last Commit',
      'stash': 'Stash Changes',
      'unstash': 'Pop Stash',
      'closeTab': 'Close Current Tab',
      'newProject': 'Open New Project',
      'openSettings': 'Open Settings',
      'repoStats': 'Repository Statistics',
      'codeReview': 'AI Code Review',
      'ciCd': 'CI/CD Status',
      'pullRequests': 'Pull Requests',
      'conflicts': 'Resolve Merge Conflicts',
      'keyboardShortcuts': 'Keyboard Shortcuts',
    };

    return shortcutLabels.entries.map((entry) {
      final shortcutKey = entry.key;
      final label = entry.value;
      final shortcutValue =
          settings.keyboardShortcuts[shortcutKey] ?? 'Not Set';

      return Padding(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: context.semanticColors.textPrimary,
                  fontSize: 13.sp,
                ),
              ),
            ),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => _showShortcutRecorderDialog(
                  context,
                  shortcutKey,
                  label,
                  shortcutValue,
                  notifier,
                ),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 6.h,
                  ),
                  decoration: BoxDecoration(
                    color: context.semanticColors.sidebarBackground,
                    borderRadius: BorderRadius.circular(6.r),
                    border: Border.all(color: context.semanticColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        shortcutValue,
                        style: TextStyle(
                          color: context.semanticColors.textSecondary,
                          fontSize: 12.sp,
                          fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                        ),
                      ),
                      8.sW,
                      Icon(
                        IconlyLight.edit,
                        size: 14.sp,
                        color: context.semanticColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  /// Builds read-only display rows for fixed (non-rebindable) shortcuts
  List<Widget> _buildFixedShortcutRows(BuildContext context) {
    final fixedShortcuts = [
      ('F1', 'Command Palette'),
      ('Ctrl+B', 'Toggle File Explorer'),
      ('Ctrl+R', 'Refresh Project Overview'),
      ('Ctrl+Tab', 'Alternate Last 2 Tabs'),
      ('Shift+Tab', 'Cycle to Next Tab'),
      ('Shift+1', 'Switch to Tab 1'),
      ('Shift+2', 'Switch to Tab 2'),
      ('Shift+3', 'Switch to Tab 3'),
      ('Shift+4', 'Switch to Tab 4'),
      ('Shift+5', 'Switch to Tab 5'),
      ('Shift+6', 'Switch to Tab 6'),
      ('Shift+7', 'Switch to Tab 7'),
      ('Shift+8', 'Switch to Tab 8'),
      ('Shift+9', 'Switch to Tab 9'),
      ('Shift+0', 'Switch to Tab 10'),
    ];

    return fixedShortcuts.map((entry) {
      final (shortcut, label) = entry;
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 6.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: context.semanticColors.textPrimary,
                  fontSize: 13.sp,
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: context.semanticColors.sidebarBackground,
                borderRadius: BorderRadius.circular(6.r),
                border: Border.all(color: context.semanticColors.border),
              ),
              child: Text(
                shortcut,
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 12.sp,
                  fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  /// Shows a dialog to record a new keyboard shortcut
  void _showShortcutRecorderDialog(
    BuildContext context,
    String shortcutKey,
    String label,
    String currentValue,
    SettingsNotifier notifier,
  ) {
    // Track the currently held keys
    Set<LogicalKeyboardKey> heldKeys = {};
    String livePreview = '';
    String recordedShortcut = '';
    String? conflictingAction; // Which action already uses this shortcut
    bool isRecording = true;
    final focusNode = FocusNode();

    // Shortcut labels for display
    const shortcutLabels = {
      'stageAll': 'Stage All Changes',
      'commit': 'Open Commit Dialog',
      'push': 'Push to Remote',
      'undoCommit': 'Undo Last Commit',
      'stash': 'Stash Changes',
      'unstash': 'Pop Stash',
      'closeTab': 'Close Current Tab',
      'newProject': 'Open New Project',
      'openSettings': 'Open Settings',
      'repoStats': 'Repository Statistics',
      'codeReview': 'AI Code Review',
      'ciCd': 'CI/CD Status',
      'pullRequests': 'Pull Requests',
      'conflicts': 'Resolve Merge Conflicts',
      'keyboardShortcuts': 'Keyboard Shortcuts',
    };

    // Check if a shortcut is already used by another action
    String? findConflict(String shortcut) {
      final currentShortcuts = ref.read(settingsProvider).keyboardShortcuts;
      for (final entry in currentShortcuts.entries) {
        // Skip the current action being edited
        if (entry.key == shortcutKey) continue;
        if (entry.value == shortcut) {
          return shortcutLabels[entry.key] ?? entry.key;
        }
      }
      return null;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          // Build display string from held keys
          String buildDisplayString(Set<LogicalKeyboardKey> keys) {
            final parts = <String>[];

            // Add modifiers in consistent order
            if (keys.any(
              (k) =>
                  k == LogicalKeyboardKey.controlLeft ||
                  k == LogicalKeyboardKey.controlRight ||
                  k == LogicalKeyboardKey.control,
            )) {
              parts.add('Ctrl');
            }
            if (keys.any(
              (k) =>
                  k == LogicalKeyboardKey.altLeft ||
                  k == LogicalKeyboardKey.altRight ||
                  k == LogicalKeyboardKey.alt,
            )) {
              parts.add('Alt');
            }
            if (keys.any(
              (k) =>
                  k == LogicalKeyboardKey.shiftLeft ||
                  k == LogicalKeyboardKey.shiftRight ||
                  k == LogicalKeyboardKey.shift,
            )) {
              parts.add('Shift');
            }
            if (keys.any(
              (k) =>
                  k == LogicalKeyboardKey.metaLeft ||
                  k == LogicalKeyboardKey.metaRight ||
                  k == LogicalKeyboardKey.meta,
            )) {
              parts.add('Meta');
            }

            // Add non-modifier keys
            for (final key in keys) {
              if (!_isModifierKey(key)) {
                final keyName = _getKeyName(key);
                if (keyName != null && !parts.contains(keyName)) {
                  parts.add(keyName);
                }
              }
            }

            return parts.join('+');
          }

          return AlertDialog(
            backgroundColor: context.semanticColors.background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8.r),
            ),
            insetPadding: 24.padAll,
            contentPadding: 18.padAll,
            actionsPadding: 14.padAll,
            constraints: BoxConstraints(maxWidth: 400.w),
            titleTextStyle: GoogleFonts.lexend(
              color: context.semanticColors.textPrimary,
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
            title: Text('Set Shortcut for "$label"'),
            content: RawKeyboardListener(
              focusNode: focusNode..requestFocus(),
              autofocus: true,
              onKey: (RawKeyEvent event) {
                if (!isRecording) return;

                if (event is RawKeyDownEvent) {
                  final key = event.logicalKey;

                  // If it's a modifier, just add to held keys and show preview
                  if (_isModifierKey(key)) {
                    setDialogState(() {
                      heldKeys.add(key);
                      livePreview = buildDisplayString(heldKeys);
                    });
                  } else {
                    // It's a finalizing key (letter, number, function key, etc.)
                    // Build the final shortcut from current modifiers + this key
                    final parts = <String>[];

                    // Add modifiers from currently held keys
                    if (event.isControlPressed) parts.add('Ctrl');
                    if (event.isAltPressed) parts.add('Alt');
                    if (event.isShiftPressed) parts.add('Shift');
                    if (event.isMetaPressed) parts.add('Meta');

                    // Add the final key
                    final keyName = _getKeyName(key);
                    if (keyName != null) {
                      parts.add(keyName);
                    }

                    // Only finalize if we have at least a modifier + key
                    if (parts.length >= 2) {
                      final finalShortcut = parts.join('+');
                      // Check for conflicts with other actions
                      final conflict = findConflict(finalShortcut);
                      setDialogState(() {
                        recordedShortcut = finalShortcut;
                        livePreview = finalShortcut;
                        conflictingAction = conflict;
                        isRecording = false;
                        heldKeys.clear();
                      });
                    }
                  }
                } else if (event is RawKeyUpEvent) {
                  // Just update the live preview when modifiers are released
                  setDialogState(() {
                    heldKeys.remove(event.logicalKey);
                    if (isRecording) {
                      livePreview = buildDisplayString(heldKeys);
                    }
                  });
                }
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(24.w),
                    decoration: BoxDecoration(
                      color: context.semanticColors.hoverBackground,
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(
                        color: isRecording
                            ? context.semanticColors.primary
                            : context.semanticColors.border,
                        width: isRecording ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          isRecording
                              ? Iconsax.keyboard_copy
                              : (conflictingAction != null
                                    ? Iconsax.warning_2_copy
                                    : Iconsax.tick_circle_copy),
                          size: 32.sp,
                          color: isRecording
                              ? context.semanticColors.primary
                              : (conflictingAction != null
                                    ? Colors.orange
                                    : Colors.green),
                        ),
                        12.sH,
                        Text(
                          isRecording
                              ? (livePreview.isEmpty
                                    ? 'Press your key combination...'
                                    : '$livePreview + ...')
                              : recordedShortcut,
                          style: TextStyle(
                            color: (!isRecording && conflictingAction != null)
                                ? Colors.orange
                                : context.semanticColors.textPrimary,
                            fontSize: 16.sp,
                            fontWeight: (isRecording && livePreview.isEmpty)
                                ? FontWeight.normal
                                : FontWeight.bold,
                            fontFamily: (isRecording && livePreview.isEmpty)
                                ? null
                                : GoogleFonts.jetBrainsMono().fontFamily,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (isRecording && livePreview.isNotEmpty) ...[
                          8.sH,
                          Text(
                            'Now press a letter, number, or function key',
                            style: TextStyle(
                              color: context.semanticColors.textSecondary,
                              fontSize: 11.sp,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                        // Show conflict warning
                        if (!isRecording && conflictingAction != null) ...[
                          12.sH,
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12.w,
                              vertical: 8.h,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6.r),
                              border: Border.all(
                                color: Colors.red.withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Iconsax.warning_2_copy,
                                  size: 16.sp,
                                  color: Colors.red,
                                ),
                                8.sW,
                                Flexible(
                                  child: Text(
                                    'Already used by "$conflictingAction"',
                                    style: TextStyle(
                                      color: Colors.red,
                                      fontSize: 12.sp,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  16.sH,
                  Text(
                    'Current: $currentValue',
                    style: TextStyle(
                      color: context.semanticColors.textSecondary,
                      fontSize: 12.sp,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  focusNode.dispose();
                  Navigator.pop(dialogContext);
                },
                child: Text(
                  'Cancel',
                  style: TextStyle(color: context.semanticColors.textSecondary),
                ),
              ),
              if (!isRecording && recordedShortcut.isNotEmpty)
                TextButton(
                  onPressed: () {
                    setDialogState(() {
                      recordedShortcut = '';
                      livePreview = '';
                      heldKeys.clear();
                      conflictingAction = null;
                      isRecording = true;
                    });
                    focusNode.requestFocus();
                  },
                  child: Text(
                    'Re-record',
                    style: TextStyle(
                      color: context.semanticColors.textSecondary,
                    ),
                  ),
                ),
              ElevatedButton(
                onPressed:
                    !isRecording &&
                        recordedShortcut.isNotEmpty &&
                        conflictingAction == null
                    ? () {
                        // Save the new shortcut
                        final newShortcuts = Map<String, String>.from(
                          ref.read(settingsProvider).keyboardShortcuts,
                        );
                        newShortcuts[shortcutKey] = recordedShortcut;
                        notifier.setKeyboardShortcuts(newShortcuts);
                        focusNode.dispose();
                        Navigator.pop(dialogContext);
                        SnackbarUtils.showSuccess(
                          context,
                          message: 'Shortcut updated: $recordedShortcut',
                        );
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.semanticColors.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: context.semanticColors.primary
                      .withOpacity(0.3),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                ),
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Checks if a key is a modifier key
  bool _isModifierKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.control ||
        key == LogicalKeyboardKey.controlLeft ||
        key == LogicalKeyboardKey.controlRight ||
        key == LogicalKeyboardKey.shift ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight ||
        key == LogicalKeyboardKey.alt ||
        key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight ||
        key == LogicalKeyboardKey.meta ||
        key == LogicalKeyboardKey.metaLeft ||
        key == LogicalKeyboardKey.metaRight;
  }

  /// Gets a readable key name for a LogicalKeyboardKey
  String? _getKeyName(LogicalKeyboardKey key) {
    // Letters
    if (key == LogicalKeyboardKey.keyA) return 'A';
    if (key == LogicalKeyboardKey.keyB) return 'B';
    if (key == LogicalKeyboardKey.keyC) return 'C';
    if (key == LogicalKeyboardKey.keyD) return 'D';
    if (key == LogicalKeyboardKey.keyE) return 'E';
    if (key == LogicalKeyboardKey.keyF) return 'F';
    if (key == LogicalKeyboardKey.keyG) return 'G';
    if (key == LogicalKeyboardKey.keyH) return 'H';
    if (key == LogicalKeyboardKey.keyI) return 'I';
    if (key == LogicalKeyboardKey.keyJ) return 'J';
    if (key == LogicalKeyboardKey.keyK) return 'K';
    if (key == LogicalKeyboardKey.keyL) return 'L';
    if (key == LogicalKeyboardKey.keyM) return 'M';
    if (key == LogicalKeyboardKey.keyN) return 'N';
    if (key == LogicalKeyboardKey.keyO) return 'O';
    if (key == LogicalKeyboardKey.keyP) return 'P';
    if (key == LogicalKeyboardKey.keyQ) return 'Q';
    if (key == LogicalKeyboardKey.keyR) return 'R';
    if (key == LogicalKeyboardKey.keyS) return 'S';
    if (key == LogicalKeyboardKey.keyT) return 'T';
    if (key == LogicalKeyboardKey.keyU) return 'U';
    if (key == LogicalKeyboardKey.keyV) return 'V';
    if (key == LogicalKeyboardKey.keyW) return 'W';
    if (key == LogicalKeyboardKey.keyX) return 'X';
    if (key == LogicalKeyboardKey.keyY) return 'Y';
    if (key == LogicalKeyboardKey.keyZ) return 'Z';

    // Numbers
    if (key == LogicalKeyboardKey.digit0) return '0';
    if (key == LogicalKeyboardKey.digit1) return '1';
    if (key == LogicalKeyboardKey.digit2) return '2';
    if (key == LogicalKeyboardKey.digit3) return '3';
    if (key == LogicalKeyboardKey.digit4) return '4';
    if (key == LogicalKeyboardKey.digit5) return '5';
    if (key == LogicalKeyboardKey.digit6) return '6';
    if (key == LogicalKeyboardKey.digit7) return '7';
    if (key == LogicalKeyboardKey.digit8) return '8';
    if (key == LogicalKeyboardKey.digit9) return '9';

    // Function keys
    if (key == LogicalKeyboardKey.f1) return 'F1';
    if (key == LogicalKeyboardKey.f2) return 'F2';
    if (key == LogicalKeyboardKey.f3) return 'F3';
    if (key == LogicalKeyboardKey.f4) return 'F4';
    if (key == LogicalKeyboardKey.f5) return 'F5';
    if (key == LogicalKeyboardKey.f6) return 'F6';
    if (key == LogicalKeyboardKey.f7) return 'F7';
    if (key == LogicalKeyboardKey.f8) return 'F8';
    if (key == LogicalKeyboardKey.f9) return 'F9';
    if (key == LogicalKeyboardKey.f10) return 'F10';
    if (key == LogicalKeyboardKey.f11) return 'F11';
    if (key == LogicalKeyboardKey.f12) return 'F12';

    // Special keys
    if (key == LogicalKeyboardKey.enter) return 'Enter';
    if (key == LogicalKeyboardKey.space) return 'Space';
    if (key == LogicalKeyboardKey.tab) return 'Tab';
    if (key == LogicalKeyboardKey.escape) return 'Escape';
    if (key == LogicalKeyboardKey.backspace) return 'Backspace';
    if (key == LogicalKeyboardKey.delete) return 'Delete';

    return null;
  }
}

class _FluentSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _FluentSwitch({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 45.w,
        height: 25.h,
        padding: EdgeInsets.symmetric(horizontal: 3.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20.r),
          color: value ? context.semanticColors.primary : Colors.transparent,
          border: Border.all(
            color: value
                ? context.semanticColors.primary
                : context.semanticColors.textSecondary,
            width: 1.w,
          ),
        ),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 200),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 17.w,
                height: 17.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value
                      ? Colors.white
                      : context.semanticColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
