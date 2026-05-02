import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/ci_cd/domain/models/workflow_run.dart';
import 'package:velocity/features/ci_cd/presentation/providers/ci_cd_providers.dart';

/// Full-screen CI/CD status panel showing GitHub Actions workflow runs.
class CiCdPanel extends ConsumerWidget {
  final String projectPath;
  final String projectName;
  final VoidCallback? onBack;

  const CiCdPanel({
    super.key,
    required this.projectPath,
    required this.projectName,
    this.onBack,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.semanticColors;
    final runsAsync = ref.watch(workflowRunsProvider(projectPath));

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
              Icon(Iconsax.status_copy, size: 22.sp, color: colors.primary),
              10.sW,
              Text(
                'CI/CD Status',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: Icon(
                  Iconsax.refresh_copy,
                  color: colors.textSecondary,
                  size: 18.sp,
                ),
                tooltip: 'Refresh',
                onPressed: () =>
                    ref.invalidate(workflowRunsProvider(projectPath)),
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
          child: runsAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: colors.primary),
            ),
            error: (e, _) => _buildErrorState(context, ref, e),
            data: (runs) => runs.isEmpty
                ? _buildEmptyState(context)
                : _buildRunsList(context, runs),
          ),
        ),
      ],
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
            'Failed to load workflow runs',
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
                ref.invalidate(workflowRunsProvider(projectPath)),
            icon: Icon(Iconsax.refresh_copy, size: 16.sp),
            label: Text('Retry', style: GoogleFonts.lexend(fontSize: 13.sp)),
            style: TextButton.styleFrom(foregroundColor: colors.primary),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Iconsax.status_copy,
            size: 64.sp,
            color: colors.textSecondary.withValues(alpha: 0.4),
          ),
          20.sH,
          Text(
            'No Workflow Runs',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          8.sH,
          Text(
            'No GitHub Actions workflows have been run for this\nrepository, or the repository has no remote configured.',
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

  Widget _buildRunsList(BuildContext context, List<WorkflowRun> runs) {
    // Group runs by workflow name
    final grouped = <String, List<WorkflowRun>>{};
    for (final run in runs) {
      grouped.putIfAbsent(run.name, () => []).add(run);
    }

    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
      children: [
        // Summary bar
        _buildSummaryBar(context, runs),
        20.sH,

        // Grouped workflow sections
        for (final entry in grouped.entries) ...[
          _buildWorkflowSection(context, entry.key, entry.value),
          16.sH,
        ],
      ],
    );
  }

  Widget _buildSummaryBar(BuildContext context, List<WorkflowRun> runs) {
    final colors = context.semanticColors;
    final passed = runs.where((r) => r.conclusion == RunConclusion.success).length;
    final failed = runs.where((r) => r.conclusion == RunConclusion.failure).length;
    final inProgress = runs.where((r) => r.status == RunStatus.inProgress).length;
    final other = runs.length - passed - failed - inProgress;

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          _buildSummaryItem(context, '$passed', 'Passed', Colors.green.shade400),
          24.sW,
          _buildSummaryItem(context, '$failed', 'Failed', Colors.red.shade400),
          24.sW,
          _buildSummaryItem(
              context, '$inProgress', 'Running', Colors.orange.shade400),
          if (other > 0) ...[
            24.sW,
            _buildSummaryItem(
                context, '$other', 'Other', colors.textSecondary),
          ],
          const Spacer(),
          Text(
            '${runs.length} runs total',
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 12.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(
    BuildContext context,
    String count,
    String label,
    Color color,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10.w,
          height: 10.w,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        8.sW,
        Text(
          count,
          style: GoogleFonts.lexend(
            color: context.semanticColors.textPrimary,
            fontSize: 16.sp,
            fontWeight: FontWeight.w700,
          ),
        ),
        4.sW,
        Text(
          label,
          style: GoogleFonts.lexend(
            color: context.semanticColors.textSecondary,
            fontSize: 12.sp,
          ),
        ),
      ],
    );
  }

  Widget _buildWorkflowSection(
    BuildContext context,
    String workflowName,
    List<WorkflowRun> runs,
  ) {
    final colors = context.semanticColors;
    final latestRun = runs.first;

    return Container(
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Workflow header
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            child: Row(
              children: [
                _buildStatusIcon(latestRun),
                10.sW,
                Expanded(
                  child: Text(
                    workflowName,
                    style: GoogleFonts.lexend(
                      color: colors.textPrimary,
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: _statusColor(latestRun).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Text(
                    latestRun.statusLabel,
                    style: GoogleFonts.lexend(
                      color: _statusColor(latestRun),
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.border),

          // Run items
          ...runs.take(5).map((run) => _buildRunItem(context, run)),
        ],
      ),
    );
  }

  Widget _buildRunItem(BuildContext context, WorkflowRun run) {
    final colors = context.semanticColors;

    return InkWell(
      onTap: () => _openUrl(run.htmlUrl),
      borderRadius: BorderRadius.circular(4.r),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
        child: Row(
          children: [
            _buildStatusIcon(run, size: 14.sp),
            12.sW,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    run.headCommitMessage?.split('\n').first ?? 'Run #${run.runNumber}',
                    style: GoogleFonts.lexend(
                      color: colors.textPrimary,
                      fontSize: 12.sp,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  4.sH,
                  Row(
                    children: [
                      Icon(
                        Iconsax.hierarchy,
                        size: 11.sp,
                        color: colors.textSecondary,
                      ),
                      4.sW,
                      Text(
                        run.headBranch,
                        style: GoogleFonts.sourceCodePro(
                          color: colors.textSecondary,
                          fontSize: 11.sp,
                        ),
                      ),
                      if (run.shortSha.isNotEmpty) ...[
                        10.sW,
                        Icon(
                          Iconsax.code_1,
                          size: 11.sp,
                          color: colors.textSecondary,
                        ),
                        4.sW,
                        Text(
                          run.shortSha,
                          style: GoogleFonts.sourceCodePro(
                            color: colors.textSecondary,
                            fontSize: 11.sp,
                          ),
                        ),
                      ],
                      10.sW,
                      Text(
                        run.event,
                        style: GoogleFonts.lexend(
                          color: colors.textSecondary,
                          fontSize: 11.sp,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Text(
              timeago.format(run.createdAt),
              style: GoogleFonts.lexend(
                color: colors.textSecondary,
                fontSize: 11.sp,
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
      ),
    );
  }

  Widget _buildStatusIcon(WorkflowRun run, {double? size}) {
    final s = size ?? 18.sp;
    final color = _statusColor(run);

    if (run.status == RunStatus.inProgress) {
      return SizedBox(
        width: s,
        height: s,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      );
    }

    final icon = switch (run.conclusion) {
      RunConclusion.success => Iconsax.tick_circle_copy,
      RunConclusion.failure => Iconsax.close_circle_copy,
      RunConclusion.cancelled => Iconsax.minus_cirlce_copy,
      RunConclusion.skipped => Iconsax.forward_copy,
      _ => run.status == RunStatus.queued
          ? Iconsax.clock_copy
          : Iconsax.info_circle_copy,
    };

    return Icon(icon, size: s, color: color);
  }

  Color _statusColor(WorkflowRun run) {
    if (run.status == RunStatus.inProgress) return Colors.orange.shade400;
    if (run.status == RunStatus.queued) return Colors.blue.shade300;

    return switch (run.conclusion) {
      RunConclusion.success => Colors.green.shade400,
      RunConclusion.failure => Colors.red.shade400,
      RunConclusion.cancelled => Colors.grey.shade500,
      RunConclusion.skipped => Colors.grey.shade400,
      RunConclusion.timedOut => Colors.orange.shade400,
      _ => Colors.grey.shade500,
    };
  }

  Future<void> _openUrl(String url) async {
    if (url.isEmpty) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }
}
