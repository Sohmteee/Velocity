import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/ai_service.dart';
import 'package:velocity/core/services/keyboard_shortcuts_service.dart';
import 'package:velocity/features/command_palette/presentation/providers/command_palette_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';
import 'package:velocity/core/services/git_service.dart';
import 'package:velocity/core/utils/git_error_dialogs.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';
import 'package:velocity/features/dashboard/presentation/providers/project_initialization_provider.dart';
import 'package:velocity/features/dashboard/presentation/screens/commit_history_screen.dart';
import 'package:velocity/features/dashboard/presentation/screens/connect_repo_screen.dart';
import 'package:velocity/features/dashboard/presentation/screens/initialize_git_screen.dart';
import 'package:velocity/features/dashboard/presentation/widgets/project_overview.dart';
import 'package:velocity/features/dashboard/presentation/widgets/project_overview_skeleton.dart';
import 'package:velocity/features/file_tree/presentation/widgets/file_tree_panel.dart';
import 'package:velocity/features/ci_cd/presentation/widgets/ci_cd_panel.dart';
import 'package:velocity/features/conflicts/presentation/widgets/conflict_resolution_panel.dart';
import 'package:velocity/features/code_review/presentation/widgets/code_review_panel.dart';
import 'package:velocity/features/issues/presentation/widgets/issues_panel.dart';
import 'package:velocity/features/pull_requests/presentation/widgets/pull_requests_panel.dart';
import 'package:velocity/features/repo_stats/presentation/screens/repo_stats_screen.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';
import 'package:velocity/features/tests/presentation/widgets/test_runner_screen.dart';

class ProjectScreen extends ConsumerStatefulWidget {
  final Project project;

  const ProjectScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends ConsumerState<ProjectScreen>
    with WidgetsBindingObserver {
  bool _isLoading = true;
  String _loadingText = 'Checking project status...';
  bool _isGitRepo = false;
  String? _remoteUrl;
  bool _skippedRemoteSetup = false;
  int _dashboardRefreshKey = 0;
  bool _isAutoCommitting = false;
  bool _isRefreshing = false;
  bool _showCommitHistory = false;
  bool _showFileTree = false;
  bool _showRepoStats = false;
  bool _showCodeReview = false;
  bool _showCiCd = false;
  bool _showPullRequests = false;
  bool _showIssues = false;
  bool _showConflicts = false;
  bool _showTests = false;
  StreamSubscription<({String path, String status})>?
  _autoCommitStatusSubscription;
  StreamSubscription<String>? _commitRequestSubscription;
  final FocusNode _shortcutsFocusNode = FocusNode(
    debugLabel: 'ProjectScreenShortcuts',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkProjectStatus();

    // Listen for auto commit status updates
    _autoCommitStatusSubscription = ref
        .read(autoCommitServiceProvider)
        .statusStream
        .listen((event) {
          if (event.path == widget.project.path && mounted) {
            if (event.status.isEmpty) {
              // Done
              setState(() {
                _isAutoCommitting = false;
                _loadingText = '';
              });
              // Defer provider invalidation to after current frame
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  // Refresh providers
                  ref.invalidate(projectStatusProvider(widget.project.path));
                  ref.invalidate(recentCommitsProvider(widget.project.path));
                  ref.invalidate(syncStatusProvider(widget.project.path));
                  ref.invalidate(commitActivityProvider(widget.project.path));
                  ref.invalidate(totalCommitCountProvider(widget.project.path));
                }
              });
              setState(() => _dashboardRefreshKey++);
            } else {
              // In progress
              setState(() {
                _isAutoCommitting = true;
                _loadingText = event.status;
              });
            }
          }
        });

    // Listen for manual commit requests from AutoPush when AutoCommit is disabled
    _commitRequestSubscription = ref
        .read(autoCommitServiceProvider)
        .commitRequestStream
        .listen((path) {
          if (path == widget.project.path && mounted) {
            // Bring up the manual commit dialog
            _showManualCommitDialog();
          }
        });

    // Check initial status
    final currentStatus = ref
        .read(autoCommitServiceProvider)
        .getStatus(widget.project.path);
    if (currentStatus != null) {
      setState(() {
        _isAutoCommitting = true;
        _loadingText = currentStatus;
      });
    }

    // Request focus for keyboard shortcuts. Best-effort — we no longer
    // *rely* on focus thanks to the HardwareKeyboard handler below, but
    // it still helps for shortcuts that should work alongside text fields.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _shortcutsFocusNode.requestFocus();
      }
    });

    // Focus-independent keyboard handler. Flutter's Focus tree gets brittle
    // after any TextField / dialog interaction (autofocus doesn't always
    // reclaim primary focus), so we register a HardwareKeyboard handler that
    // fires regardless of which widget currently has focus. The handler
    // skips when the focused node belongs to a text input — typing in fields
    // continues to work normally.
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _pollingTimer?.cancel();
    _fetchTimer?.cancel();
    _autoCommitStatusSubscription?.cancel();
    _commitRequestSubscription?.cancel();
    _watcherSubscription?.cancel();
    _shortcutsFocusNode.dispose();
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Returns true when the focused widget is a text input — we skip our
  /// shortcuts in that case so typing into commit messages / search fields
  /// behaves normally.
  bool _focusIsInTextInput() {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null) return false;
    final ctx = primary.context;
    if (ctx == null) return false;
    // EditableText is the underlying widget for TextField / TextFormField.
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  /// HardwareKeyboard event handler. Walks the user's shortcut bindings and
  /// fires the matching action. Returns true to mark the event handled so
  /// it doesn't propagate further.
  bool _handleHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (!mounted || _isLoading) return false;
    if (_focusIsInTextInput()) return false;

    final shortcuts = ref.read(
      settingsProvider.select((s) => s.keyboardShortcuts),
    );
    final bindings = _buildKeyboardShortcuts(shortcuts);
    final keyboard = HardwareKeyboard.instance;
    for (final entry in bindings.entries) {
      if (entry.key.accepts(event, keyboard)) {
        entry.value();
        return true;
      }
    }
    return false;
  }

  @override
  void didUpdateWidget(ProjectScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.project.path != widget.project.path) {
      _checkProjectStatus();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pollingTimer?.cancel();
    } else if (state == AppLifecycleState.resumed) {
      _startListeningToWatcher();
    }
  }

  Future<void> _checkProjectStatus() async {
    setState(() {
      _isLoading = true;
      _loadingText = 'Checking project status...';
    });
    try {
      final git = ref.read(gitServiceProvider);
      final path = widget.project.path;

      // Run isGitRepo and getRemote in parallel — the legacy implementation
      // ran them sequentially (extra ~50-150ms on warm cache, more on cold).
      // getRemote returns null gracefully for non-git directories, so it's
      // safe to fire optimistically.
      final results = await Future.wait<Object?>([
        git.isGitRepo(path),
        git.getRemote(path).catchError((_) => null),
      ]);
      final isGit = results[0] as bool;
      final remote = isGit ? results[1] as String? : null;

      // Kick off only the cheap provider eagerly — heavier ones
      // (commitActivity / recentCommits / totalCount) walk the full git log
      // and would block the main isolate if all 5 fire at once. The cards
      // mount their own watchers, so anything we don't prefetch here just
      // loads when its card appears.
      if (isGit && mounted) {
        ref.read(projectStatusProvider(path).future);
        ref.read(syncStatusProvider(path).future);
      }

      if (mounted) {
        setState(() {
          _isGitRepo = isGit;
          _remoteUrl = remote;
          _isLoading = false;
          _loadingText = '';
        });

        // Skeleton → real screen swap remounts the Focus subtree. autofocus
        // doesn't always reclaim primary focus when a sibling (text field,
        // dialog) was the last focus owner, so we ask explicitly. Without
        // this, project-scoped shortcuts (commit, push, stash…) silently
        // no-op until the user clicks somewhere.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _shortcutsFocusNode.requestFocus();
        });

        if (_isGitRepo) {
          _startListeningToWatcher();
        }
      }
    } on GitDubiousOwnershipException catch (e) {
      if (mounted) {
        final settings = ref.read(settingsProvider);
        if (settings.autoFixGitOwnership) {
          try {
            await ref.read(gitServiceProvider).fixDubiousOwnership(e.path);
            if (mounted) {
              SnackbarUtils.showSuccess(
                context,
                message: 'Auto-resolved Git ownership issue',
              );
              _checkProjectStatus(); // Retry after fixing
              return;
            }
          } catch (fixError) {
            debugPrint('Failed to auto-fix dubious ownership: $fixError');
          }
        }

        setState(() {
          _isLoading = false;
          _loadingText = '';
        });

        await GitErrorDialogs.showDubiousOwnershipDialog(
          context,
          e,
          ref.read(gitServiceProvider),
          () => _checkProjectStatus(), // Retry after fixing
          autoFixEnabled: settings.autoFixGitOwnership,
          onAutoFixChanged: (value) =>
              ref.read(settingsProvider.notifier).setAutoFixGitOwnership(value),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadingText = '';
        });
        // Optionally show error
      }
    }
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return; // Prevent double-refresh

    setState(() => _isRefreshing = true);

    try {
      // Invalidate all relevant providers to force a fresh fetch from Git
      ref.invalidate(projectStatusProvider(widget.project.path));
      ref.invalidate(syncStatusProvider(widget.project.path));
      ref.invalidate(recentCommitsProvider(widget.project.path));
      ref.invalidate(commitActivityProvider(widget.project.path));
      ref.invalidate(totalCommitCountProvider(widget.project.path));
      ref.invalidate(diffStatsProvider(widget.project.path));
      ref.invalidate(remoteUrlProvider(widget.project.path));
      ref.invalidate(currentBranchProvider(widget.project.path));
      ref.invalidate(branchListProvider(widget.project.path));
      ref.invalidate(stashListProvider(widget.project.path));

      // Re-check git status inline (without _checkProjectStatus which
      // manages _isLoading and replaces the entire UI with a spinner).
      final isGit = await ref
          .read(gitServiceProvider)
          .isGitRepo(widget.project.path);
      String? remote;
      if (isGit) {
        remote = await ref
            .read(gitServiceProvider)
            .getRemote(widget.project.path);
      }
      if (mounted) {
        setState(() {
          _isGitRepo = isGit;
          _remoteUrl = remote;
        });
        if (_isGitRepo) {
          _startListeningToWatcher();
        }
      }

      // Wait for key providers to finish reloading so the spinner stays
      // visible until fresh data is actually rendered.
      await Future.wait([
        ref.read(projectStatusProvider(widget.project.path).future),
        ref.read(recentCommitsProvider(widget.project.path).future),
        ref.read(syncStatusProvider(widget.project.path).future),
      ]);

      // Trigger a manual fetch for remote updates
      // ignore: unused_result
      ref.read(fetchRemoteProvider(widget.project.path));

      if (mounted) {
        setState(() => _dashboardRefreshKey++);
        SnackbarUtils.showSuccess(context, message: 'Project refreshed');
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, message: 'Refresh failed: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Timer? _debounceTimer;
  Timer? _pollingTimer;
  Timer? _fetchTimer;
  StreamSubscription? _watcherSubscription;

  void _startListeningToWatcher() {
    debugPrint(
      'ProjectScreen: Listening to global watcher for ${widget.project.path}',
    );

    final watcherService = ref.read(watcherServiceProvider);

    _watcherSubscription?.cancel();
    _watcherSubscription = watcherService.events.listen((path) {
      if (path.startsWith(widget.project.path)) {
        if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
        // Reduce debounce to 500ms for snappier updates
        _debounceTimer = Timer(const Duration(milliseconds: 500), () {
          _handleFileChange(path);
        });
      }
    });

    // 2. Polling Fallback (Secondary) - extended to 30 seconds
    // File watcher handles immediate changes, this is just for missed events
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && !_isAutoCommitting && !_isLoading) {
        // Only refresh status (fast local operation)
        ref.invalidate(projectStatusProvider(widget.project.path));
      }
    });

    // 3. Periodic fetch (every 60 seconds) - to check for remote changes
    _fetchTimer?.cancel();
    _fetchTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted && !_isAutoCommitting && !_isLoading) {
        // Fetch remote updates in background
        ref.read(fetchRemoteProvider(widget.project.path));
      }
    });

    // Initial fetch on load - delay to reduce startup congestion
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && !_isAutoCommitting && !_isLoading) {
        ref.read(fetchRemoteProvider(widget.project.path));
      }
    });
  }

  void _handleFileChange(String path) async {
    // Skip refresh if auto-committing, loading, or already refreshing to avoid
    // index.lock contention and duplicate invalidation cascades
    if (_isAutoCommitting || _isLoading || _isRefreshing) {
      debugPrint('ProjectScreen: Skipping refresh due to active operation');
      return;
    }

    debugPrint('ProjectScreen: Handling change for $path');

    // Force refresh status to trigger UI update immediately
    ref.invalidate(projectStatusProvider(widget.project.path));

    // Notify AutoCommitService of change (ignore .git changes)
    if (!path.contains('.git') && !path.contains(r'\.git')) {
      ref.read(autoCommitServiceProvider).onProjectChange(widget.project.path);
    }

    // Only refresh sync status (fetch) if .git changes
    // But ignore FETCH_HEAD and remote refs to avoid infinite loops where fetch triggers a change which triggers fetch
    if (path.contains('.git') || path.contains(r'\.git')) {
      if (!path.contains('FETCH_HEAD') &&
          !path.contains('refs/remotes') &&
          !path.contains(r'refs\remotes')) {
        ref.invalidate(syncStatusProvider(widget.project.path));
      }
    }
    // No setState/_dashboardRefreshKey++ here — provider invalidation
    // naturally triggers rebuilds via ref.watch in ProjectOverview.
  }

  Future<void> _handlePush() async {
    final settings = ref.read(settingsProvider);
    developer.log('Handle Push: Auto Commit: ${settings.autoCommit}');

    // Check if there are changes to commit
    final statusAsync = ref.read(projectStatusProvider(widget.project.path));
    final status = statusAsync.value ?? [];
    final hasChanges = status.isNotEmpty;

    if (!hasChanges) {
      // No changes to commit, just push
      await _performPushOnly();
    } else {
      if (settings.autoCommit) {
        if (settings.apiConfigs.isEmpty) {
          developer.log('API Key is empty, showing dialog');
          await _showMissingApiKeyDialog();
          return;
        }
        await _performAutoCommit();
      } else {
        await _showManualCommitDialog();
      }
    }
  }

  Future<void> _performPushOnly() async {
    setState(() {
      _isAutoCommitting = true;
      _loadingText = 'Pushing changes...';
    });
    try {
      await ref.read(gitServiceProvider).push(widget.project.path);

      // Refresh
      ref.invalidate(syncStatusProvider(widget.project.path));
      ref.invalidate(commitActivityProvider(widget.project.path));
      ref.invalidate(totalCommitCountProvider(widget.project.path));

      if (mounted) {
        setState(() {
          _dashboardRefreshKey++;
        });
        SnackbarUtils.showSuccess(context, message: 'Pushed successfully');
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, message: 'Push failed: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAutoCommitting = false;
          _loadingText = '';
        });
      }
    }
  }

  Future<void> _performAutoCommit() async {
    // Delegate to service
    await ref
        .read(autoCommitServiceProvider)
        .performAutoCommit(widget.project.path);
  }

  void _cancelAutoCommit() {
    setState(() {
      _isAutoCommitting = false;
    });
    SnackbarUtils.showInfo(context, message: 'Process cancelled');
  }

  // Keyboard shortcut handlers
  Future<void> _handleStageAll() async {
    if (_isAutoCommitting) return;
    try {
      await ref.read(gitServiceProvider).add(widget.project.path);
      ref.invalidate(projectStatusProvider(widget.project.path));
      if (mounted) {
        SnackbarUtils.showSuccess(context, message: 'All changes staged');
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, message: 'Failed to stage: $e');
      }
    }
  }

  Future<void> _handleUndoCommit() async {
    if (_isAutoCommitting) return;
    try {
      await ref.read(gitServiceProvider).undoLastCommit(widget.project.path);
      ref.invalidate(projectStatusProvider(widget.project.path));
      ref.invalidate(recentCommitsProvider(widget.project.path));
      if (mounted) {
        SnackbarUtils.showSuccess(context, message: 'Last commit undone');
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, message: 'Failed to undo: $e');
      }
    }
  }

  Future<void> _handleStash() async {
    if (_isAutoCommitting) return;
    try {
      await ref.read(gitServiceProvider).stash(widget.project.path);
      ref.invalidate(projectStatusProvider(widget.project.path));
      ref.invalidate(stashListProvider(widget.project.path));
      if (mounted) {
        SnackbarUtils.showSuccess(context, message: 'Changes stashed');
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, message: 'Failed to stash: $e');
      }
    }
  }

  Future<void> _handleUnstash() async {
    if (_isAutoCommitting) return;
    try {
      await ref.read(gitServiceProvider).stashPop(widget.project.path);
      ref.invalidate(projectStatusProvider(widget.project.path));
      ref.invalidate(stashListProvider(widget.project.path));
      if (mounted) SnackbarUtils.showSuccess(context, message: 'Stash applied');
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, message: 'Failed to unstash: $e');
      }
    }
  }

  Future<void> _showMissingApiKeyDialog() async {
    await showDialog(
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
        title: const Text('Gemini API Key Missing'),
        content: const Text(
          'To use Smart Push with AI-generated commit messages, you need to provide a Gemini API key.',
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final Uri url = Uri.parse('https://aistudio.google.com/api-keys');
              try {
                if (!await launchUrl(url)) {
                  if (mounted) {
                    SnackbarUtils.showError(
                      context,
                      message: 'Could not launch URL',
                    );
                  }
                }
              } catch (e) {
                if (mounted) {
                  SnackbarUtils.showError(
                    context,
                    message: 'Error launching URL: $e',
                  );
                }
              }
            },
            child: Text(
              'Get Key',
              style: TextStyle(color: context.semanticColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // Navigate to Settings
              ref
                  .read(dashboardTabProvider.notifier)
                  .setTab(DashboardTab.settings); // Switch to Settings tab
              ref
                  .read(activeTabPathProvider.notifier)
                  .set(null); // Clear active project

              // Trigger scroll to bottom to show API key field
              ref.read(settingsScrollTriggerProvider.notifier).set(true);
            },
            child: Text(
              'Enter Key',
              style: TextStyle(color: context.semanticColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showManualCommitDialog() async {
    final settings = ref.read(settingsProvider);
    final autoCommitService = ref.read(autoCommitServiceProvider);
    final statusNotifier = ValueNotifier<String>(
      "Generating commit message...",
    );

    // Show loading dialog while generating message
    developer.log('Showing loading dialog...');
    showDialog(
      context: context,
      barrierDismissible: false,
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
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            16.sH,
            ValueListenableBuilder<String>(
              valueListenable: statusNotifier,
              builder: (context, status, _) => Text(
                status,
                textAlign: TextAlign.center,
                style: GoogleFonts.lexend(fontSize: 16.sp),
              ),
            ),
          ],
        ),
      ),
    );

    String initialMessage = '';
    bool dialogClosed = false; // Track if we've already closed the dialog
    try {
      developer.log('Manual Commit: Getting git diff of worktree...');
      // Get diff of worktree (unstaged changes) - DON'T stage yet to avoid leaving files staged on failure
      final diff = await ref.read(gitServiceProvider).runGitCommand([
        'diff',
      ], widget.project.path);

      // Also check for untracked files
      final status = await ref
          .read(gitServiceProvider)
          .getStatus(widget.project.path);
      final hasUntracked = status.any((s) => s.startsWith('??'));

      developer.log(
        'Manual Commit: Git diff length: ${diff.length}, hasUntracked: $hasUntracked',
      );

      if (diff.trim().isEmpty && !hasUntracked) {
        developer.log('Manual Commit: Diff is empty');
        dialogClosed = true;
        if (mounted) Navigator.pop(context); // Close loading
        if (mounted) {
          SnackbarUtils.showInfo(context, message: 'No changes to commit');
        }
        return;
      }

      developer.log(
        'Manual Commit: Generating commit message with failover support...',
      );
      initialMessage = await autoCommitService.generateMessageWithFailover(
        diff: diff.isEmpty ? 'Added new untracked files' : diff,
        settings: settings,
        onStatusUpdate: (status) => statusNotifier.value = status,
      );
      developer.log('Manual Commit: Message generated: $initialMessage');
    } on QuotaExceededException catch (e) {
      developer.log('Manual Commit: API quota exceeded: $e');
      dialogClosed = true;
      if (mounted) Navigator.pop(context); // Close loading
      if (mounted) {
        SnackbarUtils.showException(context, exception: e);
      }
      return;
    } catch (e) {
      developer.log('Manual Commit: Error generating message: $e');
      final errorStr = e.toString().toLowerCase();

      // Check if the error is about empty API key
      if (errorStr.contains('no ai api keys configured') ||
          errorStr.contains('api key is empty')) {
        dialogClosed = true;
        if (mounted) Navigator.pop(context); // Close loading
        if (mounted) await _showMissingApiKeyDialog();
        return;
      }

      // Check if the error is about invalid API key
      if (errorStr.contains('api key not valid') ||
          errorStr.contains('invalid api key') ||
          errorStr.contains('api_key_invalid')) {
        dialogClosed = true;
        if (mounted) Navigator.pop(context); // Close loading
        if (mounted) {
          SnackbarUtils.showError(
            context,
            title: 'Key Check Needed',
            message:
                'One or more of your AI API keys are invalid. Please check your keys in Settings.',
          );
        }
        return;
      }

      initialMessage = 'Failed to generate message: $e';
    } finally {
      statusNotifier.dispose();
      if (!dialogClosed) {
        developer.log('Manual Commit: Closing loading dialog');
        if (mounted) Navigator.pop(context); // Close loading
      }
    }

    if (!mounted) return;

    final messageController = TextEditingController(text: initialMessage);

    await showDialog(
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
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Manual Commit & Push',
              style: GoogleFonts.lexend(
                color: context.semanticColors.textPrimary,
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
            IconButton(
              icon: Icon(
                Iconsax.close_circle_copy,
                color: context.semanticColors.textSecondary,
              ),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
        content: SizedBox(
          width: 500.w,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'AI Generated Commit Message',
                style: GoogleFonts.lexend(
                  color: context.semanticColors.textPrimary,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
              8.sH,
              TextField(
                controller: messageController,
                maxLines: 5,
                style: GoogleFonts.lexend(
                  color: context.semanticColors.textPrimary,
                  fontSize: 16.sp,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: context.semanticColors.hoverBackground,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8.r),
                    borderSide: BorderSide.none,
                  ),
                  hintText: 'Enter commit message...',
                  hintStyle: GoogleFonts.lexend(
                    color: context.semanticColors.textSecondary,
                    fontSize: 16.sp,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(
                color: context.semanticColors.textSecondary,
                fontSize: 16.sp,
              ),
            ),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.pop(context);
              await _performManualCommit(messageController.text);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: context.semanticColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
              textStyle: GoogleFonts.lexend(fontSize: 16.sp),
            ),
            icon: const Icon(Iconsax.export_1_copy, size: 16),
            label: const Text('Commit & Push'),
          ),
        ],
      ),
    );
  }

  Future<void> _performManualCommit(String message) async {
    // Don't set _isLoading = true here to avoid full screen blocking
    // We can use _isAutoCommitting (maybe rename to _isCommitting) to show progress in ProjectOverview
    setState(() => _isAutoCommitting = true);
    try {
      await ref.read(gitServiceProvider).add(widget.project.path);
      await ref.read(gitServiceProvider).commit(widget.project.path, message);
      await ref.read(gitServiceProvider).push(widget.project.path);

      // Delay to ensure git operations and FS updates are propagated
      await Future.delayed(const Duration(milliseconds: 2000));

      // Invalidate providers directly to ensure UI update
      ref.invalidate(projectStatusProvider(widget.project.path));
      ref.invalidate(recentCommitsProvider(widget.project.path));
      ref.invalidate(syncStatusProvider(widget.project.path));
      ref.invalidate(commitActivityProvider(widget.project.path));
      ref.invalidate(totalCommitCountProvider(widget.project.path));

      setState(() {
        _dashboardRefreshKey++;
      });
    } on GitDubiousOwnershipException catch (e) {
      if (mounted) {
        final settings = ref.read(settingsProvider);
        if (settings.autoFixGitOwnership) {
          try {
            await ref.read(gitServiceProvider).fixDubiousOwnership(e.path);
            if (mounted) {
              SnackbarUtils.showSuccess(
                context,
                message: 'Auto-resolved Git ownership issue',
              );
              _performManualCommit(message); // Retry after fixing
              return;
            }
          } catch (fixError) {
            debugPrint('Failed to auto-fix dubious ownership: $fixError');
          }
        }

        await GitErrorDialogs.showDubiousOwnershipDialog(
          context,
          e,
          ref.read(gitServiceProvider),
          () => _performManualCommit(message),
          autoFixEnabled: settings.autoFixGitOwnership,
          onAutoFixChanged: (value) =>
              ref.read(settingsProvider.notifier).setAutoFixGitOwnership(value),
        );
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: context.semanticColors.background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8.r),
            ),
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
            title: const Text('Error'),
            content: Text(_cleanErrorMessage(e.toString())),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'OK',
                  style: GoogleFonts.lexend(
                    color: context.semanticColors.textPrimary,
                    fontSize: 16.sp,
                  ),
                ),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAutoCommitting = false);
    }
  }

  String _cleanErrorMessage(String message) {
    return message
        .replaceAll('Exception: ', '')
        .replaceAll(RegExp(r'^(error|fatal|hint):\s*', multiLine: true), '')
        .trim();
  }

  /// Handle close tab shortcut (Ctrl+W)
  /// Mimics the sidebar X button behavior
  void _handleCloseTab() {
    final projectPath = widget.project.path;
    final allProjects = ref.read(projectTabsProvider);
    final index = allProjects.indexWhere((p) => p.path == projectPath);

    if (allProjects.length <= 1) {
      // Closing the last tab, go to Home
      ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.home);
      ref.read(activeTabPathProvider.notifier).set(null);
    } else {
      // Navigate to adjacent tab before closing
      // If first tab (index 0), go to next; otherwise go to previous
      Project nextProject;
      if (index == 0) {
        nextProject = allProjects[index + 1];
      } else {
        nextProject = allProjects[index - 1];
      }
      ref.read(activeTabPathProvider.notifier).set(nextProject.path);
    }

    // Now close the tab
    ref.read(projectTabsProvider.notifier).closeTab(projectPath);
  }

  /// Switches to a sub-screen, clearing all other sub-screen flags.
  void _showSubScreen({
    bool commitHistory = false,
    bool repoStats = false,
    bool codeReview = false,
    bool ciCd = false,
    bool pullRequests = false,
    bool issues = false,
    bool conflicts = false,
    bool tests = false,
  }) {
    setState(() {
      _showCommitHistory = commitHistory;
      _showRepoStats = repoStats;
      _showCodeReview = codeReview;
      _showCiCd = ciCd;
      _showPullRequests = pullRequests;
      _showIssues = issues;
      _showConflicts = conflicts;
      _showTests = tests;
    });
    // Returning to the overview (all flags false) remounts the Focus
    // subtree under our shortcuts node — re-claim it so commit/push/etc
    // start firing again without requiring an extra click.
    final returningToOverview = !commitHistory &&
        !repoStats &&
        !codeReview &&
        !ciCd &&
        !pullRequests &&
        !issues &&
        !conflicts &&
        !tests;
    if (returningToOverview) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _shortcutsFocusNode.requestFocus();
      });
    }
  }

  /// Handle actions dispatched from the command palette
  Future<void> _handleCommandPaletteAction(String action) async {
    switch (action) {
      case 'stageAll':
        await _handleStageAll();
      case 'commit':
        await _showManualCommitDialog();
      case 'push':
        await _handlePush();
      case 'pull':
        await _handlePull();
      case 'undoCommit':
        await _handleUndoCommit();
      case 'stash':
        await _handleStash();
      case 'unstash':
        await _handleUnstash();
      case 'refresh':
        await _handleRefresh();
      case 'createBranch':
        await _showCreateBranchDialog();
      case 'toggleFileTree':
        setState(() => _showFileTree = !_showFileTree);
      case 'viewStats':
        _showSubScreen(repoStats: true);
      case 'codeReview':
        _showSubScreen(codeReview: true);
      case 'cicd':
        _showSubScreen(ciCd: true);
      case 'pullRequests':
        _showSubScreen(pullRequests: true);
      case 'issues':
        _showSubScreen(issues: true);
      case 'conflicts':
        _showSubScreen(conflicts: true);
      case 'runTests':
        _showSubScreen(tests: true);
      case 'keyboardShortcuts':
        ref.read(settingsTabProvider.notifier).set(2);
        ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.settings);
        ref.read(activeTabPathProvider.notifier).set(null);
      default:
        if (action.startsWith('switchBranch:')) {
          final branch = action.substring('switchBranch:'.length);
          await _switchBranch(branch);
        }
    }
  }

  Future<void> _handlePull() async {
    if (_isAutoCommitting) return;
    setState(() {
      _isAutoCommitting = true;
      _loadingText = 'Pulling from remote...';
    });
    try {
      await ref.read(gitServiceProvider).pull(widget.project.path);
      ref.invalidate(projectStatusProvider(widget.project.path));
      ref.invalidate(syncStatusProvider(widget.project.path));
      ref.invalidate(recentCommitsProvider(widget.project.path));
      if (mounted) {
        setState(() => _dashboardRefreshKey++);
        SnackbarUtils.showSuccess(context, message: 'Pulled successfully');
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, message: 'Pull failed: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAutoCommitting = false;
          _loadingText = '';
        });
      }
    }
  }

  Future<void> _switchBranch(String branchName) async {
    try {
      await ref
          .read(gitServiceProvider)
          .switchBranch(widget.project.path, branchName);
      ref.invalidate(currentBranchProvider(widget.project.path));
      ref.invalidate(projectStatusProvider(widget.project.path));
      ref.invalidate(recentCommitsProvider(widget.project.path));
      ref.invalidate(syncStatusProvider(widget.project.path));
      if (mounted) {
        setState(() => _dashboardRefreshKey++);
        SnackbarUtils.showSuccess(
          context,
          message: 'Switched to $branchName',
        );
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(
          context,
          message: 'Failed to switch branch: $e',
        );
      }
    }
  }

  Future<void> _showCreateBranchDialog() async {
    final controller = TextEditingController();
    final branchName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).scaffoldBackgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        title: const Text('Create Branch'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Branch name',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => Navigator.of(ctx).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (branchName == null || branchName.trim().isEmpty) return;

    try {
      await ref
          .read(gitServiceProvider)
          .createBranch(widget.project.path, branchName.trim());
      ref.invalidate(currentBranchProvider(widget.project.path));
      ref.invalidate(branchListProvider(widget.project.path));
      if (mounted) {
        SnackbarUtils.showSuccess(
          context,
          message: 'Created branch: ${branchName.trim()}',
        );
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(
          context,
          message: 'Failed to create branch: $e',
        );
      }
    }
  }

  /// Build keyboard shortcuts map from settings
  Map<ShortcutActivator, VoidCallback> _buildKeyboardShortcuts(
    Map<String, String> shortcuts,
  ) {
    final result = <ShortcutActivator, VoidCallback>{};

    for (final entry in shortcuts.entries) {
      final activator = KeyboardShortcutsService.parseShortcut(entry.value);
      if (activator == null) continue;

      switch (entry.key) {
        case 'stageAll':
          result[activator] = _handleStageAll;
          break;
        case 'commit':
          result[activator] = _showManualCommitDialog;
          break;
        case 'push':
          result[activator] = _handlePush;
          break;
        case 'undoCommit':
          result[activator] = _handleUndoCommit;
          break;
        case 'stash':
          result[activator] = _handleStash;
          break;
        case 'unstash':
          result[activator] = _handleUnstash;
          break;
        case 'closeTab':
          result[activator] = _handleCloseTab;
          break;
        case 'repoStats':
          result[activator] = () => _showSubScreen(repoStats: true);
          break;
        case 'codeReview':
          result[activator] = () => _showSubScreen(codeReview: true);
          break;
        case 'ciCd':
          result[activator] = () => _showSubScreen(ciCd: true);
          break;
        case 'pullRequests':
          result[activator] = () => _showSubScreen(pullRequests: true);
          break;
        case 'issues':
          result[activator] = () => _showSubScreen(issues: true);
          break;
        case 'conflicts':
          result[activator] = () => _showSubScreen(conflicts: true);
          break;
        case 'runTests':
          result[activator] = () => _showSubScreen(tests: true);
          break;
        case 'keyboardShortcuts':
          result[activator] = () {
            ref.read(settingsTabProvider.notifier).set(2);
            ref
                .read(dashboardTabProvider.notifier)
                .setTab(DashboardTab.settings);
            ref.read(activeTabPathProvider.notifier).set(null);
          };
          break;
      }
    }

    // Fixed (non-rebindable) shortcut: Ctrl+R refreshes the project overview.
    result[const SingleActivator(LogicalKeyboardKey.keyR, control: true)] =
        _handleRefresh;

    // Ctrl+B toggles the file tree panel.
    result[const SingleActivator(LogicalKeyboardKey.keyB, control: true)] =
        () => setState(() => _showFileTree = !_showFileTree);

    return result;
  }

  @override
  Widget build(BuildContext context) {
    // Listen for command palette actions (must be in build, not initState)
    ref.listen<String?>(commandPaletteActionProvider, (_, action) {
      if (action == null || !mounted) return;
      ref.read(commandPaletteActionProvider.notifier).state = null;
      _handleCommandPaletteAction(action);
    });

    if (_isLoading) {
      return Container(
        color: context.semanticColors.background,
        child: ProjectOverviewSkeleton(
          statusText: _loadingText.isEmpty ? 'Loading…' : _loadingText,
        ),
      );
    }

    if (!_isGitRepo) {
      return InitializeGitScreen(
        projectPath: widget.project.path,
        onInitialize: () async {
          setState(() {
            _isLoading = true;
            _loadingText = 'Initializing repository...';
          });
          try {
            await ref.read(gitServiceProvider).init(widget.project.path);
            if (mounted) {
              SnackbarUtils.showSuccess(
                context,
                message: 'Initialized Git repository',
              );
            }
            _checkProjectStatus();
          } catch (e) {
            if (mounted) {
              setState(() {
                _isLoading = false;
                _loadingText = '';
              });
              SnackbarUtils.showError(
                context,
                message: 'Failed to initialize: $e',
              );
            }
          }
        },
      );
    }

    if (_remoteUrl == null && !_skippedRemoteSetup) {
      return ConnectRepoScreen(
        onConnect: (url) async {
          setState(() {
            _isLoading = true;
            _loadingText = 'Connecting remote...';
          });
          try {
            await ref
                .read(gitServiceProvider)
                .addRemote(widget.project.path, url);
            _checkProjectStatus();
          } catch (e) {
            if (mounted) {
              setState(() {
                _isLoading = false;
                _loadingText = '';
              });
              SnackbarUtils.showError(
                context,
                message: 'Failed to connect remote: $e',
              );
            }
          }
        },
        onSkip: () {
          setState(() {
            _skippedRemoteSetup = true;
          });
        },
        onConnectToGitHub: () {
          // Set the project path in the provider
          ref.read(projectInitializationProvider.notifier).state =
              widget.project.path;
          // Clear active tab to allow dashboard to switch views
          ref.read(activeTabPathProvider.notifier).set(null);
          // Navigate to Connect to GitHub screen (index 3)
          ref
              .read(dashboardTabProvider.notifier)
              .setTab(DashboardTab.githubRepos);
        },
      );
    }

    // Watch settings for reactive keyboard shortcuts
    final keyboardShortcuts = ref.watch(
      settingsProvider.select((s) => s.keyboardShortcuts),
    );

    // If showing commit history, show that screen
    if (_showCommitHistory) {
      return CommitHistoryScreen(
        projectPath: widget.project.path,
        projectName: widget.project.name,
        onBack: () => setState(() => _showCommitHistory = false),
      );
    }

    // If showing repo stats, show that screen
    if (_showRepoStats) {
      return RepoStatsScreen(
        projectPath: widget.project.path,
        projectName: widget.project.name,
        onBack: () => setState(() => _showRepoStats = false),
      );
    }

    // If showing code review, show that panel
    if (_showCodeReview) {
      return CodeReviewPanel(
        projectPath: widget.project.path,
        projectName: widget.project.name,
        onBack: () => setState(() => _showCodeReview = false),
      );
    }

    // If showing CI/CD status, show that panel
    if (_showCiCd) {
      return CiCdPanel(
        projectPath: widget.project.path,
        projectName: widget.project.name,
        onBack: () => setState(() => _showCiCd = false),
      );
    }

    // If showing pull requests, show that panel
    if (_showPullRequests) {
      return PullRequestsPanel(
        projectPath: widget.project.path,
        projectName: widget.project.name,
        onBack: () => setState(() => _showPullRequests = false),
      );
    }

    // If showing issues, show that panel
    if (_showIssues) {
      return IssuesPanel(
        projectPath: widget.project.path,
        projectName: widget.project.name,
        onBack: () => _showSubScreen(),
      );
    }

    // If showing conflict resolution, show that panel
    if (_showConflicts) {
      return ConflictResolutionPanel(
        projectPath: widget.project.path,
        projectName: widget.project.name,
        onBack: () => setState(() => _showConflicts = false),
      );
    }

    // If showing test runner, show that screen
    if (_showTests) {
      return TestRunnerScreen(
        projectPath: widget.project.path,
        projectName: widget.project.name,
        onBack: () => _showSubScreen(),
      );
    }

    // Wrap with CallbackShortcuts for keyboard shortcuts
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        // Request focus when user taps anywhere on the screen
        _shortcutsFocusNode.requestFocus();
      },
      child: CallbackShortcuts(
        bindings: _buildKeyboardShortcuts(keyboardShortcuts),
        child: Focus(
          focusNode: _shortcutsFocusNode,
          autofocus: true,
          child: Row(
            children: [
              if (_showFileTree)
                FileTreePanel(
                  projectPath: widget.project.path,
                  onClose: () => setState(() => _showFileTree = false),
                ),
              Expanded(
                child: ProjectOverview(
                  project: widget.project,
                  refreshTrigger: _dashboardRefreshKey,
                  onRefresh: _handleRefresh,
                  onPush: _handlePush,
                  isAutoCommitting: _isAutoCommitting,
                  isRefreshing: _isRefreshing,
                  loadingText: _loadingText,
                  onCancelAutoCommit: _cancelAutoCommit,
                  onViewCommitHistory: () =>
                      setState(() => _showCommitHistory = true),
                  onViewRepoStats: () => _showSubScreen(repoStats: true),
                  onCodeReview: () => _showSubScreen(codeReview: true),
                  onCiCd: () => _showSubScreen(ciCd: true),
                  onPullRequests: () => _showSubScreen(pullRequests: true),
                  onIssues: () => _showSubScreen(issues: true),
                  onConflicts: () => _showSubScreen(conflicts: true),
                  onTests: () => _showSubScreen(tests: true),
                  showFileTree: _showFileTree,
                  onToggleFileTree: () =>
                      setState(() => _showFileTree = !_showFileTree),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
