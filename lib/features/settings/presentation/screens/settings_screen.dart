import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_iconly/flutter_iconly.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  // State variables for toggles and inputs
  final TextEditingController _apiKeyController = TextEditingController();
  final GlobalKey _apiKeyInputKey = GlobalKey(); // Key for targeted scrolling
  bool _isApiKeyVisible = false;

  final ScrollController _scrollController = ScrollController();
  Timer? _debounceTimer;
  String? _apiKeyError;

  final TextEditingController _customPromptController = TextEditingController();
  Timer? _customPromptDebounceTimer;

  @override
  void initState() {
    super.initState();
    // Initialize controller with current settings
    final settings = ref.read(settingsProvider);
    _apiKeyController.text = settings.apiKey;
    _customPromptController.text = settings.customCommitPrompt;

    // Check if we need to scroll immediately
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(settingsScrollTriggerProvider)) {
        _handleScrollTrigger();
      }
    });
  }

  void _handleScrollTrigger() {
    // Reset the trigger
    ref.read(settingsScrollTriggerProvider.notifier).set(false);
    // Scroll to the API key input specifically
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
    _apiKeyController.dispose();
    _customPromptController.dispose();
    _scrollController.dispose();
    _debounceTimer?.cancel();
    _customPromptDebounceTimer?.cancel();
    super.dispose();
  }

  void _onApiKeyChanged(String value) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();

    // Simple validation
    if (value.isNotEmpty && value.length < 20) {
      setState(() => _apiKeyError = 'API Key seems too short');
    } else {
      setState(() => _apiKeyError = null);
    }

    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      if (_apiKeyError == null) {
        ref.read(settingsProvider.notifier).setApiKey(value);
      }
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

    ref.listen<SettingsModel>(settingsProvider, (previous, next) {
      if (next.apiKey != _apiKeyController.text) {
        _apiKeyController.text = next.apiKey;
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

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: EdgeInsets.all(32.w), // Reduced padding
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Settings',
                  style: TextStyle(
                    color: context.semanticColors.textPrimary,
                    fontSize: 24.sp, // Reduced font size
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
                32.sH,

                // Sections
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
                    Divider(color: context.semanticColors.border, height: 32.h),
                    _buildDropdownRow(
                      title: 'Font Size',
                      subtitle: 'Adjust the application text size.',
                      value: settings.fontSize,
                      items: ['Small', 'Medium', 'Large'],
                      onChanged: (val) => settingsNotifier.setFontSize(val!),
                    ),

                    Divider(color: context.semanticColors.border, height: 32.h),
                    _buildToggleRow(
                      title: 'Check for Updates',
                      subtitle:
                          'Automatically check for new versions on startup.',
                      value: settings.checkForUpdates,
                      onChanged: (val) =>
                          settingsNotifier.setCheckForUpdates(val),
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
                    Divider(color: context.semanticColors.border, height: 32.h),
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
                    Divider(color: context.semanticColors.border, height: 32.h),
                    _buildToggleRow(
                      title: 'Auto-commit and Push',
                      subtitle:
                          'Automatically commit and push changes after a set interval.',
                      value: settings.autoCommit,
                      onChanged: (val) => settingsNotifier.setAutoCommit(val),
                    ),
                    if (settings.autoCommit) ...[
                      Divider(
                        color: context.semanticColors.border,
                        height: 32.h,
                      ),
                      _buildDropdownRow(
                        title: 'Auto-Commit Interval',
                        subtitle: 'How often to automatically commit changes.',
                        value: settings.autoCommitInterval,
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
                            settingsNotifier.setAutoCommitInterval(val!),
                      ),
                      Divider(
                        color: context.semanticColors.border,
                        height: 32.h,
                      ),
                      _buildToggleRow(
                        title: 'Notify before auto-commit',
                        subtitle:
                            'Ask for confirmation before committing automatically.',
                        value: settings.notifyBeforeAutoCommit,
                        onChanged: (val) =>
                            settingsNotifier.setNotifyBeforeAutoCommit(val),
                      ),
                    ],
                  ],
                ),
                16.sH,
                _buildSection(
                  title: 'AI Assistant',
                  children: [
                    _buildInputRow(
                      title: 'Gemini API Key',
                      subtitle: 'Enter your personal Gemini API key.',
                      controller: _apiKeyController,
                      placeholder: '•' * 39,
                      isPassword: true,
                      isPasswordVisible: _isApiKeyVisible,
                      onVisibilityToggle: () {
                        setState(() {
                          _isApiKeyVisible = !_isApiKeyVisible;
                        });
                      },
                      onChanged: _onApiKeyChanged,
                      errorText: _apiKeyError,
                    ),
                    Divider(color: context.semanticColors.border, height: 32.h),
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
                    Divider(color: context.semanticColors.border, height: 32.h),
                    _buildCommitStyleSelector(
                      context,
                      settings,
                      settingsNotifier,
                    ),
                  ],
                ),
                16.sH,
                _buildSection(
                  title: 'Pro (Debug)',
                  children: [
                    _buildToggleRow(
                      title: 'Unlock Pro Features',
                      subtitle: 'Toggle this to test Pro features (Dev only).',
                      value: settings.isPro,
                      onChanged: (val) => settingsNotifier.setIsPro(val),
                    ),
                  ],
                ),
                16.sH,
                _buildSection(
                  title: 'Support',
                  children: [
                    _buildActionRow(
                      title: 'Send Feedback',
                      subtitle: 'Report bugs or request new features.',
                      // icon: IconlyLight.chat,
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
                  title: 'Keyboard Shortcuts',
                  children: [
                    ..._buildShortcutRows(context, settings, settingsNotifier),
                    12.sH,
                    TextButton.icon(
                      onPressed: () {
                        settingsNotifier.setKeyboardShortcuts(
                          SettingsModel.defaultShortcuts,
                        );
                        SnackbarUtils.showSuccess(
                          context,
                          message: 'Shortcuts reset to defaults',
                        );
                      },
                      icon: Icon(Icons.restore, size: 14.sp),
                      label: Text(
                        'Reset to Defaults',
                        style: TextStyle(fontSize: 12.sp),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: context.semanticColors.textSecondary,
                      ),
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
                        border: Border.all(color: Colors.red.withOpacity(0.3)),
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
                32.sH, // Bottom padding
              ],
            ),
          ),
        ),
      ],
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
                  Icons.chevron_right,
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
                  icon: SizedBox.shrink(),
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
                Icons.keyboard_arrow_down,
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

  Widget _buildInputRow({
    required String title,
    required String subtitle,
    required TextEditingController controller,
    String? placeholder,
    bool isPassword = false,
    bool isPasswordVisible = false,
    VoidCallback? onVisibilityToggle,
    ValueChanged<String>? onChanged,
    String? errorText,
  }) {
    return Container(
      key: title == 'Gemini API Key' ? _apiKeyInputKey : null,
      child: Row(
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
          SizedBox(
            width: 280.w, // Increased width
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              obscureText: isPassword && !isPasswordVisible,
              textAlignVertical: TextAlignVertical.center,
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 13.sp,
              ),
              decoration: InputDecoration(
                hintText: placeholder,
                hintStyle: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 13.sp,
                ),
                filled: true,
                isDense: true,
                fillColor: context.semanticColors.sidebarBackground,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12.w,
                  vertical: 6.h,
                ),
                suffixIcon: isPassword
                    ? IconButton(
                        icon: Icon(
                          isPasswordVisible
                              ? IconlyLight.show
                              : IconlyLight.hide,
                          color: context.semanticColors.textSecondary,
                          size: 20.sp,
                        ),
                        onPressed: onVisibilityToggle,
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6.r),
                  borderSide: BorderSide(color: context.semanticColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6.r),
                  borderSide: BorderSide(color: context.semanticColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6.r),
                  borderSide: BorderSide(color: context.semanticColors.primary),
                ),
                errorText: errorText,
              ),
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
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: context.semanticColors.sidebarBackground,
                borderRadius: BorderRadius.circular(6.r),
                border: Border.all(color: context.semanticColors.border),
              ),
              child: Text(
                shortcutValue,
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 12.sp,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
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
