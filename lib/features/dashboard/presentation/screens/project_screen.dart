import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';
import 'package:velocity/features/dashboard/presentation/providers/project_initialization_provider.dart';
import 'package:velocity/features/dashboard/presentation/screens/connect_repo_screen.dart';
import 'package:velocity/features/dashboard/presentation/screens/initialize_git_screen.dart';
import 'package:velocity/features/dashboard/presentation/widgets/project_overview.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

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
  StreamSubscription<String>? _commitRequestSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkProjectStatus();

    // Listen for auto commit requests
    _commitRequestSubscription = ref
        .read(autoCommitServiceProvider)
        .commitRequestStream
        .listen((path) {
          debugPrint('ProjectScreen: Received commit request for $path');
          if (path == widget.project.path && mounted) {
            final settings = ref.read(settingsProvider);
            if (settings.autoCommit) {
              debugPrint(
                'ProjectScreen: Auto-commit enabled, performing auto-commit',
              );
              _performAutoCommit();
            } else {
              debugPrint(
                'ProjectScreen: Auto-commit disabled, showing manual commit dialog',
              );
              _showManualCommitDialog();
            }
          }
        });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _pollingTimer?.cancel();
    _commitRequestSubscription?.cancel();
    _watcherSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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
    // ... rest of method is same, but let's be safe and ensure text is set
    try {
      final isGit = await ref
          .read(gitServiceProvider)
          .isGitRepo(widget.project.path);
      String? remote;

      if (isGit) {
        // Check for remote
        remote = await ref
            .read(gitServiceProvider)
            .getRemote(widget.project.path);
      }

      if (mounted) {
        setState(() {
          _isGitRepo = isGit;
          _remoteUrl = remote;
          _isLoading = false;
          _loadingText = '';
        });

        if (_isGitRepo) {
          _startListeningToWatcher();
        }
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

  Timer? _debounceTimer;
  Timer? _pollingTimer;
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

    // 2. Polling Fallback (Secondary)
    // Poll every 5 seconds to catch any missed events or external changes
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && !_isAutoCommitting && !_isLoading) {
        // Only refresh status (fast), don't force sync (slow fetch)
        ref.invalidate(projectStatusProvider(widget.project.path));
      }
    });
  }

  void _handleFileChange(String path) async {
    // Skip refresh if auto-committing OR loading (manual commit) to avoid index.lock contention
    if (_isAutoCommitting || _isLoading) {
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

    // Also update the key to trigger widget rebuilds if needed
    if (mounted) {
      setState(() {
        _dashboardRefreshKey++;
      });
    }
  }

  Future<void> _handlePush() async {
    final settings = ref.read(settingsProvider);
    developer.log('Handle Push: Auto Commit: ${settings.autoCommit}');

    if (settings.apiKey.isEmpty) {
      developer.log('API Key is empty, showing dialog');
      await _showMissingApiKeyDialog();
      return;
    }

    // Check if there are changes to commit
    final statusAsync = ref.read(projectStatusProvider(widget.project.path));
    final status = statusAsync.value ?? [];
    final hasChanges = status.isNotEmpty;

    if (!hasChanges) {
      // No changes to commit, just push
      await _performPushOnly();
    } else {
      if (settings.autoCommit) {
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
    setState(() {
      _isAutoCommitting = true;
      _loadingText = 'Staging changes...';
    });

    try {
      final settings = ref.read(settingsProvider);
      final geminiService = ref.read(geminiServiceProvider);

      if (!_isAutoCommitting) return;

      // 1. Stage
      await ref.read(gitServiceProvider).add(widget.project.path);

      if (!_isAutoCommitting) return;

      // 2. Diff
      if (mounted) setState(() => _loadingText = 'Calculating diff...');
      final diff = await ref.read(gitServiceProvider).runGitCommand([
        'diff',
        '--cached',
      ], widget.project.path);

      if (diff.trim().isEmpty) return;
      if (!_isAutoCommitting) return;

      // 3. Generate Message
      if (mounted) {
        setState(() => _loadingText = 'Generating commit message...');
      }
      final message = await geminiService.generateCommitMessage(
        settings.apiKey,
        diff,
        truncationLimit: _getTruncationLimit(settings.diffTruncationLevel),
      );

      if (!_isAutoCommitting) return;

      // 4. Commit
      if (mounted) setState(() => _loadingText = 'Committing...');
      await ref.read(gitServiceProvider).commit(widget.project.path, message);

      if (!_isAutoCommitting) return;

      // 5. Push
      if (mounted) setState(() => _loadingText = 'Pushing changes...');
      await ref.read(gitServiceProvider).push(widget.project.path);

      // 6. Refresh
      ref.invalidate(projectStatusProvider(widget.project.path));
      ref.invalidate(recentCommitsProvider(widget.project.path));
      ref.invalidate(syncStatusProvider(widget.project.path));
      ref.invalidate(commitActivityProvider(widget.project.path));

      if (mounted) {
        setState(() {
          _dashboardRefreshKey++;
        });
      }
    } catch (e) {
      if (_isAutoCommitting) {
        developer.log('Auto-Commit Error: $e');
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

  void _cancelAutoCommit() {
    setState(() {
      _isAutoCommitting = false;
    });
    SnackbarUtils.showInfo(context, message: 'Process cancelled');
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
    final geminiService = ref.read(geminiServiceProvider);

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
            CircularProgressIndicator(),
            16.sH,
            Text(
              "Generating commit message...",
              style: GoogleFonts.lexend(fontSize: 16.sp),
            ),
          ],
        ),
      ),
    );

    String initialMessage = '';
    try {
      developer.log('Manual Commit: Staging files...');
      await ref.read(gitServiceProvider).add(widget.project.path);

      developer.log('Manual Commit: Getting git diff...');
      // We use --cached because we just staged the files
      final diff = await ref.read(gitServiceProvider).runGitCommand([
        'diff',
        '--cached',
      ], widget.project.path);
      developer.log('Manual Commit: Git diff length: ${diff.length}');

      if (diff.trim().isEmpty) {
        developer.log('Manual Commit: Diff is empty');
        if (mounted) Navigator.pop(context); // Close loading
        if (mounted) {
          SnackbarUtils.showInfo(context, message: 'No changes to commit');
        }
        return;
      }

      developer.log('Manual Commit: Generating commit message with Gemini...');
      initialMessage = await geminiService.generateCommitMessage(
        settings.apiKey,
        diff,
        truncationLimit: _getTruncationLimit(settings.diffTruncationLevel),
      );
      developer.log('Manual Commit: Message generated: $initialMessage');
    } catch (e) {
      developer.log('Manual Commit: Error generating message: $e');
      initialMessage = 'Failed to generate message: $e';
    } finally {
      developer.log('Manual Commit: Closing loading dialog');
      if (mounted) Navigator.pop(context); // Close loading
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
                Icons.close,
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
            icon: const Icon(Icons.upload, size: 16),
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

      setState(() {
        _dashboardRefreshKey++;
      });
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

  int _getTruncationLimit(String level) {
    switch (level) {
      case 'Low':
        return 2500;
      case 'Medium':
        return 5000;
      case 'High':
        return 10000;
      case 'Very High':
        return 20000;
      case 'Max':
        return 1000000; // Effectively no limit
      default:
        return 5000;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        color: context.semanticColors.background,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: context.semanticColors.primary),
              16.sH,
              Text(
                _loadingText.isEmpty ? 'Loading...' : _loadingText,
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 14.sp,
                ),
              ),
            ],
          ),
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

    // Always show ProjectOverview if it's a git repo (with or without commits)
    // This replaces both the FirstCommitView and the ActiveView
    return ProjectOverview(
      project: widget.project,
      refreshTrigger: _dashboardRefreshKey,
      onPush: _handlePush,
      isAutoCommitting: _isAutoCommitting,
      loadingText: _loadingText,
      onCancelAutoCommit: _cancelAutoCommit,
    );
  }
}
