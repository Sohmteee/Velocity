import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/pull_requests/domain/models/pull_request_model.dart';
import 'package:velocity/features/pull_requests/presentation/providers/pull_request_providers.dart';

/// Full-screen panel showing GitHub pull requests.
class PullRequestsPanel extends ConsumerWidget {
  final String projectPath;
  final String projectName;
  final VoidCallback? onBack;

  const PullRequestsPanel({
    super.key,
    required this.projectPath,
    required this.projectName,
    this.onBack,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.semanticColors;
    final prsAsync = ref.watch(pullRequestsProvider(projectPath));
    final currentFilter = ref.watch(prFilterProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
          child: Row(
            children: [
              IconButton(
                icon: Icon(
                  Iconsax.arrow_left_copy,
                  color: colors.textPrimary,
                ),
                onPressed: onBack,
                tooltip: 'Back to Overview',
              ),
              12.sW,
              Icon(Iconsax.arrow_swap_horizontal_copy, size: 22.sp, color: colors.primary),
              10.sW,
              Text(
                'Pull Requests',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              // Filter tabs
              _buildFilterTabs(context, ref, currentFilter),
              16.sW,
              IconButton(
                icon: Icon(
                  Iconsax.refresh_copy,
                  color: colors.textSecondary,
                  size: 18.sp,
                ),
                tooltip: 'Refresh',
                onPressed: () =>
                    ref.invalidate(pullRequestsProvider(projectPath)),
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

        // Body
        Expanded(
          child: prsAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: colors.primary),
            ),
            error: (e, _) => _buildErrorState(context, ref, e),
            data: (prs) => prs.isEmpty
                ? _buildEmptyState(context, currentFilter)
                : _buildPrList(context, prs),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterTabs(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) {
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
            onTap: () =>
                ref.read(prFilterProvider.notifier).state = f,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 5.h),
              decoration: BoxDecoration(
                color: isActive ? colors.cardBackground : Colors.transparent,
                borderRadius: BorderRadius.circular(6.r),
                border: isActive
                    ? Border.all(color: colors.border)
                    : null,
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

  Widget _buildErrorState(BuildContext context, WidgetRef ref, Object error) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Iconsax.warning_2_copy,
            size: 48.sp,
            color: Colors.orange.shade400,
          ),
          16.sH,
          Text(
            'Failed to load pull requests',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          8.sH,
          Text(
            error.toString().replaceAll('Exception: ', ''),
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 12.sp,
            ),
            textAlign: TextAlign.center,
          ),
          16.sH,
          TextButton.icon(
            onPressed: () =>
                ref.invalidate(pullRequestsProvider(projectPath)),
            icon: Icon(Iconsax.refresh_copy, size: 16.sp),
            label: Text('Retry', style: GoogleFonts.lexend(fontSize: 13.sp)),
            style: TextButton.styleFrom(foregroundColor: colors.primary),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, String filter) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Iconsax.arrow_swap_horizontal_copy,
            size: 64.sp,
            color: colors.textSecondary.withValues(alpha: 0.4),
          ),
          20.sH,
          Text(
            'No Pull Requests',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          8.sH,
          Text(
            filter == 'all'
                ? 'This repository has no pull requests yet.'
                : 'No $filter pull requests found.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 13.sp,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrList(BuildContext context, List<PullRequestModel> prs) {
    return ListView.separated(
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
      itemCount: prs.length,
      separatorBuilder: (_, _) => 8.sH,
      itemBuilder: (context, index) => _buildPrItem(context, prs[index]),
    );
  }

  Widget _buildPrItem(BuildContext context, PullRequestModel pr) {
    final colors = context.semanticColors;

    final (stateColor, stateIcon) = switch (pr.state) {
      PrState.open => pr.draft
          ? (Colors.grey.shade500, Iconsax.arrow_swap_horizontal_copy)
          : (Colors.green.shade400, Iconsax.arrow_swap_horizontal_copy),
      PrState.merged => (Colors.purple.shade400, Iconsax.arrow_swap_horizontal_copy),
      PrState.closed => (Colors.red.shade400, Iconsax.close_circle_copy),
    };

    return InkWell(
      onTap: () => _openUrl(pr.htmlUrl),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: pr.title,
                                    style: GoogleFonts.lexend(
                                      color: colors.textPrimary,
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' #${pr.number}',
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
                          // State badge
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 3.h,
                            ),
                            decoration: BoxDecoration(
                              color: stateColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(
                                color: stateColor.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              pr.stateLabel,
                              style: GoogleFonts.lexend(
                                color: stateColor,
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      8.sH,
                      // Branch info
                      Row(
                        children: [
                          Icon(
                            Iconsax.hierarchy,
                            size: 12.sp,
                            color: colors.textSecondary,
                          ),
                          4.sW,
                          Flexible(
                            child: Text(
                              '${pr.headBranch} → ${pr.baseBranch}',
                              style: GoogleFonts.sourceCodePro(
                                color: colors.textSecondary,
                                fontSize: 11.sp,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      8.sH,
                      // Meta row
                      Row(
                        children: [
                          // Author
                          CircleAvatar(
                            radius: 8.r,
                            foregroundImage: NetworkImage(pr.author.avatarUrl),
                            onForegroundImageError: (_, _) {},
                            backgroundColor: colors.hoverBackground,
                            child: Text(
                              pr.author.login.isNotEmpty
                                  ? pr.author.login[0].toUpperCase()
                                  : '?',
                              style: TextStyle(fontSize: 8.sp),
                            ),
                          ),
                          4.sW,
                          Text(
                            pr.author.login,
                            style: GoogleFonts.lexend(
                              color: colors.textSecondary,
                              fontSize: 11.sp,
                            ),
                          ),
                          12.sW,
                          // Time
                          Icon(
                            Iconsax.clock,
                            size: 12.sp,
                            color: colors.textSecondary,
                          ),
                          4.sW,
                          Text(
                            timeago.format(pr.updatedAt ?? pr.createdAt),
                            style: GoogleFonts.lexend(
                              color: colors.textSecondary,
                              fontSize: 11.sp,
                            ),
                          ),
                          if (pr.comments > 0) ...[
                            12.sW,
                            Icon(
                              Iconsax.message,
                              size: 12.sp,
                              color: colors.textSecondary,
                            ),
                            4.sW,
                            Text(
                              '${pr.comments}',
                              style: GoogleFonts.lexend(
                                color: colors.textSecondary,
                                fontSize: 11.sp,
                              ),
                            ),
                          ],
                          // Reviewers
                          if (pr.reviewers.isNotEmpty) ...[
                            12.sW,
                            Icon(
                              Iconsax.people,
                              size: 12.sp,
                              color: colors.textSecondary,
                            ),
                            4.sW,
                            Text(
                              pr.reviewers.map((r) => r.login).join(', '),
                              style: GoogleFonts.lexend(
                                color: colors.textSecondary,
                                fontSize: 11.sp,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                      // Labels
                      if (pr.labels.isNotEmpty) ...[
                        8.sH,
                        Wrap(
                          spacing: 6.w,
                          runSpacing: 4.h,
                          children: pr.labels
                              .map((l) => _buildLabel(context, l))
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                8.sW,
                Icon(
                  Iconsax.export_3,
                  size: 14.sp,
                  color: colors.textSecondary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(BuildContext context, PrLabel label) {
    // Parse hex color from GitHub label
    final colorInt = int.tryParse(label.color, radix: 16) ?? 0x888888;
    final color = Color(0xFF000000 | colorInt);
    // Use white or black text depending on luminance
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

  Future<void> _openUrl(String url) async {
    if (url.isEmpty) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }
}
