import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/domain/models/github_repo.dart';
import 'package:velocity/features/dashboard/presentation/providers/project_initialization_provider.dart';

class ConnectToGithubScreen extends ConsumerStatefulWidget {
  final VoidCallback onBack;

  const ConnectToGithubScreen({super.key, required this.onBack});

  @override
  ConsumerState<ConnectToGithubScreen> createState() =>
      _ConnectToGithubScreenState();
}

class _ConnectToGithubScreenState extends ConsumerState<ConnectToGithubScreen> {
  bool isLoading = false;
  List<GitHubRepo> repos0 = [];
  List<GitHubRepo> filteredRepos = [];
  GitHubRepo? selectedRepo;
  String? error;
  final TextEditingController searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    checkAuthAndLoad();
    searchController.addListener(filterRepos);
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  void filterRepos() {
    final query = searchController.text.toLowerCase();
    setState(() {
      filteredRepos = repos0.where((repo) {
        return repo.name.toLowerCase().contains(query);
      }).toList();
    });
  }

  Future<void> checkAuthAndLoad() async {
    final authService = ref.read(gitHubAuthServiceProvider);
    final isAuthenticated = await authService.isAuthenticated();

    if (isAuthenticated) {
      loadRepos();
    }
  }

  Future<void> connectToGitHub() async {
    setState(() {
      isLoading = true;
      error = null;
    });

    try {
      final authService = ref.read(gitHubAuthServiceProvider);
      final token = await authService.authenticate();
      if (token != null) {
        await loadRepos();
      } else {
        setState(() {
          error = 'Authentication failed';
        });
      }
    } catch (e) {
      setState(() {
        error = 'Error connecting to GitHub: $e';
      });
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> loadRepos() async {
    setState(() {
      isLoading = true;
      error = null;
    });

    try {
      final apiService = ref.read(gitHubApiServiceProvider);
      final repos = await apiService.getRepositories(perPage: 100);
      setState(() {
        repos0 = repos;
        filteredRepos = repos;
      });
    } catch (e) {
      setState(() {
        error = 'Failed to load repositories: $e';
      });
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  void cloneSelectedRepo() {
    if (selectedRepo == null) return;

    ref
        .read(cloneScreenArgumentsProvider.notifier)
        .set(CloneScreenArguments(selectedRepo: selectedRepo));
    ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.cloneRepo);
  }

  Future<void> linkProjectToRepo(String projectPath) async {
    if (selectedRepo == null) return;

    setState(() {
      isLoading = true;
      error = null;
    });

    try {
      final gitService = ref.read(gitServiceProvider);

      // 1. Initialize Git
      await gitService.init(projectPath);

      // 2. Add or Update Remote
      final existingRemote = await gitService.getRemote(projectPath);
      if (existingRemote != null) {
        await gitService.runGitCommand([
          'remote',
          'set-url',
          'origin',
          selectedRepo!.cloneUrl,
        ], projectPath);
      } else {
        await gitService.addRemote(projectPath, selectedRepo!.cloneUrl);
      }

      // 3. Commit local changes to avoid "untracked files overwritten" error
      try {
        await gitService.add(projectPath);
        // Check if there are changes to commit
        final status = await gitService.runGitCommand([
          'status',
          '--porcelain',
        ], projectPath);
        if (status.trim().isNotEmpty) {
          await gitService.commit(projectPath, 'Initial commit before linking');
        }
      } catch (e) {
        // Ignore commit errors (e.g. if nothing to commit) but log it
        debugPrint('LinkProject: Failed to commit local changes: $e');
      }

      // 4. Fetch from remote to check for existing commits
      await gitService.runGitCommand(['fetch', 'origin'], projectPath);

      final defaultBranch = selectedRepo!.defaultBranch;

      // Check if remote branch exists
      bool remoteBranchExists = false;
      try {
        await gitService.runGitCommand([
          'rev-parse',
          '--verify',
          'origin/$defaultBranch',
        ], projectPath);
        remoteBranchExists = true;
      } catch (_) {
        remoteBranchExists = false;
      }

      if (remoteBranchExists) {
        // Remote is not empty, pull with unrelated histories
        await gitService.runGitCommand([
          'pull',
          'origin',
          defaultBranch,
          '--allow-unrelated-histories',
        ], projectPath);
      } else {
        // Remote is empty, set branch name and push
        await gitService.runGitCommand([
          'branch',
          '-M',
          defaultBranch,
        ], projectPath);
        await gitService.runGitCommand([
          'push',
          '-u',
          'origin',
          defaultBranch,
        ], projectPath);
      }

      // 4. Clear initialization provider
      ref.read(projectInitializationProvider.notifier).state = null;

      // 5. Restore active tab path so DashboardScreen knows what to show
      ref.read(activeTabPathProvider.notifier).set(projectPath);

      // 6. Navigate back to project
      ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.project);
    } catch (e) {
      setState(() {
        error = 'Failed to link project: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Determine background color based on theme mode (approximated from context)
    // The user provided specific colors: #f6f6f8 (light) and #111621 (dark)
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDark
        ? const Color(0xFF111621)
        : const Color(0xFFF6F6F8);
    final textColor = isDark
        ? Colors.white
        : const Color(0xFF0F172A); // slate-900
    final secondaryTextColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B); // slate-400/500

    final projectPathToInit = ref.watch(projectInitializationProvider);
    final isLinking = projectPathToInit != null;

    return Container(
      color: backgroundColor,
      child: Column(
        children: [
          // Content
          Expanded(
            child: isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      color: const Color(0xFF195DE6),
                    ),
                  )
                : repos0.isEmpty
                ? Center(
                    child: Container(
                      constraints: BoxConstraints(maxWidth: 672.w),
                      padding: EdgeInsets.all(40.w),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Logo
                          Container(
                            width: 80.w,
                            height: 80.w,
                            padding: EdgeInsets.all(16.w),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF334155),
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
                          16.sH,
                          // Title
                          Text(
                            isLinking
                                ? 'Link Project to GitHub'
                                : 'Connect to GitHub',
                            style: GoogleFonts.lexend(
                              color: textColor,
                              fontSize: 48.sp,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.5,
                              height: 1.0,
                            ),
                          ),
                          16.sH,
                          // Description
                          Text(
                            isLinking
                                ? 'Sign in to choose a repository to link with your local project.'
                                : 'Sign in to your GitHub account to automatically list your private and public repositories, making cloning a breeze.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.lexend(
                              color: secondaryTextColor,
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w400,
                              height: 1.5,
                            ),
                          ),
                          48.sH,
                          // Button
                          SizedBox(
                            width: 320.w,
                            height: 48.h,
                            child: ElevatedButton.icon(
                              onPressed: connectToGitHub,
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
                                backgroundColor: const Color(0xFF195DE6),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                textStyle: GoogleFonts.lexend(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.24,
                                ),
                              ),
                            ),
                          ),
                          24.sH,
                          // Link
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: () {
                                ref
                                    .read(cloneScreenArgumentsProvider.notifier)
                                    .set(CloneScreenArguments());
                                ref
                                    .read(dashboardTabProvider.notifier)
                                    .setTab(DashboardTab.cloneRepo);
                              },
                              child: Text(
                                'Continue by pasting repository URL',
                                style: GoogleFonts.lexend(
                                  color: secondaryTextColor,
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          if (error != null) ...[
                            24.sH,
                            Text(
                              error!,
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
                : Center(
                    child: Container(
                      constraints: BoxConstraints(maxWidth: 672.w),
                      padding: EdgeInsets.all(40.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Header
                          Text(
                            isLinking
                                ? 'Select Repository to Link'
                                : 'Select GitHub Repository',
                            style: GoogleFonts.lexend(
                              color: textColor,
                              fontSize: 48.sp,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.5,
                              height: 1.0,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          16.sH,
                          Text(
                            'Search for a repository or select one from the list below.',
                            style: GoogleFonts.lexend(
                              color: secondaryTextColor,
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w400,
                              height: 1.5,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          48.sH,

                          // Search
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Search through repositories',
                              style: GoogleFonts.lexend(
                                color: textColor,
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          8.sH,
                          TextField(
                            controller: searchController,
                            style: GoogleFonts.lexend(color: textColor),
                            decoration: InputDecoration(
                              hintText: 'Search by name...',
                              hintStyle: GoogleFonts.lexend(
                                color: secondaryTextColor,
                                fontSize: 16.sp,
                              ),
                              contentPadding: EdgeInsets.symmetric(
                                vertical: 10.h,
                              ),
                              isDense: true,
                              prefixIcon: Padding(
                                padding: EdgeInsets.all(16.w),
                                child: SvgPicture.asset(
                                  'assets/svg/search.svg',
                                  colorFilter: ColorFilter.mode(
                                    secondaryTextColor,
                                    BlendMode.srcIn,
                                  ),
                                  width: 16.sp,
                                  height: 16.sp,
                                ),
                              ),
                              filled: true,
                              fillColor: isDark
                                  ? const Color(0xFF0F172A).withOpacity(0.5)
                                  : const Color(0xFFF1F5F9).withOpacity(0.5),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.r),
                                borderSide: BorderSide(
                                  color: isDark
                                      ? Colors.white.withOpacity(0.1)
                                      : Colors.black.withOpacity(0.1),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.r),
                                borderSide: BorderSide(
                                  color: isDark
                                      ? Colors.white.withOpacity(0.1)
                                      : Colors.black.withOpacity(0.1),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.r),
                                borderSide: const BorderSide(
                                  color: Color(0xFF195DE6),
                                ),
                              ),
                            ),
                          ),
                          16.sH,

                          // List Label
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Or scroll through your repositories',
                              style: GoogleFonts.lexend(
                                color: textColor,
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          16.sH,

                          // Repository List
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0F172A).withOpacity(0.5)
                                    : const Color(0xFFF1F5F9).withOpacity(0.5),
                                borderRadius: BorderRadius.circular(8.r),
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white.withOpacity(0.1)
                                      : Colors.black.withOpacity(0.1),
                                ),
                              ),
                              padding: 12.padAll,
                              child: ListView.separated(
                                itemCount: filteredRepos.length,
                                separatorBuilder: (context, index) => 4.sH,
                                itemBuilder: (context, index) {
                                  final repo = filteredRepos[index];
                                  final isSelected = selectedRepo == repo;
                                  return Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () {
                                        setState(() {
                                          selectedRepo = repo;
                                        });
                                      },
                                      borderRadius: BorderRadius.circular(6.r),
                                      hoverColor: isDark
                                          ? const Color(
                                              0xFF1E293B,
                                            ).withOpacity(0.7)
                                          : const Color(
                                              0xFFE2E8F0,
                                            ).withOpacity(0.7),
                                      child: Container(
                                        padding: EdgeInsets.all(12.w),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? const Color(
                                                  0xFF195DE6,
                                                ).withOpacity(0.1)
                                              : null,
                                          borderRadius: BorderRadius.circular(
                                            6.r,
                                          ),
                                          border: isSelected
                                              ? Border.all(
                                                  color: const Color(
                                                    0xFF195DE6,
                                                  ),
                                                  width: 1,
                                                )
                                              : Border.all(
                                                  color: Colors.transparent,
                                                  width: 1,
                                                ),
                                        ),
                                        child: Row(
                                          children: [
                                            SvgPicture.asset(
                                              repo.isPrivate
                                                  ? 'assets/svg/lock.svg'
                                                  : 'assets/svg/globe.svg',
                                              colorFilter: ColorFilter.mode(
                                                secondaryTextColor,
                                                BlendMode.srcIn,
                                              ),
                                              width: 20.sp,
                                              height: 20.sp,
                                            ),
                                            16.sW,
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    repo.name,
                                                    style: GoogleFonts.lexend(
                                                      color: isSelected
                                                          ? const Color(
                                                              0xFF195DE6,
                                                            )
                                                          : textColor,
                                                      fontSize: 14.sp,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                  Text(
                                                    'Updated ${timeago.format(repo.updatedAt)}',
                                                    style: GoogleFonts.lexend(
                                                      color: secondaryTextColor,
                                                      fontSize: 12.sp,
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
                                },
                              ),
                            ),
                          ),
                          32.sH,

                          // Action Button
                          SizedBox(
                            width: double.infinity,
                            height: 48.h,
                            child: ElevatedButton(
                              onPressed: selectedRepo != null
                                  ? () {
                                      if (isLinking) {
                                        linkProjectToRepo(projectPathToInit);
                                      } else {
                                        cloneSelectedRepo();
                                      }
                                    }
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF195DE6),
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: const Color(
                                  0xFF195DE6,
                                ).withOpacity(0.5),
                                disabledForegroundColor: Colors.white
                                    .withOpacity(0.5),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                textStyle: GoogleFonts.lexend(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.24,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    isLinking
                                        ? 'Link Repository'
                                        : 'Select Destination Folder',
                                  ),
                                  8.sW,
                                  Icon(Icons.arrow_forward, size: 20.sp),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
