import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/number_formatter.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/shell.dart' as velocity_shell;
import 'package:velocity/features/stash/presentation/widgets/stash_sheet.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';
import 'package:velocity/features/diff_viewer/presentation/widgets/side_by_side_diff_view.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

enum ActivityMode { weekly, monthly, yearly }

class ProjectOverview extends ConsumerStatefulWidget {
  final Project project;
  final int? refreshTrigger;
  final VoidCallback? onAddTab;
  final VoidCallback? onRefresh;
  final VoidCallback? onPush;
  final bool isAutoCommitting;
  final bool isRefreshing;
  final String? loadingText;
  final VoidCallback? onCancelAutoCommit;
  final VoidCallback? onViewCommitHistory;
  final VoidCallback? onViewRepoStats;
  final VoidCallback? onCodeReview;
  final VoidCallback? onCiCd;
  final VoidCallback? onPullRequests;
  final VoidCallback? onIssues;
  final VoidCallback? onConflicts;
  final VoidCallback? onTests;
  final bool showFileTree;
  final VoidCallback? onToggleFileTree;

  const ProjectOverview({
    super.key,
    required this.project,
    this.refreshTrigger,
    this.onAddTab,
    this.onRefresh,
    this.onPush,
    this.isAutoCommitting = false,
    this.isRefreshing = false,
    this.loadingText,
    this.onCancelAutoCommit,
    this.onViewCommitHistory,
    this.onViewRepoStats,
    this.onCodeReview,
    this.onCiCd,
    this.onPullRequests,
    this.onIssues,
    this.onConflicts,
    this.onTests,
    this.showFileTree = false,
    this.onToggleFileTree,
  });

  @override
  ConsumerState<ProjectOverview> createState() => _ProjectOverviewState();
}

class _ProjectOverviewState extends ConsumerState<ProjectOverview> {
  ActivityMode _activityMode = ActivityMode.weekly;
  @override
  void didUpdateWidget(covariant ProjectOverview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTrigger != widget.refreshTrigger) {
      developer.log('Refreshing ProjectOverview for ${widget.project.path}');
      // Defer invalidation to after the current frame to avoid setState during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          // Only invalidate fast, file-system dependent providers
          // Heavy providers (commits, sync status) should only refresh on explicit commit/push
          ref.invalidate(projectStatusProvider(widget.project.path));
          ref.invalidate(diffStatsProvider(widget.project.path));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    try {
      final recentCommitsAsync = ref.watch(
        recentCommitsProvider(widget.project.path),
      );
      final statusAsync = ref.watch(projectStatusProvider(widget.project.path));
      final remoteUrlAsync = ref.watch(remoteUrlProvider(widget.project.path));
      final createdDateAsync = ref.watch(
        repoCreationDateProvider(widget.project.path),
      );
      final diffStatsAsync = ref.watch(diffStatsProvider(widget.project.path));

      final syncStatusAsync = ref.watch(
        syncStatusProvider(widget.project.path),
      );
      final commitActivityAsync = ref.watch(
        commitActivityProvider(widget.project.path),
      );
      final totalCommitsAsync = ref.watch(
        totalCommitCountProvider(widget.project.path),
      );
      final repoOwnerAsync = ref.watch(
        repoOwnerUsernameProvider(widget.project.path),
      );
      final ghUsernameMap =
          ref.watch(githubContributorMapProvider(widget.project.path)).value ??
          {};

      final settings = ref.watch(settingsProvider);
      final autoPushEnabled = settings.autoPush;
      final countdownAsync = ref.watch(
        pushCountdownProvider(widget.project.path),
      );
      final countdown = countdownAsync.value;

      // Combine loading states or handle individually. For simplicity, we'll show loading if any critical data is loading.
      // if (recentCommitsAsync.isLoading || statusAsync.isLoading) {
      //   return Center(
      //     child: CircularProgressIndicator(
      //       color: context.semanticColors.primary,
      //     ),
      //   );
      // }

      final recentCommits = recentCommitsAsync.value ?? [];
      final status = statusAsync.value ?? [];
      final staged = <String>[];
      final unstaged = <String>[];

      for (final item in status) {
        if (item.length < 4) continue;
        final x = item[0];
        final y = item[1];

        if (x != ' ' && x != '?') {
          staged.add(item);
        }
        if (y != ' ' || (x == '?' && y == '?')) {
          unstaged.add(item);
        }
      }

      final hasStaged = staged.isNotEmpty;
      final hasUnstaged = unstaged.isNotEmpty;
      final isClean = !hasStaged && !hasUnstaged;

      final remoteUrl = remoteUrlAsync.value;
      final createdDate = createdDateAsync.value;

      final syncStatus = syncStatusAsync.value ?? {'ahead': 0, 'behind': 0};
      final aheadCount = syncStatus['ahead'] ?? 0;
      final behindCount = syncStatus['behind'] ?? 0;
      final commitActivity = commitActivityAsync.value ?? {};
      final currentBranchAsync = ref.watch(
        currentBranchProvider(widget.project.path),
      );
      final currentBranch = currentBranchAsync.value ?? 'HEAD';

      return Padding(
        padding: 32.padH + 32.padB,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            24.sH,
            // Title Header
            // Title Header (includes Push button)
            _buildTitleHeader(
              currentBranch,
              aheadCount,
              behindCount,
              status.isNotEmpty,
              countdown: countdown,
              autoPushEnabled: autoPushEnabled,
            ),
            24.sH,
            // Grid Layout
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left Column (3/5)
                  Expanded(
                    flex: 3,
                    child: Column(
                      children: [
                        // Unstashed Files / Changes - Expanded to fill remaining space
                        Expanded(
                          child: Column(
                            children: [
                              if (statusAsync.isLoading &&
                                  !statusAsync.hasValue)
                                Expanded(
                                  child: _buildCard(
                                    title: 'Changes',
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: context.semanticColors.primary,
                                      ),
                                    ),
                                  ),
                                )
                              else ...[
                                if (hasStaged)
                                  Expanded(
                                    child: _buildCard(
                                      title:
                                          'Staged Changes (${staged.length.formatted})',
                                      headerAction: _buildHeaderActionButton(
                                        label: 'Unstage All',
                                        iconPath: 'assets/svg/minus-small.svg',
                                        color: Colors.orange,
                                        onTap: _unstageAll,
                                      ),
                                      child: _buildStatusList(
                                        staged,
                                        diffStatsAsync.value ?? {},
                                        isStaged: true,
                                      ),
                                    ),
                                  ),
                                if (hasStaged && hasUnstaged) 16.sH,
                                if (hasUnstaged || isClean)
                                  Expanded(
                                    child: _buildCard(
                                      title:
                                          'Changes (${unstaged.length.formatted})',
                                      headerAction: hasUnstaged
                                          ? _buildHeaderActionButton(
                                              label: 'Stage All',
                                              iconPath:
                                                  'assets/svg/plus-small.svg',
                                              color: Colors.green,
                                              onTap: _stageAll,
                                            )
                                          : null,
                                      child: isClean
                                          ? _buildCleanState()
                                          : _buildStatusList(
                                              unstaged,
                                              diffStatsAsync.value ?? {},
                                              isStaged: false,
                                            ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                        24.sH,
                        // Recent Commits - Fixed Height for ~3 items
                        SizedBox(
                          height: 205.h,
                          child: _buildCard(
                            title: 'Recent Commits',
                            headerAction: TextButton(
                              onPressed: widget.onViewCommitHistory,
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 4.h,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'View All',
                                    style: TextStyle(
                                      color: context.semanticColors.primary,
                                      fontSize: 12.sp,
                                    ),
                                  ),
                                  SizedBox(width: 4.w),
                                  Icon(
                                    Iconsax.arrow_right_3_copy,
                                    size: 14.sp,
                                    color: context.semanticColors.primary,
                                  ),
                                ],
                              ),
                            ),
                            child:
                                recentCommitsAsync.isLoading &&
                                    recentCommits.isEmpty
                                ? Center(
                                    child: CircularProgressIndicator(
                                      color: context.semanticColors.primary,
                                    ),
                                  )
                                : recentCommits.isEmpty
                                ? const Center(
                                    child: Text(
                                      'No commits yet',
                                      style: TextStyle(color: Colors.white24),
                                    ),
                                  )
                                : ListView.separated(
                                    itemCount: recentCommits.length,
                                    separatorBuilder: (context, index) =>
                                        SizedBox(height: 12.h),
                                    itemBuilder: (context, index) {
                                      final commit = recentCommits[index];
                                      return _buildCommitItem(
                                        commit,
                                        repoOwner: repoOwnerAsync.value,
                                        ghUsernameMap: ghUsernameMap,
                                      );
                                    },
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  24.sW,
                  // Right Column (2/5)
                  Expanded(
                    flex: 2,
                    child: Column(
                      children: [
                        // Project Details
                        _buildCard(
                          title: 'Project Details',
                          child: Column(
                            children: [
                              _buildDetailRow(
                                'Status',
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Container(
                                      width: 8.w,
                                      height: 8.w,
                                      decoration: BoxDecoration(
                                        color: status.isEmpty
                                            ? Colors.green
                                            : Colors.amber,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    8.sW,
                                    Text(
                                      status.isEmpty
                                          ? 'Up to date'
                                          : '${status.length.formatted} uncommitted ${status.length == 1 ? 'change' : 'changes'}',
                                      style: TextStyle(
                                        color: status.isEmpty
                                            ? Colors.green
                                            : Colors.amber,
                                        fontSize: 13.sp,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              16.sH,
                              _buildDetailRow(
                                'Remote',
                                InkWell(
                                  onTap: () async {
                                    if (remoteUrl != null) {
                                      final uri = Uri.parse(
                                        remoteUrl.replaceAll('.git', ''),
                                      );
                                      if (await canLaunchUrl(uri)) {
                                        await launchUrl(uri);
                                      }
                                    }
                                  },
                                  hoverColor: Colors.transparent,
                                  highlightColor: Colors.transparent,
                                  splashColor: Colors.transparent,
                                  child: Text(
                                    remoteUrl?.replaceAll('https://', '') ??
                                        'No remote',
                                    style: TextStyle(
                                      color: context.semanticColors.primary,
                                      decoration: remoteUrl != null
                                          ? TextDecoration.underline
                                          : null,
                                      decorationColor: remoteUrl != null
                                          ? context.semanticColors.primary
                                          : null,
                                      fontSize: 13.sp,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              16.sH,
                              _buildDetailRow(
                                'Created',
                                Text(
                                  createdDate != null
                                      ? timeago.format(createdDate)
                                      : 'Unknown',
                                  style: TextStyle(
                                    color: context.semanticColors.textPrimary,
                                    fontSize: 13.sp,
                                  ),
                                ),
                              ),
                              16.sH,
                              _buildDetailRow(
                                'Last Commit',
                                Text(
                                  recentCommits.isNotEmpty &&
                                          recentCommits.first['date'] != null
                                      ? timeago.format(
                                          DateTime.parse(
                                            recentCommits.first['date']!,
                                          ).toLocal(),
                                        )
                                      : 'Never',
                                  style: TextStyle(
                                    color: context.semanticColors.textPrimary,
                                    fontSize: 13.sp,
                                  ),
                                ),
                              ),
                              16.sH,
                              _buildDetailRow(
                                'Total Commits',
                                Text(
                                  totalCommitsAsync.isLoading
                                      ? '...'
                                      : (totalCommitsAsync.value ?? 0)
                                            .formatted,
                                  style: TextStyle(
                                    color: context.semanticColors.textPrimary,
                                    fontSize: 13.sp,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        24.sH,
                        // Commit Activity
                        Expanded(
                          child: _buildCard(
                            title: 'Commit Activity',
                            headerAction: _buildActivityModeToggle(),
                            child: _buildCommitActivityChart(commitActivity),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    } catch (e, stack) {
      developer.log('Error building ProjectOverview: $e', stackTrace: stack);
      return Center(
        child: SelectableText(
          'Error building ProjectOverview: $e\n$stack',
          style: const TextStyle(color: Colors.red),
        ),
      );
    }
  }

  Widget _buildTitleHeader(
    String currentBranch,
    int aheadCount,
    int behindCount,
    bool hasChanges, {
    String? countdown,
    bool autoPushEnabled = false,
  }) {
    final isPushDisabled = !hasChanges && aheadCount == 0;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              mainAxisSize: MainAxisSize.max,
              children: [
                Text(
                  'Project Overview: ${widget.project.name}',
                  style: TextStyle(
                    color: context.semanticColors.textPrimary,
                    fontSize: 24.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                8.sW,
                if (widget.isRefreshing)
                  Padding(
                    padding: EdgeInsets.all(8.r),
                    child: SizedBox(
                      width: 18.sp,
                      height: 18.sp,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          context.semanticColors.primary,
                        ),
                      ),
                    ),
                  )
                else
                  IconButton(
                    onPressed: widget.onRefresh,
                    icon: Icon(
                      Iconsax.refresh_copy,
                      color: context.semanticColors.textSecondary,
                      size: 20.sp,
                    ),
                    tooltip: 'Refresh project status (Ctrl+R)',
                    splashRadius: 20.r,
                  ),
                // File Explorer toggle moved into the popup menu below.
                // Menu is always shown — "Show in file manager" doesn't
                // depend on a callback so it's universally available.
                PopupMenuButton<String>(
                    tooltip: 'More tools',
                    offset: Offset(0, 40.h),
                    color: context.semanticColors.background,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                      side: BorderSide(color: context.semanticColors.border),
                    ),
                    onSelected: (value) async {
                      switch (value) {
                        case 'file_tree':
                          widget.onToggleFileTree?.call();
                        case 'repo_stats':
                          widget.onViewRepoStats?.call();
                        case 'code_review':
                          widget.onCodeReview?.call();
                        case 'ci_cd':
                          widget.onCiCd?.call();
                        case 'pull_requests':
                          widget.onPullRequests?.call();
                        case 'issues':
                          widget.onIssues?.call();
                        case 'conflicts':
                          widget.onConflicts?.call();
                        case 'tests':
                          widget.onTests?.call();
                        case 'show_in_folder':
                          final ok = await velocity_shell.showInFolder(
                            widget.project.path,
                          );
                          if (!ok && context.mounted) {
                            SnackbarUtils.showError(
                              context,
                              message: 'Couldn\'t open the folder.',
                            );
                          }
                      }
                    },
                    itemBuilder: (ctx) => [
                      if (widget.onToggleFileTree != null)
                        PopupMenuItem<String>(
                          value: 'file_tree',
                          child: Row(
                            children: [
                              Icon(
                                Iconsax.folder_2_copy,
                                size: 18.sp,
                                color: widget.showFileTree
                                    ? ctx.semanticColors.primary
                                    : ctx.semanticColors.textPrimary,
                              ),
                              12.sW,
                              Text(
                                widget.showFileTree
                                    ? 'Hide File Explorer'
                                    : 'Show File Explorer',
                                style: TextStyle(
                                  color: ctx.semanticColors.textPrimary,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (widget.onViewRepoStats != null)
                        PopupMenuItem<String>(
                          value: 'repo_stats',
                          child: Row(
                            children: [
                              Icon(
                                Iconsax.chart_copy,
                                size: 18.sp,
                                color: ctx.semanticColors.textPrimary,
                              ),
                              12.sW,
                              Text(
                                'Repository Statistics',
                                style: TextStyle(
                                  color: ctx.semanticColors.textPrimary,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (widget.onCodeReview != null)
                        PopupMenuItem<String>(
                          value: 'code_review',
                          child: Row(
                            children: [
                              Icon(
                                Iconsax.code_circle_copy,
                                size: 18.sp,
                                color: ctx.semanticColors.textPrimary,
                              ),
                              12.sW,
                              Text(
                                'AI Code Review',
                                style: TextStyle(
                                  color: ctx.semanticColors.textPrimary,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (widget.onCiCd != null)
                        PopupMenuItem<String>(
                          value: 'ci_cd',
                          child: Row(
                            children: [
                              Icon(
                                Iconsax.status_copy,
                                size: 18.sp,
                                color: ctx.semanticColors.textPrimary,
                              ),
                              12.sW,
                              Text(
                                'CI/CD Status',
                                style: TextStyle(
                                  color: ctx.semanticColors.textPrimary,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (widget.onPullRequests != null)
                        PopupMenuItem<String>(
                          value: 'pull_requests',
                          child: Row(
                            children: [
                              Icon(
                                Iconsax.arrow_swap_horizontal_copy,
                                size: 18.sp,
                                color: ctx.semanticColors.textPrimary,
                              ),
                              12.sW,
                              Text(
                                'Pull Requests',
                                style: TextStyle(
                                  color: ctx.semanticColors.textPrimary,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (widget.onIssues != null)
                        PopupMenuItem<String>(
                          value: 'issues',
                          child: Row(
                            children: [
                              Icon(
                                Iconsax.message_question_copy,
                                size: 18.sp,
                                color: ctx.semanticColors.textPrimary,
                              ),
                              12.sW,
                              Text(
                                'Issues',
                                style: TextStyle(
                                  color: ctx.semanticColors.textPrimary,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (widget.onConflicts != null)
                        PopupMenuItem<String>(
                          value: 'conflicts',
                          child: Row(
                            children: [
                              Icon(
                                Iconsax.warning_2_copy,
                                size: 18.sp,
                                color: ctx.semanticColors.textPrimary,
                              ),
                              12.sW,
                              Text(
                                'Conflict Resolution',
                                style: TextStyle(
                                  color: ctx.semanticColors.textPrimary,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (widget.onTests != null)
                        PopupMenuItem<String>(
                          value: 'tests',
                          child: Row(
                            children: [
                              Icon(
                                Iconsax.flash_1_copy,
                                size: 18.sp,
                                color: ctx.semanticColors.textPrimary,
                              ),
                              12.sW,
                              Text(
                                'Tests',
                                style: TextStyle(
                                  color: ctx.semanticColors.textPrimary,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                      // Divider before universal "Show in file manager"
                      // (only when there are other items above it).
                      if (widget.onToggleFileTree != null ||
                          widget.onViewRepoStats != null ||
                          widget.onCodeReview != null ||
                          widget.onCiCd != null ||
                          widget.onPullRequests != null ||
                          widget.onIssues != null ||
                          widget.onConflicts != null ||
                          widget.onTests != null)
                        const PopupMenuDivider(),
                      PopupMenuItem<String>(
                        value: 'show_in_folder',
                        child: Row(
                          children: [
                            Icon(
                              Iconsax.folder_open_copy,
                              size: 18.sp,
                              color: ctx.semanticColors.textPrimary,
                            ),
                            12.sW,
                            Text(
                              'Show in file manager',
                              style: TextStyle(
                                color: ctx.semanticColors.textPrimary,
                                fontSize: 13.sp,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    icon: Icon(
                      Iconsax.menu_copy,
                      color: context.semanticColors.textSecondary,
                      size: 20.sp,
                    ),
                  ),
              ],
            ),
            8.sH,
            Row(
              children: [
                Text(
                  '${_truncatePath(widget.project.path)} on ',
                  style: TextStyle(
                    color: context.semanticColors.textSecondary,
                    fontSize: 14.sp,
                  ),
                ),
                2.sW,
                _BranchSwitcher(
                  currentBranch: currentBranch,
                  projectPath: widget.project.path,
                  onBranchChanged: () {
                    // Refresh all providers when branch changes
                    ref.invalidate(projectStatusProvider(widget.project.path));
                    ref.invalidate(currentBranchProvider(widget.project.path));
                    ref.invalidate(recentCommitsProvider(widget.project.path));
                    ref.invalidate(branchListProvider(widget.project.path));
                  },
                ),
              ],
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (widget.isAutoCommitting) ...[
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                decoration: BoxDecoration(
                  color: context.semanticColors.cardBackground.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: context.semanticColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 16.w,
                      height: 16.w,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          context.semanticColors.primary,
                        ),
                      ),
                    ),
                    12.sW,
                    Text(
                      widget.loadingText ?? 'Pushing changes...',
                      style: TextStyle(
                        color: context.semanticColors.textPrimary,
                        fontSize: 13.sp,
                      ),
                    ),
                    12.sW,
                    InkWell(
                      onTap: widget.onCancelAutoCommit,
                      borderRadius: BorderRadius.circular(12.r),
                      child: SvgPicture.asset(
                        'assets/svg/circle-xmark.svg',
                        width: 16.w,
                        height: 16.w,
                        colorFilter: ColorFilter.mode(
                          context.semanticColors.textSecondary,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (autoPushEnabled && countdown != null) ...[
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                decoration: BoxDecoration(
                  color: context.semanticColors.cardBackground.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: context.semanticColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Iconsax.timer_1_copy,
                      size: 16.w,
                      color: context.semanticColors.primary,
                    ),
                    12.sW,
                    Text(
                      countdown,
                      style: TextStyle(
                        color: context.semanticColors.textPrimary,
                        fontSize: 13.sp,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            8.sH,
            Row(
              children: [
                // Stash button
                _StashButton(
                  projectPath: widget.project.path,
                  hasChanges: hasChanges,
                  onAction: () {
                    ref.invalidate(projectStatusProvider(widget.project.path));
                    ref.invalidate(stashListProvider(widget.project.path));
                  },
                ),
                8.sW,
                // Undo Last Commit button
                _UndoCommitButton(
                  projectPath: widget.project.path,
                  onAction: () {
                    ref.invalidate(projectStatusProvider(widget.project.path));
                    ref.invalidate(recentCommitsProvider(widget.project.path));
                  },
                ),
                8.sW,
                _buildHeaderAction(
                  'Push${aheadCount > 0 ? ' (${aheadCount.formatted})' : ''}',
                  'assets/svg/progress-upload.svg',
                  isPrimary: true,
                  isDisabled: isPushDisabled || widget.isAutoCommitting,
                  onPressed: widget.onPush ?? () {},
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  String _truncatePath(String path) {
    if (path.isEmpty) return path;

    // Detect separator
    final isWindows = path.contains('\\');
    final separator = isWindows ? '\\' : '/';

    final parts = path.split(separator);
    final validParts = parts.where((p) => p.isNotEmpty).toList();

    if (validParts.length > 5) {
      final firstThree = validParts.take(2).join(separator);
      final lastTwo = validParts.skip(validParts.length - 1).join(separator);

      // Re-add leading separator if it was absolute path on unix
      final prefix = (!isWindows && path.startsWith('/')) ? '/' : '';

      return '$prefix$firstThree$separator...$separator$lastTwo';
    }

    return path;
  }

  Widget _buildHeaderAction(
    String label,
    String iconPath, {
    required VoidCallback onPressed,
    bool isPrimary = false,
    bool isDisabled = false,
  }) {
    return IgnorePointer(
      ignoring: isDisabled,
      child: Opacity(
        opacity: isDisabled ? 0.5 : 1.0,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(6.r),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: isPrimary ? const Color(0xFF1D4ED8) : Colors.transparent,
              borderRadius: BorderRadius.circular(6.r),
            ),
            child: Row(
              children: [
                SvgPicture.asset(
                  iconPath,
                  width: 16.w,
                  height: 16.w,
                  colorFilter: const ColorFilter.mode(
                    Colors.white,
                    BlendMode.srcIn,
                  ),
                ),
                8.sW,
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required Widget child,
    Widget? headerAction,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: context.semanticColors.cardBackground.withValues(
          alpha: 0.5,
        ), // slate-900/50
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: context.semanticColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: context.semanticColors.textPrimary,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              ?headerAction,
            ],
          ),
          16.sH,
          Flexible(child: child),
        ],
      ),
    );
  }

  Widget _buildHeaderActionButton({
    required String label,
    required String iconPath,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6.r),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              iconPath,
              width: 14.sp,
              height: 14.sp,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            4.sW,
            Text(
              label,
              style: TextStyle(color: color, fontSize: 12.sp),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _stageAll() async {
    try {
      await ref.read(gitServiceProvider).add(widget.project.path);
      ref.invalidate(projectStatusProvider(widget.project.path));
      ref.invalidate(diffStatsProvider(widget.project.path));
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, message: 'Stage failed: $e');
      }
    }
  }

  Future<void> _unstageAll() async {
    try {
      await ref.read(gitServiceProvider).runGitCommand([
        'reset',
        'HEAD',
      ], widget.project.path);
      ref.invalidate(projectStatusProvider(widget.project.path));
      ref.invalidate(diffStatsProvider(widget.project.path));
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, message: 'Unstage failed: $e');
      }
    }
  }

  Widget _buildCleanState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: context.semanticColors.primaryWithOpacity,
              shape: BoxShape.circle,
            ),
            child: SvgPicture.asset(
              'assets/svg/check-circle.svg',
              width: 28.w,
              height: 28.w,
              colorFilter: ColorFilter.mode(
                context.semanticColors.primary,
                BlendMode.srcIn,
              ),
            ),
          ),
          12.sH,
          Text(
            'Working directory is clean',
            style: TextStyle(
              color: context.semanticColors.textPrimary,
              fontSize: 15.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          4.sH,
          Text(
            "No changes to commit. You're all up to date!",
            style: TextStyle(
              color: context.semanticColors.textSecondary,
              fontSize: 13.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusList(
    List<String> statusList,
    Map<String, dynamic> diffStats, {
    bool isStaged = false,
  }) {
    return ListView.builder(
      shrinkWrap: true,
      itemCount: statusList.length,
      itemBuilder: (context, index) {
        final item = statusList[index];
        final statusCode = item.substring(0, 2);
        final fullPath = item.substring(3);
        final fileName = fullPath.split('/').last;
        final directory = fullPath.contains('/')
            ? fullPath.substring(0, fullPath.lastIndexOf('/'))
            : '';

        // Get stats for this file
        final stats = diffStats[fullPath] ?? '';

        // Determine file type for icon
        final isUntracked = statusCode.contains('?');
        final isDeleted = statusCode.contains('D');

        String iconPath = 'assets/svg/file-edit.svg';
        Color iconColor = Colors.amber;

        if (isUntracked) {
          iconPath = 'assets/svg/add-document.svg';
          iconColor = Colors.green;
        } else if (isDeleted) {
          iconPath = 'assets/svg/trash.svg';
          iconColor = Colors.red;
        }

        return _StatusListItem(
          key: ValueKey('$fullPath-$isStaged'),
          fullPath: fullPath,
          fileName: fileName,
          directory: directory,
          stats: stats is String ? stats : '',
          iconPath: iconPath,
          iconColor: iconColor,
          isUntracked: isUntracked,
          isDeleted: isDeleted,
          isStaged: isStaged,
          projectPath: widget.project.path,
          onAction: () {
            // Refresh the status after any action
            ref.invalidate(projectStatusProvider(widget.project.path));
            ref.invalidate(diffStatsProvider(widget.project.path));
          },
        );
      },
    );
  }

  Widget _buildCommitItem(
    Map<String, String> commit, {
    String? repoOwner,
    Map<String, String> ghUsernameMap = const {},
  }) {
    final message = commit['message'] ?? '';
    final subject = message.split('\n').first;
    final author = commit['author'] ?? 'Unknown';
    final email = commit['email'] ?? '';

    // Resolve GitHub username using the contributor map (most reliable),
    // then fall back to repo owner match, then to extracted username from email.
    String? avatarUsername = ghUsernameMap[author] ?? ghUsernameMap[email];
    if (avatarUsername == null) {
      final extractedUsername = commit['username'] ?? author;
      if (repoOwner != null &&
          author.toLowerCase().contains(repoOwner.toLowerCase())) {
        avatarUsername = repoOwner;
      } else {
        avatarUsername = extractedUsername;
      }
    }

    final date = DateTime.parse(
      commit['date'] ?? DateTime.now().toIso8601String(),
    ).toLocal();
    final hash = commit['hash'] ?? '';

    return Tooltip(
      waitDuration: const Duration(milliseconds: 500),
      showDuration: const Duration(seconds: 5),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: context.semanticColors.background,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: context.semanticColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      richMessage: TextSpan(
        children: [
          TextSpan(
            text: '${message.replaceAll('- ', '• ')}\n',
            style: TextStyle(
              fontSize: 12.sp,
              color: context.semanticColors.textPrimary,
            ),
          ),
          TextSpan(
            text: '\n$author',
            style: TextStyle(
              fontSize: 12.sp,
              color: context.semanticColors.textSecondary,
            ),
          ),
          TextSpan(
            text: ' • ${timeago.format(date)}',
            style: TextStyle(
              fontSize: 12.sp,
              color: context.semanticColors.textSecondary,
            ),
          ),
          if (hash.isNotEmpty)
            TextSpan(
              text: '\n$hash',
              style: TextStyle(
                fontSize: 10.sp,
                fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                color: context.semanticColors.textSecondary.withOpacity(0.7),
                height: 1.5,
              ),
            ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14.r,
            backgroundColor: Colors.grey[800],
            foregroundImage: NetworkImage(
              'https://github.com/$avatarUsername.png?s=64',
            ),
            onForegroundImageError: (_, _) {},
            child: Text(
              author.substring(0, 1).toUpperCase(),
              style: TextStyle(color: Colors.white, fontSize: 11.sp),
            ),
          ),
          12.sW,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subject,
                  style: TextStyle(
                    color: context.semanticColors.textPrimary,
                    fontSize: 13.sp,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                4.sH,
                Row(
                  children: [
                    Text(
                      '$author committed ${timeago.format(date)}',
                      style: TextStyle(
                        color: context.semanticColors.textSecondary,
                        fontSize: 11.sp,
                      ),
                    ),
                    8.sW,
                    Text(
                      '·',
                      style: TextStyle(
                        color: context.semanticColors.textSecondary,
                        fontSize: 11.sp,
                      ),
                    ),
                    8.sW,
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 4.w,
                        vertical: 1.h,
                      ),
                      decoration: BoxDecoration(
                        color: context.semanticColors.primaryWithOpacity,
                        borderRadius: BorderRadius.circular(4.r),
                      ),
                      child: Text(
                        hash.substring(0, 7),
                        style: TextStyle(
                          color: context.semanticColors.primary,
                          fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                          fontSize: 10.sp,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, Widget value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: context.semanticColors.textSecondary,
            fontSize: 13.sp,
          ),
        ),
        24.sW,
        Expanded(
          child: Align(alignment: Alignment.centerRight, child: value),
        ),
      ],
    );
  }

  Widget _buildActivityModeToggle() {
    return Container(
      padding: EdgeInsets.all(2.w),
      decoration: BoxDecoration(
        color: context.semanticColors.hoverBackground,
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: ActivityMode.values.map((mode) {
          final isSelected = _activityMode == mode;
          final label = switch (mode) {
            ActivityMode.weekly => 'W',
            ActivityMode.monthly => 'M',
            ActivityMode.yearly => 'Y',
          };
          return GestureDetector(
            onTap: () => setState(() => _activityMode = mode),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: isSelected
                    ? context.semanticColors.primary
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(4.r),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? Colors.white
                      : context.semanticColors.textSecondary,
                  fontSize: 10.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCommitActivityChart(Map<String, int> activityRaw) {
    // Convert string dates to DateTime and aggregate by period
    final activityMap = <DateTime, int>{};
    for (final entry in activityRaw.entries) {
      final date = DateTime.tryParse(entry.key);
      if (date != null) {
        // Normalize to date only (no time)
        final dateOnly = DateTime(date.year, date.month, date.day);
        activityMap[dateOnly] = (activityMap[dateOnly] ?? 0) + entry.value;
      }
    }

    // Generate time periods based on mode
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);

    List<DateTime> periods;
    String Function(DateTime) labelFormatter;
    int barCount;

    switch (_activityMode) {
      case ActivityMode.weekly:
        // Current week: Monday to Sunday
        barCount = 7;
        final daysFromMonday = todayOnly.weekday - 1;
        final monday = todayOnly.subtract(Duration(days: daysFromMonday));
        periods = List.generate(7, (i) => monday.add(Duration(days: i)));
        labelFormatter = (date) =>
            ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][date.weekday - 1];
        break;

      case ActivityMode.monthly:
        // Current month: 1-7, 8-14, 15-21, 22-end
        barCount = 4;
        final year = today.year;
        final month = today.month;
        periods = [
          DateTime(year, month, 1),
          DateTime(year, month, 8),
          DateTime(year, month, 15),
          DateTime(year, month, 22),
        ];
        labelFormatter = (date) {
          if (date.day == 1) return 'Wk1';
          if (date.day == 8) return 'Wk2';
          if (date.day == 15) return 'Wk3';
          return 'Wk4';
        };
        break;

      case ActivityMode.yearly:
        // Current year: January to December
        barCount = 12;
        final year = today.year;
        periods = List.generate(12, (i) => DateTime(year, i + 1, 1));
        labelFormatter = (date) => [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ][date.month - 1];
        break;
    }

    // Build activity map for periods
    final activity = <DateTime, int>{};

    switch (_activityMode) {
      case ActivityMode.weekly:
        for (final day in periods) {
          activity[day] = activityMap[day] ?? 0;
        }
        break;

      case ActivityMode.monthly:
        final year = today.year;
        final month = today.month;
        final lastDayOfMonth = DateTime(year, month + 1, 0).day;

        developer.log(
          'Monthly view: year=$year, month=$month, lastDay=$lastDayOfMonth',
        );
        developer.log('ActivityMap dates: ${activityMap.keys.toList()}');

        // Week 1: 1-7
        int sum1 = 0;
        for (int d = 1; d <= 7; d++) {
          final key = DateTime(year, month, d);
          final value = activityMap[key] ?? 0;
          if (value > 0) developer.log('Wk1 day $d: $value commits');
          sum1 += value;
        }
        activity[periods[0]] = sum1;
        developer.log('Wk1 total: $sum1');

        // Week 2: 8-14
        int sum2 = 0;
        for (int d = 8; d <= 14; d++) {
          sum2 += activityMap[DateTime(year, month, d)] ?? 0;
        }
        activity[periods[1]] = sum2;
        developer.log('Wk2 total: $sum2');

        // Week 3: 15-21
        int sum3 = 0;
        for (int d = 15; d <= 21; d++) {
          sum3 += activityMap[DateTime(year, month, d)] ?? 0;
        }
        activity[periods[2]] = sum3;
        developer.log('Wk3 total: $sum3');

        // Week 4: 22-end of month
        int sum4 = 0;
        for (int d = 22; d <= lastDayOfMonth; d++) {
          sum4 += activityMap[DateTime(year, month, d)] ?? 0;
        }
        activity[periods[3]] = sum4;
        developer.log('Wk4 total: $sum4');
        break;

      case ActivityMode.yearly:
        final year = today.year;
        developer.log('Yearly view: year=$year');
        developer.log('ActivityMap dates: ${activityMap.keys.toList()}');

        for (int m = 1; m <= 12; m++) {
          int sum = 0;
          activityMap.forEach((date, count) {
            if (date.year == year && date.month == m) {
              sum += count;
            }
          });
          activity[DateTime(year, m, 1)] = sum;
          if (sum > 0) {
            developer.log('Month $m: $sum commits');
          }
        }
        break;
    }

    final maxCommits = activity.values.fold(0, (a, b) => a > b ? a : b);
    final yMax = ((maxCommits / 4).ceil() * 4);
    final effectiveYMax = yMax == 0 ? 4 : yMax;

    final sortedKeys = activity.keys.toList()..sort();

    return LayoutBuilder(
      builder: (context, constraints) {
        final labelWidth = 24.w;
        final chartAreaHeight = constraints.maxHeight - 26.h;
        final barWidth =
            (constraints.maxWidth - labelWidth - 16.w) / (barCount + 2);

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  // Grid Lines
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: chartAreaHeight,
                    child: Column(
                      children: List.generate(4, (index) {
                        return Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: context.semanticColors.textSecondary
                                      .withOpacity(0.1),
                                  width: 1,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  // Bars
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: sortedKeys.map((date) {
                      final count = activity[date] ?? 0;
                      final heightFactor = effectiveYMax > 0
                          ? count / effectiveYMax
                          : 0.0;
                      final barHeight = count > 0
                          ? chartAreaHeight * heightFactor
                          : 4.h;

                      return Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Tooltip(
                            message: '${count.formatted} commits',
                            child: Container(
                              width: barWidth.w,
                              height: barHeight < 4.h ? 4.h : barHeight,
                              decoration: BoxDecoration(
                                color: count > 0
                                    ? context.semanticColors.primary
                                    : const Color(0xFF334155),
                                borderRadius: BorderRadius.circular(4.r),
                              ),
                            ),
                          ),
                          8.sH,
                          Text(
                            labelFormatter(date),
                            style: TextStyle(
                              color: context.semanticColors.textSecondary,
                              fontSize: 10.sp,
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            8.sW,
            // Y-Axis Labels
            SizedBox(
              width: labelWidth,
              height: chartAreaHeight,
              child: Column(
                children: List.generate(4, (index) {
                  final value = (effectiveYMax * (4 - index) / 4).round();
                  return Expanded(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Transform.translate(
                        offset: const Offset(0, -6),
                        child: Text(
                          value.formatted,
                          style: TextStyle(
                            color: context.semanticColors.textSecondary,
                            fontSize: 10.sp,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Stateful widget for list items with hover action buttons
class _StatusListItem extends ConsumerStatefulWidget {
  final String fullPath;
  final String fileName;
  final String directory;
  final String stats;
  final String iconPath;
  final Color iconColor;
  final bool isUntracked;
  final bool isDeleted;
  final bool isStaged;
  final String projectPath;
  final VoidCallback onAction;

  const _StatusListItem({
    super.key,
    required this.fullPath,
    required this.fileName,
    required this.directory,
    required this.stats,
    required this.iconPath,
    required this.iconColor,
    required this.isUntracked,
    required this.isDeleted,
    required this.isStaged,
    required this.projectPath,
    required this.onAction,
  });

  @override
  ConsumerState<_StatusListItem> createState() => _StatusListItemState();
}

class _StatusListItemState extends ConsumerState<_StatusListItem> {
  bool _isHovered = false;
  bool _isLoading = false;

  Future<void> _stageFile() async {
    setState(() => _isLoading = true);
    try {
      final gitService = ref.read(gitServiceProvider);
      await gitService.stageFile(widget.projectPath, widget.fullPath);
      widget.onAction();
    } catch (e) {
      debugPrint('Error staging file: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _unstageFile() async {
    setState(() => _isLoading = true);
    try {
      final gitService = ref.read(gitServiceProvider);
      await gitService.unstageFile(widget.projectPath, widget.fullPath);
      widget.onAction();
    } catch (e) {
      debugPrint('Error unstaging file: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _discardFile() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.semanticColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
        title: Text(
          widget.isUntracked ? 'Delete File?' : 'Discard Changes?',
          style: TextStyle(color: ctx.semanticColors.textPrimary),
        ),
        content: Text(
          widget.isUntracked
              ? 'This will permanently delete "${widget.fileName}".'
              : 'This will discard all changes to "${widget.fileName}".',
          style: TextStyle(color: ctx.semanticColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(color: ctx.semanticColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(widget.isUntracked ? 'Delete' : 'Discard'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _isLoading = true);
    try {
      final gitService = ref.read(gitServiceProvider);
      if (widget.isUntracked) {
        await gitService.deleteUntrackedFile(
          widget.projectPath,
          widget.fullPath,
        );
      } else {
        await gitService.discardFile(widget.projectPath, widget.fullPath);
      }
      widget.onAction();
    } catch (e) {
      debugPrint('Error discarding file: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openDiffViewer() {
    showDialog(
      context: context,
      builder: (_) => SideBySideDiffView(
        repoPath: widget.projectPath,
        filePath: widget.fullPath,
        staged: widget.isStaged,
        isNewFile: widget.isUntracked,
        isDeleted: widget.isDeleted,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: InkWell(
        onTap: _openDiffViewer,
        borderRadius: BorderRadius.circular(6.r),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 6.h),
          child: Row(
            children: [
              SvgPicture.asset(
                widget.iconPath,
                width: 16.w,
                height: 16.w,
                colorFilter: ColorFilter.mode(
                  widget.iconColor,
                  BlendMode.srcIn,
                ),
              ),
              12.sW,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.fileName,
                            style: TextStyle(
                              color: context.semanticColors.textPrimary,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w600,
                              decoration: widget.isDeleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (widget.stats.isNotEmpty) ...[
                          8.sW,
                          RichText(
                            text: TextSpan(
                              style: TextStyle(
                                fontSize: 11.sp,
                                fontFamily:
                                    GoogleFonts.jetBrainsMono().fontFamily,
                              ),
                              children: [
                                TextSpan(
                                  text: widget.stats.split(' ').isNotEmpty
                                      ? widget.stats.split(' ')[0]
                                      : '',
                                  style: const TextStyle(color: Colors.green),
                                ),
                                const TextSpan(text: '  '),
                                TextSpan(
                                  text: widget.stats.split(' ').length > 1
                                      ? widget.stats.split(' ')[1]
                                      : '',
                                  style: const TextStyle(
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          widget.isUntracked
                              ? 'New File'
                              : widget.isDeleted
                              ? 'Deleted'
                              : 'Modified',
                          style: TextStyle(
                            color: context.semanticColors.textSecondary,
                            fontSize: 12.sp,
                          ),
                        ),
                        if (widget.directory.isNotEmpty) ...[
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6.w),
                            child: Text(
                              '•',
                              style: TextStyle(
                                color: context.semanticColors.textSecondary,
                                fontSize: 12.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              widget.fullPath,
                              style: TextStyle(
                                color: context.semanticColors.textSecondary,
                                fontSize: 12.sp,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (_isLoading)
                SizedBox(
                  width: 24.w,
                  height: 24.w,
                  child: Padding(
                    padding: EdgeInsets.all(4.w),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.semanticColors.primary,
                    ),
                  ),
                )
              else if (_isHovered)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!widget.isStaged)
                      Tooltip(
                        message: 'Stage file',
                        child: InkWell(
                          onTap: _stageFile,
                          borderRadius: BorderRadius.circular(4.r),
                          child: Padding(
                            padding: EdgeInsets.all(4.w),
                            child: SvgPicture.asset(
                              'assets/svg/plus-small.svg',
                              width: 18.sp,
                              height: 18.sp,
                              colorFilter: const ColorFilter.mode(
                                Colors.green,
                                BlendMode.srcIn,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (widget.isStaged)
                      Tooltip(
                        message: 'Unstage file',
                        child: InkWell(
                          onTap: _unstageFile,
                          borderRadius: BorderRadius.circular(4.r),
                          child: Padding(
                            padding: EdgeInsets.all(4.w),
                            child: SvgPicture.asset(
                              'assets/svg/minus-small.svg',
                              width: 18.sp,
                              height: 18.sp,
                              colorFilter: const ColorFilter.mode(
                                Colors.orange,
                                BlendMode.srcIn,
                              ),
                            ),
                          ),
                        ),
                      ),
                    4.sW,
                    Tooltip(
                      message: widget.isUntracked
                          ? 'Delete file'
                          : 'Discard changes',
                      child: InkWell(
                        onTap: _discardFile,
                        borderRadius: BorderRadius.circular(4.r),
                        child: Padding(
                          padding: EdgeInsets.all(4.w),
                          child: SvgPicture.asset(
                            'assets/svg/rotate-left.svg',
                            width: 12.sp,
                            height: 12.sp,
                            colorFilter: const ColorFilter.mode(
                              Colors.red,
                              BlendMode.srcIn,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Clickable branch switcher widget with dropdown
class _BranchSwitcher extends ConsumerStatefulWidget {
  final String currentBranch;
  final String projectPath;
  final VoidCallback onBranchChanged;

  const _BranchSwitcher({
    required this.currentBranch,
    required this.projectPath,
    required this.onBranchChanged,
  });

  @override
  ConsumerState<_BranchSwitcher> createState() => _BranchSwitcherState();
}

class _BranchSwitcherState extends ConsumerState<_BranchSwitcher> {
  bool _isLoading = false;

  Future<void> _switchBranch(String branchName) async {
    if (branchName == widget.currentBranch) return;

    setState(() => _isLoading = true);
    try {
      final gitService = ref.read(gitServiceProvider);
      await gitService.switchBranch(widget.projectPath, branchName);
      widget.onBranchChanged();
    } catch (e) {
      debugPrint('Error switching branch: $e');
      if (mounted) {
        SnackbarUtils.showException(
          context,
          exception: e,
          title: 'Branch Error',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _createBranch() async {
    final controller = TextEditingController();
    final branchName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.semanticColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
        title: Text(
          'Create New Branch',
          style: TextStyle(color: ctx.semanticColors.textPrimary),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: ctx.semanticColors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Branch name (e.g., feature/my-feature)',
            hintStyle: TextStyle(color: ctx.semanticColors.textSecondary),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.r),
            ),
          ),
          onSubmitted: (value) => Navigator.of(ctx).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: TextStyle(color: ctx.semanticColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(
              'Create',
              style: TextStyle(color: ctx.semanticColors.primary),
            ),
          ),
        ],
      ),
    );

    if (branchName == null || branchName.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      final gitService = ref.read(gitServiceProvider);
      await gitService.createBranch(widget.projectPath, branchName);
      widget.onBranchChanged();
    } catch (e) {
      debugPrint('Error creating branch: $e');
      if (mounted) {
        SnackbarUtils.showException(
          context,
          exception: e,
          title: 'Branch Error',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _mergeBranch(String branchName) async {
    if (branchName == widget.currentBranch) return;

    // Confirm merge
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.semanticColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
        title: Text(
          'Merge Branch',
          style: TextStyle(color: ctx.semanticColors.textPrimary),
        ),
        content: RichText(
          text: TextSpan(
            style: TextStyle(
              color: ctx.semanticColors.textSecondary,
              fontSize: 14.sp,
            ),
            children: [
              const TextSpan(text: 'Merge '),
              TextSpan(
                text: branchName,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: ctx.semanticColors.primary,
                ),
              ),
              const TextSpan(text: ' into '),
              TextSpan(
                text: widget.currentBranch,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: ctx.semanticColors.textPrimary,
                ),
              ),
              const TextSpan(text: '?'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(color: ctx.semanticColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Merge',
              style: TextStyle(color: ctx.semanticColors.primary),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);
    try {
      final gitService = ref.read(gitServiceProvider);
      final result = await gitService.merge(widget.projectPath, branchName);
      widget.onBranchChanged();
      if (mounted) {
        SnackbarUtils.showSuccess(context, message: result);
      }
    } catch (e) {
      debugPrint('Error merging branch: $e');
      if (mounted) {
        SnackbarUtils.showError(
          context,
          message: '$e'
              .replaceAll('Exception: ', '')
              .replaceAll('Failed to merge branch: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final branchesAsync = ref.watch(branchListProvider(widget.projectPath));

    return PopupMenuButton<String>(
      enabled: !_isLoading,
      tooltip: 'Switch branch',
      offset: Offset(0, 30.h),
      color: context.semanticColors.background,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.r),
        side: BorderSide(color: context.semanticColors.border),
      ),
      onSelected: (value) {
        if (value == '__create__') {
          _createBranch();
        } else if (value.startsWith('__merge__:')) {
          final branchToMerge = value.replaceFirst('__merge__:', '');
          _mergeBranch(branchToMerge);
        } else {
          _switchBranch(value);
        }
      },
      itemBuilder: (context) {
        final branches = branchesAsync.hasValue
            ? branchesAsync.value!
            : <String, List<String>>{'local': <String>[], 'remote': <String>[]};
        final localBranches = branches['local'] ?? <String>[];
        final remoteBranches = branches['remote'] ?? <String>[];

        // Get other local branches (not current) for merge options
        final otherBranches = localBranches
            .where((b) => b != widget.currentBranch)
            .toList();

        return [
          // Local branches section
          if (localBranches.isNotEmpty) ...[
            PopupMenuItem<String>(
              enabled: false,
              height: 30.h,
              child: Text(
                'LOCAL BRANCHES',
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 11.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ...localBranches.map(
              (branch) => PopupMenuItem<String>(
                value: branch,
                child: Row(
                  children: [
                    if (branch == widget.currentBranch)
                      Icon(
                        Iconsax.tick_circle_copy,
                        size: 16.sp,
                        color: Colors.green,
                      )
                    else
                      SizedBox(width: 16.sp),
                    8.sW,
                    Expanded(
                      child: Text(
                        branch,
                        style: TextStyle(
                          color: context.semanticColors.textPrimary,
                          fontSize: 13.sp,
                          fontWeight: branch == widget.currentBranch
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          // Merge section - only show if there are other branches to merge
          if (otherBranches.isNotEmpty) ...[
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              enabled: false,
              height: 30.h,
              child: Text(
                'MERGE INTO ${widget.currentBranch.toUpperCase()}',
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 11.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ...otherBranches.map(
              (branch) => PopupMenuItem<String>(
                value: '__merge__:$branch',
                child: Row(
                  children: [
                    Icon(
                      Iconsax.code_1_copy,
                      size: 16.sp,
                      color: context.semanticColors.primary,
                    ),
                    8.sW,
                    Expanded(
                      child: Text(
                        branch,
                        style: TextStyle(
                          color: context.semanticColors.textPrimary,
                          fontSize: 13.sp,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          // Remote branches section
          if (remoteBranches.isNotEmpty) ...[
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              enabled: false,
              height: 30.h,
              child: Text(
                'REMOTE BRANCHES',
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 11.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ...remoteBranches
                .take(10)
                .map(
                  (branch) => PopupMenuItem<String>(
                    value: branch.replaceFirst('origin/', ''),
                    child: Row(
                      children: [
                        SizedBox(width: 16.sp),
                        8.sW,
                        Expanded(
                          child: Text(
                            branch,
                            style: TextStyle(
                              color: context.semanticColors.textSecondary,
                              fontSize: 13.sp,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
          // Create new branch option
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            value: '__create__',
            child: Row(
              children: [
                Icon(
                  Iconsax.add_copy,
                  size: 16.sp,
                  color: context.semanticColors.primary,
                ),
                8.sW,
                Text(
                  'New Branch',
                  style: TextStyle(
                    color: context.semanticColors.primary,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ];
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
        decoration: BoxDecoration(
          color: context.semanticColors.hoverBackground,
          borderRadius: BorderRadius.circular(4.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isLoading)
              SizedBox(
                width: 12.w,
                height: 12.w,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: context.semanticColors.textSecondary,
                ),
              )
            else
              Icon(
                Iconsax.hierarchy_copy,
                size: 14.sp,
                color: context.semanticColors.textSecondary,
              ),
            6.sW,
            Text(
              widget.currentBranch,
              style: TextStyle(
                color: context.semanticColors.textSecondary,
                fontSize: 13.sp,
              ),
            ),
            4.sW,
            Icon(
              Iconsax.arrow_down_1_copy,
              size: 16.sp,
              color: context.semanticColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

/// Quick stash button with dropdown for stash/pop
class _StashButton extends ConsumerStatefulWidget {
  final String projectPath;
  final bool hasChanges;
  final VoidCallback onAction;

  const _StashButton({
    required this.projectPath,
    required this.hasChanges,
    required this.onAction,
  });

  @override
  ConsumerState<_StashButton> createState() => _StashButtonState();
}

class _StashButtonState extends ConsumerState<_StashButton> {
  bool _isLoading = false;

  Future<void> _stashChanges() async {
    if (!widget.hasChanges) return;
    setState(() => _isLoading = true);
    try {
      final gitService = ref.read(gitServiceProvider);
      await gitService.stash(widget.projectPath);
      widget.onAction();
    } catch (e) {
      debugPrint('Error stashing: $e');
      if (mounted) {
        SnackbarUtils.showException(
          context,
          exception: e,
          title: 'Stash Error',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _popStash() async {
    setState(() => _isLoading = true);
    try {
      final gitService = ref.read(gitServiceProvider);
      await gitService.stashPop(widget.projectPath);
      widget.onAction();
    } catch (e) {
      debugPrint('Error popping stash: $e');
      if (mounted) {
        SnackbarUtils.showException(
          context,
          exception: e,
          title: 'Stash Error',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stashesAsync = ref.watch(stashListProvider(widget.projectPath));
    final hasStashes = stashesAsync.hasValue && stashesAsync.value!.isNotEmpty;

    return PopupMenuButton<String>(
      enabled: !_isLoading,
      tooltip: 'Stash options',
      offset: Offset(0, 35.h),
      color: context.semanticColors.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.r),
        side: BorderSide(color: context.semanticColors.border),
      ),
      onSelected: (value) {
        if (value == 'stash') _stashChanges();
        if (value == 'pop') _popStash();
        if (value == 'manage') {
          showStashSheet(context, widget.projectPath);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          value: 'stash',
          enabled: widget.hasChanges,
          child: Row(
            children: [
              SvgPicture.asset(
                'assets/svg/stash.svg',
                width: 16.sp,
                height: 16.sp,
                colorFilter: ColorFilter.mode(
                  widget.hasChanges
                      ? context.semanticColors.textPrimary
                      : context.semanticColors.textSecondary,
                  BlendMode.srcIn,
                ),
              ),
              8.sW,
              Text(
                'Stash Changes',
                style: TextStyle(
                  color: widget.hasChanges
                      ? context.semanticColors.textPrimary
                      : context.semanticColors.textSecondary,
                  fontSize: 13.sp,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'pop',
          enabled: hasStashes,
          child: Row(
            children: [
              SvgPicture.asset(
                'assets/svg/stash.svg',
                width: 16.sp,
                height: 16.sp,
                colorFilter: ColorFilter.mode(
                  hasStashes
                      ? context.semanticColors.textPrimary
                      : context.semanticColors.textSecondary,
                  BlendMode.srcIn,
                ),
              ),
              8.sW,
              Text(
                'Pop Stash${hasStashes ? ' (${stashesAsync.value!.length})' : ''}',
                style: TextStyle(
                  color: hasStashes
                      ? context.semanticColors.textPrimary
                      : context.semanticColors.textSecondary,
                  fontSize: 13.sp,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'manage',
          child: Row(
            children: [
              Icon(
                Iconsax.archive_2_copy,
                size: 16.sp,
                color: context.semanticColors.textPrimary,
              ),
              8.sW,
              Text(
                'Manage stashes…',
                style: TextStyle(
                  color: context.semanticColors.textPrimary,
                  fontSize: 13.sp,
                ),
              ),
            ],
          ),
        ),
      ],
      child: Opacity(
        opacity: !_isLoading ? 1.0 : 0.5,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
          decoration: BoxDecoration(
            color: context.semanticColors.cardBackground,
            borderRadius: BorderRadius.circular(6.r),
            border: Border.all(color: context.semanticColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isLoading)
                SizedBox(
                  width: 14.w,
                  height: 14.w,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.semanticColors.textSecondary,
                  ),
                )
              else
                SvgPicture.asset(
                  'assets/svg/stash.svg',
                  width: 14.sp,
                  height: 14.sp,
                  colorFilter: ColorFilter.mode(
                    context.semanticColors.textSecondary,
                    BlendMode.srcIn,
                  ),
                ),
              6.sW,
              Text(
                'Stash',
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 13.sp,
                ),
              ),
              if (hasStashes) ...[
                4.sW,
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                  decoration: BoxDecoration(
                    color: context.semanticColors.primary.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                  child: Text(
                    '${stashesAsync.value!.length}',
                    style: TextStyle(
                      color: context.semanticColors.primary,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Undo last commit button
class _UndoCommitButton extends ConsumerStatefulWidget {
  final String projectPath;
  final VoidCallback onAction;

  const _UndoCommitButton({required this.projectPath, required this.onAction});

  @override
  ConsumerState<_UndoCommitButton> createState() => _UndoCommitButtonState();
}

class _UndoCommitButtonState extends ConsumerState<_UndoCommitButton> {
  bool _isLoading = false;

  Future<void> _undoLastCommit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.semanticColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
        title: Text(
          'Undo Last Commit?',
          style: TextStyle(color: ctx.semanticColors.textPrimary),
        ),
        content: Text(
          'This will soft-reset the last commit. Changes will be moved back to staged.',
          style: TextStyle(color: ctx.semanticColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(color: ctx.semanticColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.orange),
            child: const Text('Undo Commit'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isLoading = true);
    try {
      final gitService = ref.read(gitServiceProvider);
      await gitService.undoLastCommit(widget.projectPath);
      widget.onAction();
    } catch (e) {
      debugPrint('Error undoing commit: $e');
      if (mounted) {
        SnackbarUtils.showException(context, exception: e, title: 'Undo Error');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Undo last commit (soft reset)',
      child: InkWell(
        onTap: _isLoading ? null : _undoLastCommit,
        borderRadius: BorderRadius.circular(6.r),
        child: Opacity(
          opacity: _isLoading ? 0.5 : 1.0,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: context.semanticColors.cardBackground,
              borderRadius: BorderRadius.circular(6.r),
              border: Border.all(color: context.semanticColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isLoading)
                  SizedBox(
                    width: 14.w,
                    height: 14.w,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.semanticColors.textSecondary,
                    ),
                  )
                else
                  SvgPicture.asset(
                    'assets/svg/rotate-left.svg',
                    width: 10.sp,
                    height: 10.sp,
                    colorFilter: ColorFilter.mode(
                      context.semanticColors.textSecondary,
                      BlendMode.srcIn,
                    ),
                  ),
                6.sW,
                Text(
                  'Undo',
                  style: TextStyle(
                    color: context.semanticColors.textSecondary,
                    fontSize: 13.sp,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
