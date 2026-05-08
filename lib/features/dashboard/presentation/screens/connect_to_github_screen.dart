import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/features/auth/presentation/widgets/device_flow_dialog.dart';
import 'package:velocity/features/dashboard/presentation/providers/connect_to_github_provider.dart';
import 'package:velocity/features/dashboard/presentation/providers/project_initialization_provider.dart';

class ConnectToGithubScreen extends ConsumerStatefulWidget {
  final VoidCallback onBack;

  const ConnectToGithubScreen({super.key, required this.onBack});

  @override
  ConsumerState<ConnectToGithubScreen> createState() =>
      _ConnectToGithubScreenState();
}

class _ConnectToGithubScreenState extends ConsumerState<ConnectToGithubScreen>
    with WidgetsBindingObserver {
  final TextEditingController searchController = TextEditingController();
  bool _isCreatingRepo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(connectToGithubProvider.notifier).checkAuthAndLoad();
    });
    searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    searchController.removeListener(_onSearchChanged);
    searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isCreatingRepo) {
      setState(() {
        _isCreatingRepo = false;
      });
      ref.read(connectToGithubProvider.notifier).loadRepos();
    }
  }

  void _onSearchChanged() {
    ref
        .read(connectToGithubProvider.notifier)
        .setSearchQuery(searchController.text);
  }

  Future<void> _linkProjectToRepo(String projectPath) async {
    try {
      await ref
          .read(connectToGithubProvider.notifier)
          .linkProjectToRepo(projectPath);

      // Success - Navigate
      // 4. Clear initialization provider
      ref.read(projectInitializationProvider.notifier).state = null;

      // 5. Restore active tab path so DashboardScreen knows what to show
      ref.read(activeTabPathProvider.notifier).set(projectPath);

      // 6. Invalidate recent commits to show the initial commit
      ref.invalidate(recentCommitsProvider(projectPath));

      // 7. Navigate back to project
      ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.project);
    } catch (e) {
      // Error is already set in state, but we can show a snackbar or just let the UI show the error message
    }
  }

  void _cloneSelectedRepo() {
    final state = ref.read(connectToGithubProvider);
    if (state.selectedRepo == null) return;

    ref
        .read(cloneScreenArgumentsProvider.notifier)
        .set(CloneScreenArguments(selectedRepo: state.selectedRepo));
    ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.cloneRepo);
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
    final state = ref.watch(connectToGithubProvider);

    return Container(
      color: backgroundColor,
      child: Column(
        children: [
          // Content
          Expanded(
            child: (state.isLoading || state.isCheckingAuth)
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(
                          color: context.semanticColors.primary,
                        ),
                        if (state.loadingText.isNotEmpty) ...[
                          16.sH,
                          Text(
                            state.loadingText,
                            style: TextStyle(
                              color: context.semanticColors.textSecondary,
                              fontSize: 14.sp,
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : state.repos.isEmpty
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
                              onPressed: () => ref
                                  .read(connectToGithubProvider.notifier)
                                  .connect(
                                    acquireToken: () => runDeviceFlow(
                                      context,
                                      ref.read(gitHubAuthServiceProvider),
                                    ),
                                  ),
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
                          if (state.error != null) ...[
                            24.sH,
                            Text(
                              state.error!,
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
                          32.sH,

                          // Owner filter (All / Personal / Orgs)
                          if (state.orgs.isNotEmpty) ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Filter by owner',
                                style: GoogleFonts.lexend(
                                  color: textColor,
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            8.sH,
                            SizedBox(
                              height: 36.h,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  _OwnerChip(
                                    label: 'All',
                                    isSelected: state.selectedOwner == null,
                                    onTap: () => ref
                                        .read(connectToGithubProvider.notifier)
                                        .setOwnerFilter(null),
                                    isDark: isDark,
                                  ),
                                  8.sW,
                                  _OwnerChip(
                                    label: state.userLogin ?? 'Personal',
                                    isSelected:
                                        state.selectedOwner == 'personal',
                                    onTap: () => ref
                                        .read(connectToGithubProvider.notifier)
                                        .setOwnerFilter('personal'),
                                    isDark: isDark,
                                    icon: Iconsax.user_copy,
                                  ),
                                  ...state.orgs.map((org) => Padding(
                                        padding: EdgeInsets.only(left: 8.w),
                                        child: _OwnerChip(
                                          label: org.login,
                                          isSelected:
                                              state.selectedOwner == org.login,
                                          onTap: () => ref
                                              .read(connectToGithubProvider
                                                  .notifier)
                                              .setOwnerFilter(org.login),
                                          isDark: isDark,
                                          avatarUrl: org.avatarUrl,
                                        ),
                                      )),
                                ],
                              ),
                            ),
                            16.sH,
                          ],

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
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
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
                                        ? const Color(
                                            0xFF0F172A,
                                          ).withOpacity(0.5)
                                        : const Color(
                                            0xFFF1F5F9,
                                          ).withOpacity(0.5),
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
                              ),
                              12.sW,
                              SizedBox(
                                height: 42.h,
                                child: ElevatedButton.icon(
                                  onPressed: () async {
                                    setState(() {
                                      _isCreatingRepo = true;
                                    });
                                    final Uri url = Uri.parse(
                                      'https://github.com/new',
                                    );
                                    try {
                                      if (!await launchUrl(url)) {
                                        debugPrint('Could not launch $url');
                                      }
                                    } catch (e) {
                                      debugPrint('Error launching URL: $e');
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isDark
                                        ? const Color(0xFF1E293B)
                                        : const Color(0xFFE2E8F0),
                                    foregroundColor: textColor,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8.r),
                                    ),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 16.w,
                                    ),
                                  ),
                                  icon: Icon(Iconsax.add_copy, size: 18.sp),
                                  label: Text(
                                    'New',
                                    style: GoogleFonts.lexend(
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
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
                                itemCount: state.filteredRepos.length,
                                separatorBuilder: (context, index) => 4.sH,
                                itemBuilder: (context, index) {
                                  final repo = state.filteredRepos[index];
                                  final isSelected = state.selectedRepo == repo;
                                  return Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () {
                                        ref
                                            .read(
                                              connectToGithubProvider.notifier,
                                            )
                                            .selectRepo(repo);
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
                                                  Row(
                                                    children: [
                                                      if (repo.ownerType ==
                                                              'Organization' &&
                                                          state.selectedOwner ==
                                                              null) ...[
                                                        Text(
                                                          '${repo.ownerLogin} / ',
                                                          style:
                                                              GoogleFonts.lexend(
                                                            color:
                                                                secondaryTextColor,
                                                            fontSize: 14.sp,
                                                            fontWeight:
                                                                FontWeight.w400,
                                                          ),
                                                        ),
                                                      ],
                                                      Flexible(
                                                        child: Text(
                                                          repo.name,
                                                          style:
                                                              GoogleFonts.lexend(
                                                            color: isSelected
                                                                ? const Color(
                                                                    0xFF195DE6,
                                                                  )
                                                                : textColor,
                                                            fontSize: 14.sp,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                          ),
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                    ],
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
                              onPressed: state.selectedRepo != null
                                  ? () {
                                      if (isLinking) {
                                        _linkProjectToRepo(projectPathToInit);
                                      } else {
                                        _cloneSelectedRepo();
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
                                  Icon(Iconsax.arrow_right_3_copy, size: 20.sp),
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

/// A selectable chip used in the owner-filter row.
class _OwnerChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isDark;
  final IconData? icon;
  final String? avatarUrl;

  const _OwnerChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.isDark,
    this.icon,
    this.avatarUrl,
  });

  @override
  Widget build(BuildContext context) {
    const selectedBg = Color(0xFF195DE6);
    final unselectedBg =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
    const selectedFg = Colors.white;
    final unselectedFg =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: isSelected ? selectedBg : unselectedBg,
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(
              color: isSelected
                  ? selectedBg
                  : (isDark
                      ? Colors.white.withOpacity(0.1)
                      : Colors.black.withOpacity(0.1)),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (avatarUrl != null) ...[
                ClipOval(
                  child: Image.network(
                    avatarUrl!,
                    width: 18.sp,
                    height: 18.sp,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Icon(
                      Iconsax.building_copy,
                      size: 18.sp,
                      color: isSelected ? selectedFg : unselectedFg,
                    ),
                  ),
                ),
                6.sW,
              ] else if (icon != null) ...[
                Icon(
                  icon,
                  size: 16.sp,
                  color: isSelected ? selectedFg : unselectedFg,
                ),
                4.sW,
              ],
              Text(
                label,
                style: GoogleFonts.lexend(
                  color: isSelected ? selectedFg : unselectedFg,
                  fontSize: 13.sp,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
