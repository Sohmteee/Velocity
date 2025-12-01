import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/dashboard/domain/models/github_repo.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';

class GitHubReposScreen extends ConsumerStatefulWidget {
  final VoidCallback onBack;

  const GitHubReposScreen({super.key, required this.onBack});

  @override
  ConsumerState<GitHubReposScreen> createState() => _GitHubReposScreenState();
}

class _GitHubReposScreenState extends ConsumerState<GitHubReposScreen> {
  bool _isLoading = false;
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
      _error = null;
    });

    try {
      final authService = ref.read(gitHubAuthServiceProvider);
      final token = await authService.authenticate();
      if (token != null) {
        await _loadRepos();
      } else {
        setState(() {
          _error = 'Authentication failed';
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error connecting to GitHub: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadRepos() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final apiService = ref.read(gitHubApiServiceProvider);
      final repos = await apiService.getRepositories(perPage: 100);
      setState(() {
        _repos = repos;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to load repositories: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _cloneRepo(GitHubRepo repo) async {
    final String? directory = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Select Destination for ${repo.name}',
    );

    if (directory == null) return;

    setState(() {
      _isLoading = true;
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

      ref.read(projectTabsProvider.notifier).addTab(newProject);
      ref.read(activeTabPathProvider.notifier).set(projectPath);
      ref.read(recentProjectsProvider.notifier).add(newProject);
      ref
          .read(dashboardIndexProvider.notifier)
          .setIndex(-1); // Clear sidebar selection

      // Navigate back or to the project
      widget.onBack();
    } catch (e) {
      setState(() {
        _error = 'Failed to clone: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header
        Padding(
          padding: EdgeInsets.all(24.w),
          child: Row(
            children: [
              IconButton(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back),
                color: context.semanticColors.textPrimary,
              ),
              16.sW,
              Text(
                'GitHub Repositories',
                style: TextStyle(
                  color: context.semanticColors.textPrimary,
                  fontSize: 24.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              if (_repos.isNotEmpty)
                IconButton(
                  onPressed: _loadRepos,
                  icon: const Icon(Icons.refresh),
                  color: context.semanticColors.textSecondary,
                ),
            ],
          ),
        ),

        // Content
        Expanded(
          child: _isLoading
              ? Center(
                  child: CircularProgressIndicator(
                    color: context.semanticColors.primary,
                  ),
                )
              : _repos.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // SvgPicture.asset(
                      //   'assets/svg/github.svg', // Assuming we have one, or use Icon
                      //   width: 64.w,
                      //   height: 64.w,
                      //   colorFilter: ColorFilter.mode(
                      //     context.semanticColors.textSecondary,
                      //     BlendMode.srcIn,
                      //   ),
                      // ),
                      Icon(
                        Icons.code, // Placeholder for GitHub icon
                        size: 64.sp,
                        color: context.semanticColors.textSecondary,
                      ),
                      24.sH,
                      Text(
                        'Connect to GitHub to see your repositories',
                        style: TextStyle(
                          color: context.semanticColors.textSecondary,
                          fontSize: 16.sp,
                        ),
                      ),
                      24.sH,
                      ElevatedButton.icon(
                        onPressed: _connectToGitHub,
                        icon: const Icon(Icons.login),
                        label: const Text('Connect to GitHub'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.semanticColors.primary,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(
                            horizontal: 24.w,
                            vertical: 16.h,
                          ),
                        ),
                      ),
                      if (_error != null) ...[
                        24.sH,
                        Text(
                          _error!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ],
                    ],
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
                            repo.isPrivate ? Icons.lock_outline : Icons.public,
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
