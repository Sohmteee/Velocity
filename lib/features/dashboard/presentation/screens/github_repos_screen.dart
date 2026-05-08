import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/auth/presentation/widgets/device_flow_dialog.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/domain/models/github_repo.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';
import 'package:velocity/features/dashboard/presentation/widgets/tab_limit_warning_dialog.dart';

class GitHubReposScreen extends ConsumerStatefulWidget {
  final VoidCallback onBack;

  const GitHubReposScreen({super.key, required this.onBack});

  @override
  ConsumerState<GitHubReposScreen> createState() => _GitHubReposScreenState();
}

class _GitHubReposScreenState extends ConsumerState<GitHubReposScreen> {
  bool _isLoading = false;
  String _loadingText = '';
  List<GitHubRepo> _repos = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkAuthAndLoad();
  }

  Future<void> _checkAuthAndLoad() async {
    final authService = ref.read(gitHubAuthServiceProvider);
    final isAuthenticated = await authService.isAuthenticated();

    if (isAuthenticated) {
      _loadRepos();
    }
  }

  Future<void> _connectToGitHub() async {
    setState(() {
      _isLoading = true;
      _loadingText = 'Connecting to GitHub...';
      _error = null;
    });

    try {
      final authService = ref.read(gitHubAuthServiceProvider);
      final token = await runDeviceFlow(context, authService);
      if (token != null) {
        await _loadRepos();
      } else {
        setState(() {
          _error = 'Authentication cancelled';
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error connecting to GitHub: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadingText = '';
        });
      }
    }
  }

  Future<void> _loadRepos() async {
    setState(() {
      _isLoading = true;
      _loadingText = 'Loading repositories...';
      _error = null;
    });

    try {
      final apiService = ref.read(gitHubApiServiceProvider);
      final repos = await apiService.getRepositories(perPage: 100);
      if (mounted) {
        setState(() {
          _repos = repos;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to load repositories: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadingText = '';
        });
      }
    }
  }

  Future<void> _cloneRepo(GitHubRepo repo) async {
    final String? directory = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Select Destination for ${repo.name}',
    );

    if (directory == null) return;

    setState(() {
      _isLoading = true;
      _loadingText = 'Cloning ${repo.name}...';
    });

    try {
      final gitService = ref.read(gitServiceProvider);
      final authService = ref.read(gitHubAuthServiceProvider);
      final token = await authService.getAccessToken();

      // Inject token into URL for authentication
      // Format: https://<token>@github.com/<user>/<repo>.git
      final authUrl = repo.cloneUrl.replaceFirst('https://', 'https://$token@');

      await gitService.runGitCommand(
        ['clone', authUrl],
        directory, // Clone INTO the selected directory
      );

      final projectPath = p.join(directory, repo.name);

      // Add to dashboard
      final newProject = Project(
        path: projectPath,
        name: repo.name,
        isActive: true,
      );

      _handleTabOpening(newProject);

      // Clear sidebar selection implicitly done by switching tab in helper

      // Navigate back or to the project
      widget.onBack();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to clone: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadingText = '';
        });
      }
    }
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

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Content
        Expanded(
          child: _isLoading
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        color: context.semanticColors.primary,
                      ),
                      if (_loadingText.isNotEmpty) ...[
                        16.sH,
                        Text(
                          _loadingText.isEmpty ? 'Loading...' : _loadingText,
                          style: TextStyle(
                            color: context.semanticColors.textSecondary,
                            fontSize: 14.sp,
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              : _repos.isEmpty
              ? Center(
                  child: Container(
                    constraints: BoxConstraints(maxWidth: 672.w), // max-w-2xl
                    padding: EdgeInsets.all(40.w), // p-10
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Logo
                        Container(
                          width: 80.w, // size-20
                          height: 80.w,
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A), // bg-slate-900
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(
                                0xFF334155,
                              ), // border-slate-700
                              width: 2,
                            ),
                          ),
                          child: SvgPicture.asset(
                            'assets/svg/github.svg',
                            colorFilter: const ColorFilter.mode(
                              Colors.white,
                              BlendMode.srcIn,
                            ),
                          ),
                        ),
                        16.sH, // mb-4 (approx)
                        // Title
                        Text(
                          'Connect to GitHub',
                          style: GoogleFonts.lexend(
                            color: context.semanticColors.textPrimary,
                            fontSize: 48.sp, // text-5xl
                            fontWeight: FontWeight.w900, // font-black
                            letterSpacing: -1.5, // tracking-[-0.033em]
                            height: 1.0, // leading-tight
                          ),
                        ),
                        16.sH,
                        // Description
                        Text(
                          'Sign in to your GitHub account to automatically list your private and public repositories, making cloning a breeze.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.lexend(
                            color: const Color(0xFF94A3B8), // text-slate-400
                            fontSize: 18.sp, // text-lg
                            fontWeight: FontWeight.w400, // font-normal
                            height: 1.5, // leading-normal
                          ),
                        ),
                        48.sH, // mt-12
                        // Button
                        SizedBox(
                          width: 320.w, // max-w-xs
                          height: 48.h, // h-12
                          child: ElevatedButton.icon(
                            onPressed: _connectToGitHub,
                            icon: SvgPicture.asset(
                              'assets/svg/github.svg',
                              width: 20.sp,
                              height: 20.sp,
                              colorFilter: const ColorFilter.mode(
                                Colors.white,
                                BlendMode.srcIn,
                              ),
                            ),
                            label: const Text('Connect to GitHub'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(
                                0xFF195DE6,
                              ), // bg-primary
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  8.r,
                                ), // rounded-lg
                              ),
                              textStyle: GoogleFonts.lexend(
                                fontSize: 16.sp, // text-base
                                fontWeight: FontWeight.w700, // font-bold
                                letterSpacing: 0.24, // tracking-[0.015em]
                              ),
                            ),
                          ),
                        ),
                        24.sH,
                        // Link
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: widget.onBack,
                            child: Text(
                              'Continue by pasting repository URL',
                              style: GoogleFonts.lexend(
                                color: const Color(
                                  0xFF94A3B8,
                                ), // text-slate-400
                                fontSize: 14.sp, // text-sm
                                fontWeight: FontWeight.w500, // font-medium
                              ),
                            ),
                          ),
                        ),
                        if (_error != null) ...[
                          24.sH,
                          Text(
                            _error!,
                            style: GoogleFonts.lexend(
                              color: Colors.red,
                              fontSize: 14.sp,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.symmetric(horizontal: 24.w),
                  itemCount: _repos.length,
                  separatorBuilder: (context, index) => 12.sH,
                  itemBuilder: (context, index) {
                    final repo = _repos[index];
                    return Container(
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: context.semanticColors.cardBackground,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: context.semanticColors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            repo.isPrivate
                                ? Iconsax.lock_copy
                                : Iconsax.global_copy,
                            color: context.semanticColors.textSecondary,
                            size: 20.sp,
                          ),
                          16.sW,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  repo.fullName,
                                  style: TextStyle(
                                    color: context.semanticColors.textPrimary,
                                    fontSize: 16.sp,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (repo.description != null) ...[
                                  4.sH,
                                  Text(
                                    repo.description!,
                                    style: TextStyle(
                                      color:
                                          context.semanticColors.textSecondary,
                                      fontSize: 13.sp,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          16.sW,
                          ElevatedButton(
                            onPressed: () => _cloneRepo(repo),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: context.semanticColors.primary,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Clone'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
