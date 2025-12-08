import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/number_formatter.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';

enum ActivityMode { weekly, monthly, yearly }

class ProjectOverview extends ConsumerStatefulWidget {
  final Project project;
  final int? refreshTrigger;
  final VoidCallback? onAddTab;
  final VoidCallback? onPush;
  final bool isAutoCommitting;
  final String? loadingText;
  final VoidCallback? onCancelAutoCommit;

  const ProjectOverview({
    super.key,
    required this.project,
    this.refreshTrigger,
    this.onAddTab,
    this.onPush,
    this.isAutoCommitting = false,
    this.loadingText,
    this.onCancelAutoCommit,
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
                                      child: _buildStatusList(
                                        staged,
                                        diffStatsAsync.value ?? {},
                                      ),
                                    ),
                                  ),
                                if (hasStaged && hasUnstaged) 16.sH,
                                if (hasUnstaged || isClean)
                                  Expanded(
                                    child: _buildCard(
                                      title:
                                          'Changes (${unstaged.length.formatted})',
                                      headerAction: Row(
                                        children: [
                                          // Actions...
                                        ],
                                      ),
                                      child: isClean
                                          ? _buildCleanState()
                                          : _buildStatusList(
                                              unstaged,
                                              diffStatsAsync.value ?? {},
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
    bool hasChanges,
  ) {
    final isPushDisabled = !hasChanges && aheadCount == 0;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Project Overview: ${widget.project.name}',
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 24.sp,
                fontWeight: FontWeight.bold,
              ),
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
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: context.semanticColors.hoverBackground,
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                  child: Text(
                    currentBranch,
                    style: TextStyle(
                      color: context.semanticColors.textSecondary,
                      fontSize: 13.sp,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        Row(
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
              16.sW,
            ],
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
      final firstThree = validParts.take(3).join(separator);
      final lastTwo = validParts.skip(validParts.length - 2).join(separator);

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
              if (headerAction != null) headerAction,
            ],
          ),
          16.sH,
          Flexible(child: child),
        ],
      ),
    );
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
    Map<String, dynamic> diffStats,
  ) {
    return ListView.builder(
      shrinkWrap: true,
      itemCount: statusList.length,
      itemBuilder: (context, index) {
        final item = statusList[index];
        final status = item.substring(0, 2).trim();
        final fullPath = item.substring(3);
        final fileName = fullPath.split('/').last;
        final directory = fullPath.contains('/')
            ? fullPath.substring(0, fullPath.lastIndexOf('/'))
            : '';

        // Get stats for this file
        final stats = diffStats[fullPath] ?? '';

        String iconPath = 'assets/svg/file-edit.svg';
        Color iconColor = Colors.amber;

        if (status.contains('?')) {
          iconPath = 'assets/svg/add-document.svg';
          iconColor = Colors.green;
        } else if (status.contains('D')) {
          iconPath = 'assets/svg/trash.svg';
          iconColor = Colors.red;
        }

        return Padding(
          padding: EdgeInsets.symmetric(vertical: 6.h),
          child: Row(
            children: [
              SvgPicture.asset(
                iconPath,
                width: 16.w,
                height: 16.w,
                colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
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
                            fileName,
                            style: TextStyle(
                              color: context.semanticColors.textPrimary,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w600,
                              decoration: status.contains('D')
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (stats.isNotEmpty) ...[
                          8.sW,
                          RichText(
                            text: TextSpan(
                              style: TextStyle(
                                fontSize: 11.sp,
                                fontFamily: 'monospace',
                              ),
                              children: [
                                TextSpan(
                                  text: stats.split(' ')[0],
                                  style: const TextStyle(color: Colors.green),
                                ),
                                const TextSpan(text: '  '),
                                TextSpan(
                                  text: stats.split(' ')[1],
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
                          status.contains('?')
                              ? 'New File'
                              : status.contains('D')
                              ? 'Deleted'
                              : 'Modified',
                          style: TextStyle(
                            color: context.semanticColors.textSecondary,
                            fontSize: 12.sp,
                          ),
                        ),
                        if (directory.isNotEmpty) ...[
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
                              fullPath,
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
              // Hover actions (Review/Discard) could go here
            ],
          ),
        );
      },
    );
  }

  Widget _buildCommitItem(Map<String, String> commit, {String? repoOwner}) {
    final message = commit['message'] ?? '';
    final subject = message.split('\n').first;
    final author = commit['author'] ?? 'Unknown';
    // Extract username from commit email
    final extractedUsername = commit['username'] ?? author;

    // Determine which username to use for the avatar:
    // - If repo owner is set and author name matches it (case insensitive), use repo owner
    // - Otherwise, use the extracted username from the commit email
    String avatarUsername = extractedUsername;
    if (repoOwner != null &&
        author.toLowerCase().contains(repoOwner.toLowerCase())) {
      avatarUsername = repoOwner;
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
                fontFamily: 'monospace',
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
                          fontFamily: 'monospace',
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
