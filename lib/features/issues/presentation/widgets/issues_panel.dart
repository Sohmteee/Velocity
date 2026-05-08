import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/issues/domain/models/issue_model.dart';
import 'package:velocity/features/issues/presentation/providers/issue_providers.dart';
import 'package:velocity/features/pull_requests/domain/models/pull_request_model.dart'
    show PrLabel;

/// Full-screen panel showing GitHub issues for [projectPath]. Mirrors the
/// PRs panel layout (header + filter tabs + tile list) but drops PR-only
/// fields. Issues are read-only here — click "Open on GitHub" to comment
/// or close them on github.com.
class IssuesPanel extends ConsumerWidget {
  final String projectPath;
  final String projectName;
  final VoidCallback? onBack;

  const IssuesPanel({
    super.key,
    required this.projectPath,
    required this.projectName,
    this.onBack,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.semanticColors;
    final issuesAsync = ref.watch(issuesProvider(projectPath));
    final currentFilter = ref.watch(issueFilterProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
          child: Row(
            children: [
              IconButton(
                icon: Icon(Iconsax.arrow_left_copy, color: colors.textPrimary),
                onPressed: onBack,
                tooltip: 'Back to Overview',
              ),
              12.sW,
              Icon(Iconsax.message_question_copy,
                  size: 22.sp, color: colors.primary),
              10.sW,
              Text(
                'Issues',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              _FilterTabs(current: currentFilter),
              16.sW,
              IconButton(
                icon: Icon(Iconsax.refresh_copy,
                    color: colors.textSecondary, size: 18.sp),
                tooltip: 'Refresh',
                onPressed: () =>
                    ref.invalidate(issuesProvider(projectPath)),
              ),
              12.sW,
              Text(
                projectName,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 14.sp,
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: colors.border),
        Expanded(
          child: issuesAsync.when(
            loading: () =>
                Center(child: CircularProgressIndicator(color: colors.primary)),
            error: (e, _) => _ErrorState(
              error: e,
              onRetry: () => ref.invalidate(issuesProvider(projectPath)),
            ),
            data: (issues) => issues.isEmpty
                ? _EmptyState(filter: currentFilter)
                : _IssueList(issues: issues),
          ),
        ),
      ],
    );
  }
}

class _FilterTabs extends ConsumerWidget {
  final String current;
  const _FilterTabs({required this.current});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.semanticColors;
    const filters = ['open', 'closed', 'all'];

    return Container(
      decoration: BoxDecoration(
        color: colors.hoverBackground,
        borderRadius: BorderRadius.circular(8.r),
      ),
      padding: EdgeInsets.all(3.r),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: filters.map((f) {
          final isActive = f == current;
          return GestureDetector(
            onTap: () => ref.read(issueFilterProvider.notifier).state = f,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 5.h),
              decoration: BoxDecoration(
                color: isActive ? colors.cardBackground : Colors.transparent,
                borderRadius: BorderRadius.circular(6.r),
                border: isActive ? Border.all(color: colors.border) : null,
              ),
              child: Text(
                f[0].toUpperCase() + f.substring(1),
                style: GoogleFonts.lexend(
                  color: isActive ? colors.textPrimary : colors.textSecondary,
                  fontSize: 12.sp,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _IssueList extends StatelessWidget {
  final List<IssueModel> issues;
  const _IssueList({required this.issues});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
      itemCount: issues.length,
      separatorBuilder: (_, _) => 8.sH,
      itemBuilder: (_, i) => _IssueTile(issue: issues[i]),
    );
  }
}

class _IssueTile extends StatelessWidget {
  final IssueModel issue;
  const _IssueTile({required this.issue});

  Future<void> _openOnGitHub() async {
    if (issue.htmlUrl.isEmpty) return;
    final uri = Uri.parse(issue.htmlUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final (stateColor, stateIcon) = switch (issue.state) {
      IssueState.open => (Colors.green.shade400, Iconsax.record_circle_copy),
      IssueState.closed => (Colors.purple.shade400, Iconsax.tick_circle_copy),
    };

    return InkWell(
      onTap: _openOnGitHub,
      borderRadius: BorderRadius.circular(10.r),
      child: Container(
        padding: EdgeInsets.all(14.r),
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(stateIcon, size: 18.sp, color: stateColor),
                10.sW,
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: issue.title,
                          style: GoogleFonts.lexend(
                            color: colors.textPrimary,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextSpan(
                          text: ' #${issue.number}',
                          style: GoogleFonts.lexend(
                            color: colors.textSecondary,
                            fontSize: 13.sp,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                8.sW,
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: stateColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: stateColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    issue.stateLabel,
                    style: GoogleFonts.lexend(
                      color: stateColor,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                8.sW,
                Icon(Iconsax.export_3,
                    size: 14.sp, color: colors.textSecondary),
              ],
            ),
            8.sH,
            // Meta row: author + time + comments + assignees
            Row(
              children: [
                CircleAvatar(
                  radius: 8.r,
                  foregroundImage: NetworkImage(issue.author.avatarUrl),
                  onForegroundImageError: (_, _) {},
                  backgroundColor: colors.hoverBackground,
                  child: Text(
                    issue.author.login.isNotEmpty
                        ? issue.author.login[0].toUpperCase()
                        : '?',
                    style: TextStyle(fontSize: 8.sp),
                  ),
                ),
                4.sW,
                Text(
                  issue.author.login,
                  style: GoogleFonts.lexend(
                    color: colors.textSecondary,
                    fontSize: 11.sp,
                  ),
                ),
                12.sW,
                Icon(Iconsax.clock, size: 12.sp, color: colors.textSecondary),
                4.sW,
                Text(
                  timeago.format(issue.updatedAt ?? issue.createdAt),
                  style: GoogleFonts.lexend(
                    color: colors.textSecondary,
                    fontSize: 11.sp,
                  ),
                ),
                if (issue.comments > 0) ...[
                  12.sW,
                  Icon(Iconsax.message,
                      size: 12.sp, color: colors.textSecondary),
                  4.sW,
                  Text(
                    '${issue.comments}',
                    style: GoogleFonts.lexend(
                      color: colors.textSecondary,
                      fontSize: 11.sp,
                    ),
                  ),
                ],
                if (issue.assignees.isNotEmpty) ...[
                  12.sW,
                  Icon(Iconsax.people,
                      size: 12.sp, color: colors.textSecondary),
                  4.sW,
                  Flexible(
                    child: Text(
                      issue.assignees.map((a) => a.login).join(', '),
                      style: GoogleFonts.lexend(
                        color: colors.textSecondary,
                        fontSize: 11.sp,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
            if (issue.labels.isNotEmpty) ...[
              8.sH,
              Wrap(
                spacing: 6.w,
                runSpacing: 4.h,
                children: issue.labels.map((l) => _Label(label: l)).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final PrLabel label;
  const _Label({required this.label});

  @override
  Widget build(BuildContext context) {
    final colorInt = int.tryParse(label.color, radix: 16) ?? 0x888888;
    final color = Color(0xFF000000 | colorInt);
    final textColor =
        color.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Text(
        label.name,
        style: GoogleFonts.lexend(
          color: textColor,
          fontSize: 10.sp,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String filter;
  const _EmptyState({required this.filter});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Iconsax.message_question_copy,
              size: 36.sp, color: colors.textSecondary.withOpacity(0.5)),
          12.sH,
          Text(
            switch (filter) {
              'open' => 'No open issues',
              'closed' => 'No closed issues',
              _ => 'No issues',
            },
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 15.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          6.sH,
          Text(
            'New issues you open on GitHub will show up here.',
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 12.sp,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const _ErrorState({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Iconsax.warning_2_copy,
              size: 28.sp, color: Colors.red.shade300),
          12.sH,
          Text(
            'Couldn\'t load issues',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          6.sH,
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 32.w),
            child: Text(
              error.toString().replaceAll('Exception: ', ''),
              textAlign: TextAlign.center,
              style: GoogleFonts.lexend(
                color: colors.textSecondary,
                fontSize: 11.sp,
              ),
            ),
          ),
          12.sH,
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
