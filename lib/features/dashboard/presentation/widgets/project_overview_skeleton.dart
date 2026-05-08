import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

/// Loading skeleton for [ProjectOverview]. Mirrors the same flex 3:2 layout
/// (title header + left column 3/5 + right column 2/5) so the swap into
/// the real screen is seamless.
class ProjectOverviewSkeleton extends StatelessWidget {
  /// Optional status text to render under the layout while we wait
  /// (e.g. "Checking project status…"). Shown muted in the title bar.
  final String? statusText;

  const ProjectOverviewSkeleton({super.key, this.statusText});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      enabled: true,
      // Subtle effect so card colors stay readable under the shimmer.
      effect: ShimmerEffect(
        baseColor: context.semanticColors.cardBackground,
        highlightColor: context.semanticColors.hoverBackground,
        duration: const Duration(milliseconds: 1400),
      ),
      child: Padding(
        padding: 32.padH + 32.padB,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            24.sH,
            _SkeletonTitleHeader(statusText: statusText),
            24.sH,
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _SkeletonLeftColumn()),
                  24.sW,
                  Expanded(flex: 2, child: _SkeletonRightColumn()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonTitleHeader extends StatelessWidget {
  final String? statusText;
  const _SkeletonTitleHeader({this.statusText});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title placeholder
              Container(
                width: 240.w,
                height: 22.h,
                decoration: BoxDecoration(
                  color: colors.cardBackground,
                  borderRadius: BorderRadius.circular(6.r),
                ),
              ),
              8.sH,
              Row(
                children: [
                  Container(
                    width: 220.w,
                    height: 14.h,
                    decoration: BoxDecoration(
                      color: colors.cardBackground,
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                  ),
                  12.sW,
                  // Branch chip
                  Container(
                    width: 92.w,
                    height: 24.h,
                    decoration: BoxDecoration(
                      color: colors.cardBackground,
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // Action buttons
        ...List.generate(
          4,
          (i) => Padding(
            padding: EdgeInsets.only(left: 8.w),
            child: Container(
              width: 88.w,
              height: 36.h,
              decoration: BoxDecoration(
                color: colors.cardBackground,
                borderRadius: BorderRadius.circular(8.r),
              ),
            ),
          ),
        ),
        if (statusText != null && statusText!.isNotEmpty) ...[
          16.sW,
          // Skeletonizer disables real text inside it; render the status
          // outside the shimmer by leaving it as a plain text widget. We
          // achieve that here by just letting the Skeletonizer fade it —
          // the muted color matches Flutter's loading-state convention.
          Text(
            statusText!,
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 12.sp,
            ),
          ),
        ],
      ],
    );
  }
}

class _SkeletonLeftColumn extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: _SkeletonChangesCard()),
        24.sH,
        SizedBox(
          height: 205.h,
          child: _SkeletonCard(
            title: 'Recent Commits',
            children: List.generate(3, (_) => _skeletonCommitRow(context)),
          ),
        ),
      ],
    );
  }

  Widget _skeletonCommitRow(BuildContext context) {
    final colors = context.semanticColors;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Row(
        children: [
          Container(
            width: 28.w,
            height: 28.w,
            decoration: BoxDecoration(
              color: colors.cardBackground,
              shape: BoxShape.circle,
            ),
          ),
          12.sW,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  height: 12.h,
                  decoration: BoxDecoration(
                    color: colors.cardBackground,
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                ),
                4.sH,
                Container(
                  width: 160.w,
                  height: 10.h,
                  decoration: BoxDecoration(
                    color: colors.cardBackground,
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SkeletonChangesCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return _SkeletonCard(
      title: 'Changes',
      children: List.generate(
        6,
        (i) => Padding(
          padding: EdgeInsets.symmetric(vertical: 6.h),
          child: Row(
            children: [
              Container(
                width: 16.w,
                height: 16.w,
                decoration: BoxDecoration(
                  color: colors.cardBackground,
                  borderRadius: BorderRadius.circular(3.r),
                ),
              ),
              12.sW,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: (140 + (i * 17) % 80).w,
                      height: 12.h,
                      decoration: BoxDecoration(
                        color: colors.cardBackground,
                        borderRadius: BorderRadius.circular(4.r),
                      ),
                    ),
                    4.sH,
                    Container(
                      width: (90 + (i * 11) % 60).w,
                      height: 10.h,
                      decoration: BoxDecoration(
                        color: colors.cardBackground,
                        borderRadius: BorderRadius.circular(4.r),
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
  }
}

class _SkeletonRightColumn extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Column(
      children: [
        // Project Details
        _SkeletonCard(
          title: 'Project Details',
          children: List.generate(
            5,
            (i) => Padding(
              padding: EdgeInsets.symmetric(vertical: 8.h),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 90.w,
                    height: 12.h,
                    decoration: BoxDecoration(
                      color: colors.cardBackground,
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                  ),
                  Container(
                    width: (60 + (i * 19) % 80).w,
                    height: 12.h,
                    decoration: BoxDecoration(
                      color: colors.cardBackground,
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        24.sH,
        Expanded(
          child: _SkeletonCard(
            title: 'Commit Activity',
            children: [
              SizedBox(
                height: 160.h,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(7, (i) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4.w),
                        child: Container(
                          width: 12.w,
                          height: ((20 + (i * 23) % 80) * 1.0).h,
                          decoration: BoxDecoration(
                            color: colors.cardBackground,
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _SkeletonCard({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: colors.cardBackground.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          16.sH,
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}
