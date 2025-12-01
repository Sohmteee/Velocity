import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/watcher_service.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';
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

class _ProjectScreenState extends ConsumerState<ProjectScreen> {
  final WatcherService _watcherService = WatcherService();

  bool _isLoading = true;
  bool _isGitRepo = false;
  String? _remoteUrl;
  bool _skippedRemoteSetup = false;
  int _dashboardRefreshKey = 0;
  bool _isAutoCommitting = false;
  StreamSubscription<String>? _commitRequestSubscription;

  @override
  void initState() {
    super.initState();
    _checkProjectStatus();

    // Listen for nudge commit requests
    _commitRequestSubscription = ref
        .read(nudgeServiceProvider)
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
    _watcherService.stopWatching(widget.project.path);
    super.dispose();
  }

  Future<void> _checkProjectStatus() async {
    setState(() => _isLoading = true);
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
      });

      if (_isGitRepo) {
        _startWatching();
      }
    }
  }

  Timer? _debounceTimer;
  Timer? _pollingTimer;

  void _startWatching() {
    debugPrint('ProjectScreen: Starting watcher for ${widget.project.path}');

    // 1. File System Watcher (Primary)
    _watcherService.watch(widget.project.path, (path) {
      if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
      // Reduce debounce to 500ms for snappier updates
      _debounceTimer = Timer(const Duration(milliseconds: 500), () {
        _handleFileChange(path);
      });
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

    // Only notify NudgeService if the change is NOT in .git
    // We want to nudge on working directory changes, not internal git operations
    if (!path.contains('.git') && !path.contains(r'\.git')) {
      debugPrint('ProjectScreen: Notifying NudgeService for $path');
      if (mounted) {
        ref.read(nudgeServiceProvider).onProjectChange(widget.project.path);
      }
    } else {
      debugPrint('ProjectScreen: Ignoring .git change for $path');
    }
  }

  Future<void> _performAutoCommit() async {
    if (_isAutoCommitting) {
      debugPrint('ProjectScreen: Auto-commit already in progress, skipping.');
      return;
    }

    setState(() => _isAutoCommitting = true);
    final stopwatch = Stopwatch()..start();
    try {
      // Ensure settings are loaded
      await ref.read(settingsProvider.notifier).ensureInitialized;

      final settings = ref.read(settingsProvider);
      final geminiService = ref.read(geminiServiceProvider);

      // 1. Git Add
      developer.log('Auto Commit: Staging files... (T+${stopwatch.elapsedMilliseconds}ms)');
      final addStopwatch = Stopwatch()..start();
      await ref.read(gitServiceProvider).add(widget.project.path);
      developer.log('Auto Commit: Staging complete in ${addStopwatch.elapsedMilliseconds}ms (T+${stopwatch.elapsedMilliseconds}ms)');

      // 2. Get Diff
      developer.log('Auto Commit: Getting staged diff... (T+${stopwatch.elapsedMilliseconds}ms)');
      final diffStopwatch = Stopwatch()..start();
      final diff = await ref
          .read(gitServiceProvider)
          .getStagedDiff(widget.project.path);
      developer.log('Auto Commit: Diff retrieved in ${diffStopwatch.elapsedMilliseconds}ms (Length: ${diff.length}) (T+${stopwatch.elapsedMilliseconds}ms)');

      // 3. Generate Message
      developer.log('Auto Commit: Generating commit message... (T+${stopwatch.elapsedMilliseconds}ms)');
      final geminiStopwatch = Stopwatch()..start();
      final message = await geminiService.generateCommitMessage(
        settings.apiKey,
        diff,
      );
      developer.log('Auto Commit: Message generated in ${geminiStopwatch.elapsedMilliseconds}ms (T+${stopwatch.elapsedMilliseconds}ms)');

      // 4. Commit
      developer.log('Auto Commit: Committing... (T+${stopwatch.elapsedMilliseconds}ms)');
      final commitStopwatch = Stopwatch()..start();
      final result = await ref
          .read(gitServiceProvider)
          .commit(widget.project.path, message);
      developer.log('Auto Commit: Commit complete in ${commitStopwatch.elapsedMilliseconds}ms (T+${stopwatch.elapsedMilliseconds}ms)');

      // 5. Push
      developer.log('Auto Commit: Pushing... (T+${stopwatch.elapsedMilliseconds}ms)');
      final pushStopwatch = Stopwatch()..start();
      final pushResult = await ref
          .read(gitServiceProvider)
          .push(widget.project.path);
      developer.log('Auto Commit: Push complete in ${pushStopwatch.elapsedMilliseconds}ms (T+${stopwatch.elapsedMilliseconds}ms)');

      developer.log(result);
      developer.log(pushResult);

      // Delay to ensure git operations and FS updates are propagated
      await Future.delayed(const Duration(milliseconds: 2000));

      // Refresh
      ref.invalidate(projectStatusProvider(widget.project.path));
      ref.invalidate(recentCommitsProvider(widget.project.path));
      ref.invalidate(syncStatusProvider(widget.project.path));

      setState(() {
        _dashboardRefreshKey++;
      });
    } catch (e) {
      developer.log('Auto commit failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Auto commit failed: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isAutoCommitting = false);
      }
    }
  }

  Future<void> _handlePush() async {
    // Ensure settings are loaded
    await ref.read(settingsProvider.notifier).ensureInitialized;

    final settings = ref.read(settingsProvider);
    developer.log('Handle Push: API Key length: ${settings.apiKey.length}');
    developer.log('Handle Push: Auto Commit: ${settings.autoCommit}');

    if (settings.apiKey.isEmpty) {
      developer.log('API Key is empty, showing dialog');
      await _showMissingApiKeyDialog();
      return;
    }

    if (settings.autoCommit) {
      await _performAutoCommit();
    } else {
      await _showManualCommitDialog();
    }
  }

  Future<void> _showMissingApiKeyDialog() async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.semanticColors.cardBackground.withOpacity(0.9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
          side: BorderSide(color: context.semanticColors.border),
        ),
        title: Text(
          'Gemini API Key Missing',
          style: TextStyle(
            color: context.semanticColors.textPrimary,
            fontSize: 18.sp,
          ),
        ),
        content: Text(
          'To use Smart Push with AI-generated commit messages, you need to provide a Gemini API key.',
          style: TextStyle(
            color: context.semanticColors.textSecondary,
            fontSize: 14.sp,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final Uri url = Uri.parse('https://aistudio.google.com/api-keys');
              try {
                if (!await launchUrl(url)) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Could not launch URL')),
                    );
                  }
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error launching URL: $e')),
                  );
                }
              }
            },
            child: Text(
              'I don\'t have a key',
              style: TextStyle(color: context.semanticColors.primary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Navigate to Settings
              ref
                  .read(dashboardIndexProvider.notifier)
                  .setIndex(2); // Switch to Settings tab
              ref
                  .read(activeTabPathProvider.notifier)
                  .set(null); // Clear active project
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: context.semanticColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
            ),
            child: const Text('I have a key'),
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
      builder: (context) => const AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text("Generating commit message..."),
          ],
        ),
      ),
    );

    String initialMessage = '';
    final stopwatch = Stopwatch()..start();

    try {
      developer.log(
        'Manual Commit: Staging files... (T+${stopwatch.elapsedMilliseconds}ms)',
      );
      final addStopwatch = Stopwatch()..start();
      await ref.read(gitServiceProvider).add(widget.project.path);
      developer.log(
        'Manual Commit: Staging complete in ${addStopwatch.elapsedMilliseconds}ms (T+${stopwatch.elapsedMilliseconds}ms)',
      );

      developer.log(
        'Manual Commit: Getting git diff... (T+${stopwatch.elapsedMilliseconds}ms)',
      );
      final diffStopwatch = Stopwatch()..start();
      // We use --cached because we just staged the files
      final diff = await ref.read(gitServiceProvider).runGitCommand([
        'diff',
        '--cached',
      ], widget.project.path);
      developer.log(
        'Manual Commit: Git diff retrieved in ${diffStopwatch.elapsedMilliseconds}ms (Length: ${diff.length}) (T+${stopwatch.elapsedMilliseconds}ms)',
      );

      if (diff.trim().isEmpty) {
        developer.log('Manual Commit: Diff is empty');
        if (mounted) Navigator.pop(context); // Close loading
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('No changes to commit')));
        }
        return;
      }

      developer.log(
        'Manual Commit: Generating commit message with Gemini... (T+${stopwatch.elapsedMilliseconds}ms)',
      );
      final geminiStopwatch = Stopwatch()..start();
      initialMessage = await geminiService.generateCommitMessage(
        settings.apiKey,
        diff,
      );
      developer.log(
        'Manual Commit: Message generated in ${geminiStopwatch.elapsedMilliseconds}ms (T+${stopwatch.elapsedMilliseconds}ms)',
      );
      developer.log('Manual Commit: Message content: $initialMessage');
    } catch (e) {
      developer.log('Manual Commit: Error generating message: $e');
      initialMessage = 'Failed to generate message: $e';
    } finally {
      developer.log(
        'Manual Commit: Closing loading dialog (Total: ${stopwatch.elapsedMilliseconds}ms)',
      );
      if (mounted) Navigator.pop(context); // Close loading
    }

    if (!mounted) return;

    final messageController = TextEditingController(text: initialMessage);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.semanticColors.cardBackground.withOpacity(0.9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
          side: BorderSide(color: context.semanticColors.border),
        ),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Manual Commit & Push',
              style: TextStyle(color: Colors.white, fontSize: 18.sp),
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
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
              8.sH,
              TextField(
                controller: messageController,
                maxLines: 5,
                style: TextStyle(color: Colors.white, fontSize: 13.sp),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: context.semanticColors.hoverBackground,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8.r),
                    borderSide: BorderSide.none,
                  ),
                  hintText: 'Enter commit message...',
                  hintStyle: TextStyle(
                    color: context.semanticColors.textSecondary,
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
              style: TextStyle(color: context.semanticColors.textSecondary),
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
            ),
            icon: const Icon(Icons.upload, size: 16),
            label: const Text('Commit & Push'),
          ),
        ],
      ),
    );
  }

  Future<void> _performManualCommit(String message) async {
    setState(() => _isLoading = true); // Or use a separate loading state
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
            backgroundColor: context.semanticColors.cardBackground.withOpacity(
              0.9,
            ),
            title: const Text('Error', style: TextStyle(color: Colors.red)),
            content: Text(
              _cleanErrorMessage(e.toString()),
              style: TextStyle(color: context.semanticColors.textPrimary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _cleanErrorMessage(String message) {
    return message
        .replaceAll('Exception: ', '')
        .replaceAll(RegExp(r'^(error|fatal|hint):\s*', multiLine: true), '')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        color: context.semanticColors.background,
        child: Center(
          child: CircularProgressIndicator(
            color: context.semanticColors.primary,
          ),
        ),
      );
    }

    if (!_isGitRepo) {
      return InitializeGitScreen(
        projectPath: widget.project.path,
        onInitialize: () async {
          await ref.read(gitServiceProvider).init(widget.project.path);
          _checkProjectStatus();
        },
      );
    }

    if (_remoteUrl == null && !_skippedRemoteSetup) {
      return ConnectRepoScreen(
        onConnect: (url) async {
          await ref
              .read(gitServiceProvider)
              .addRemote(widget.project.path, url);
          _checkProjectStatus();
        },
        onSkip: () {
          setState(() {
            _skippedRemoteSetup = true;
          });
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
    );
  }
}
