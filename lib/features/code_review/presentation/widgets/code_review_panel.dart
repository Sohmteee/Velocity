import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/code_review/domain/models/review_models.dart';
import 'package:velocity/features/code_review/presentation/providers/code_review_providers.dart';

/// Full-screen AI code review panel.
class CodeReviewPanel extends ConsumerWidget {
  final String projectPath;
  final String projectName;
  final VoidCallback? onBack;

  const CodeReviewPanel({
    super.key,
    required this.projectPath,
    required this.projectName,
    this.onBack,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.semanticColors;
    final result = ref.watch(codeReviewResultProvider(projectPath));
    final isLoading = ref.watch(codeReviewLoadingProvider(projectPath));
    final statusText = ref.watch(codeReviewStatusProvider(projectPath));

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
              Icon(Iconsax.code_circle_copy, size: 22.sp, color: colors.primary),
              10.sW,
              Text(
                'AI Code Review',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              if (!isLoading)
                TextButton.icon(
                  onPressed: () => _runReview(ref, context),
                  icon: Icon(Iconsax.refresh_copy, size: 16.sp),
                  label: Text(
                    result != null ? 'Re-run Review' : 'Run Review',
                    style: GoogleFonts.lexend(fontSize: 13.sp),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: colors.primary,
                  ),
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
          child: isLoading
              ? _buildLoadingState(context, statusText)
              : result == null
                  ? _buildEmptyState(context, ref)
                  : _buildReviewResults(context, result),
        ),
      ],
    );
  }

  Future<void> _runReview(WidgetRef ref, BuildContext context) async {
    try {
      await performCodeReview(ref, projectPath);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  Widget _buildLoadingState(BuildContext context, String statusText) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 40.sp,
            height: 40.sp,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: colors.primary,
            ),
          ),
          20.sH,
          Text(
            statusText.isNotEmpty ? statusText : 'Analyzing code...',
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 14.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, WidgetRef ref) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Iconsax.code_circle_copy,
            size: 64.sp,
            color: colors.textSecondary.withValues(alpha: 0.4),
          ),
          20.sH,
          Text(
            'AI-Powered Code Review',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          8.sH,
          Text(
            'Analyze your uncommitted changes for bugs,\nsecurity issues, and improvements.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 13.sp,
              height: 1.5,
            ),
          ),
          24.sH,
          ElevatedButton.icon(
            onPressed: () => _runReview(ref, context),
            icon: Icon(Iconsax.magic_star_copy, size: 18.sp),
            label: Text(
              'Start Review',
              style: GoogleFonts.lexend(fontSize: 14.sp),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewResults(BuildContext context, CodeReviewResult result) {
    final colors = context.semanticColors;

    return ListView(
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
      children: [
        // Summary card
        _buildSummaryCard(context, result),
        16.sH,

        // Severity breakdown
        _buildSeverityBar(context, result),
        20.sH,

        // Items header
        Row(
          children: [
            Text(
              'Findings',
              style: GoogleFonts.lexend(
                color: colors.textPrimary,
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            8.sW,
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
              decoration: BoxDecoration(
                color: colors.hoverBackground,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Text(
                '${result.items.length}',
                style: GoogleFonts.lexend(
                  color: colors.textSecondary,
                  fontSize: 12.sp,
                ),
              ),
            ),
          ],
        ),
        12.sH,

        // Review items
        if (result.items.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 24.h),
            child: Center(
              child: Text(
                'No specific findings.',
                style: GoogleFonts.lexend(
                  color: colors.textSecondary,
                  fontSize: 13.sp,
                ),
              ),
            ),
          )
        else
          ...result.items.map((item) => Padding(
                padding: EdgeInsets.only(bottom: 8.h),
                child: _buildReviewItem(context, item),
              )),
      ],
    );
  }

  Widget _buildSummaryCard(BuildContext context, CodeReviewResult result) {
    final colors = context.semanticColors;

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Iconsax.document_text_copy, size: 18.sp, color: colors.primary),
              8.sW,
              Text(
                'Summary',
                style: GoogleFonts.lexend(
                  color: colors.textPrimary,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                _formatTimestamp(result.timestamp),
                style: GoogleFonts.lexend(
                  color: colors.textSecondary,
                  fontSize: 11.sp,
                ),
              ),
            ],
          ),
          10.sH,
          Text(
            result.summary,
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 13.sp,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSeverityBar(BuildContext context, CodeReviewResult result) {
    final total = result.items.length;
    if (total == 0) return const SizedBox.shrink();

    return Row(
      children: [
        if (result.criticalCount > 0)
          _buildSeverityChip(
            context,
            label: '${result.criticalCount} Critical',
            color: Colors.red.shade400,
            icon: Iconsax.danger_copy,
          ),
        if (result.warningCount > 0) ...[
          if (result.criticalCount > 0) 8.sW,
          _buildSeverityChip(
            context,
            label: '${result.warningCount} Warning',
            color: Colors.orange.shade400,
            icon: Iconsax.warning_2_copy,
          ),
        ],
        if (result.suggestionCount > 0) ...[
          if (result.criticalCount > 0 || result.warningCount > 0) 8.sW,
          _buildSeverityChip(
            context,
            label: '${result.suggestionCount} Suggestion',
            color: Colors.blue.shade400,
            icon: Iconsax.info_circle_copy,
          ),
        ],
        if (result.praiseCount > 0) ...[
          if (result.criticalCount > 0 ||
              result.warningCount > 0 ||
              result.suggestionCount > 0)
            8.sW,
          _buildSeverityChip(
            context,
            label: '${result.praiseCount} Good',
            color: Colors.green.shade400,
            icon: Iconsax.tick_circle_copy,
          ),
        ],
      ],
    );
  }

  Widget _buildSeverityChip(
    BuildContext context, {
    required String label,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14.sp, color: color),
          6.sW,
          Text(
            label,
            style: GoogleFonts.lexend(
              color: color,
              fontSize: 12.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewItem(BuildContext context, ReviewItem item) {
    final colors = context.semanticColors;

    final (color, icon, bgColor) = switch (item.severity) {
      ReviewSeverity.critical => (
          Colors.red.shade400,
          Iconsax.danger_copy,
          Colors.red.shade400.withValues(alpha: 0.08),
        ),
      ReviewSeverity.warning => (
          Colors.orange.shade400,
          Iconsax.warning_2_copy,
          Colors.orange.shade400.withValues(alpha: 0.08),
        ),
      ReviewSeverity.suggestion => (
          Colors.blue.shade400,
          Iconsax.info_circle_copy,
          Colors.blue.shade400.withValues(alpha: 0.08),
        ),
      ReviewSeverity.praise => (
          Colors.green.shade400,
          Iconsax.tick_circle_copy,
          Colors.green.shade400.withValues(alpha: 0.08),
        ),
    };

    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 16.sp, color: color),
              8.sW,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: GoogleFonts.lexend(
                              color: colors.textPrimary,
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6.w,
                            vertical: 2.h,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                          child: Text(
                            item.severityLabel,
                            style: GoogleFonts.lexend(
                              color: color,
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (item.file.isNotEmpty) ...[
                      4.sH,
                      Row(
                        children: [
                          Icon(
                            Iconsax.document_code,
                            size: 12.sp,
                            color: colors.textSecondary,
                          ),
                          4.sW,
                          Flexible(
                            child: Text(
                              item.lineStart != null
                                  ? '${item.file}:${item.lineStart}'
                                  : item.file,
                              style: GoogleFonts.sourceCodePro(
                                color: colors.textSecondary,
                                fontSize: 11.sp,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (item.message.isNotEmpty) ...[
                      8.sH,
                      Text(
                        item.message,
                        style: GoogleFonts.lexend(
                          color: colors.textPrimary,
                          fontSize: 12.sp,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(DateTime ts) {
    final now = DateTime.now();
    final diff = now.difference(ts);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${ts.day}/${ts.month}/${ts.year}';
  }
}
