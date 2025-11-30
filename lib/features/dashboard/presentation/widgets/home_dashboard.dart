import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:gitpilot/core/app_colors.dart';
import 'package:gitpilot/core/utils/responsive.dart';
import 'package:gitpilot/features/dashboard/domain/models/project_model.dart';
import 'package:google_fonts/google_fonts.dart';

class HomeDashboard extends StatelessWidget {
  final List<Project> recentProjects;
  final Function(Project) onProjectSelected;
  final VoidCallback onNewProject;

  const HomeDashboard({
    super.key,
    required this.recentProjects,
    required this.onProjectSelected,
    required this.onNewProject,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(40.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildWelcomeSection(),
          48.sH,
          _buildActionCards(),
          48.sH,
          _buildRecentWorkSection(),
        ],
      ),
    );
  }

  Widget _buildWelcomeSection() {
    return Column(
      children: [
        Text(
          'Welcome to GitPilot',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 32.sp,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.5,
          ),
        ),
        16.sH,
        Text(
          'Your automated git co-pilot. Get started by adding your first project repository. Zero setup required.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 15.sp,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildActionCards() {
    return Row(
      children: [
        Expanded(
          child: _buildActionCard(
            isDashed: true,
            iconPath: 'assets/svg/file-upload.svg',
            title: 'Drag & drop a folder or browse files',
            subtitle: 'Add an existing project from your computer.',
            buttonText: 'Browse Files',
            buttonIconPath: 'assets/svg/folder-open.svg',
            onPressed: onNewProject,
            isPrimary: true,
          ),
        ),
        24.sW,
        Expanded(
          child: _buildActionCard(
            isDashed: false,
            iconPath: 'assets/svg/github.svg',
            title: 'Clone a GitHub repository',
            subtitle: 'Work on a project from your GitHub account.',
            buttonText: 'Connect with GitHub',
            buttonIconPath: 'assets/svg/link.svg',
            onPressed: () {}, // TODO: Implement GitHub clone
            isPrimary: false,
          ),
        ),
      ],
    );
  }

  Widget _buildActionCard({
    required bool isDashed,
    required String iconPath,
    required String title,
    required String subtitle,
    required String buttonText,
    required String buttonIconPath,
    required VoidCallback onPressed,
    required bool isPrimary,
  }) {
    return Container(
      height: 340.h,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12.r),
        border: isDashed ? null : Border.all(color: AppColors.border),
      ),
      child: CustomPaint(
        painter: isDashed
            ? _DashedBorderPainter(
                color: AppColors.borderDashed,
                strokeWidth: 2,
                gap: 8,
              )
            : null,
        child: Padding(
          padding: EdgeInsets.all(32.w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 64.w,
                height: 64.w,
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: isPrimary
                      ? AppColors.primaryWithOpacity
                      : Colors.white.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
                child: SvgPicture.asset(
                  iconPath,
                  colorFilter: ColorFilter.mode(
                    isPrimary ? AppColors.primary : AppColors.iconPrimary,
                    BlendMode.srcIn,
                  ),
                ),
              ),
              16.sH,
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              8.sH,
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13.sp,
                ),
              ),
              24.sH,
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton.icon(
                  onPressed: onPressed,
                  icon: SvgPicture.asset(
                    buttonIconPath,
                    width: 20.sp,
                    height: 20.sp,
                    colorFilter: ColorFilter.mode(
                      isPrimary ? Colors.white : AppColors.iconDark,
                      BlendMode.srcIn,
                    ),
                  ),
                  label: Text(buttonText, overflow: TextOverflow.ellipsis),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isPrimary
                        ? AppColors.primary
                        : Colors.white,
                    foregroundColor: isPrimary
                        ? Colors.white
                        : AppColors.textDark,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    textStyle: GoogleFonts.lexend(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentWorkSection() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Work',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextButton(
              onPressed: () {},
              child: Text(
                'View All',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        16.sH,
        if (recentProjects.isEmpty)
          Container(
            padding: EdgeInsets.all(32.w),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: Text(
              'No recent projects found',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 16.sp),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: recentProjects.length,
            separatorBuilder: (context, index) => 12.sH,
            itemBuilder: (context, index) {
              return _buildRecentProjectItem(recentProjects[index]);
            },
          ),
      ],
    );
  }

  Widget _buildRecentProjectItem(Project project) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onProjectSelected(project),
        borderRadius: BorderRadius.circular(12.r),
        hoverColor: AppColors.hoverBackground,
        child: Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: Colors.transparent),
          ),
          child: Row(
            children: [
              Container(
                width: 48.w,
                height: 48.w,
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: AppColors.primaryWithOpacity,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: SvgPicture.asset(
                  'assets/svg/folder-open.svg',
                  colorFilter: const ColorFilter.mode(
                    AppColors.primary,
                    BlendMode.srcIn,
                  ),
                ),
              ),
              16.sW,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    4.sH,
                    Text(
                      project.path,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.sp,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Text(
                'Last commit: 2 hours ago', // Placeholder
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14.sp,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;

  _DashedBorderPainter({
    required this.color,
    this.strokeWidth = 1.0,
    this.gap = 5.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final Path path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height),
          Radius.circular(12.r),
        ),
      );

    final Path dashedPath = Path();
    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        dashedPath.addPath(
          metric.extractPath(distance, distance + gap),
          Offset.zero,
        );
        distance += gap * 2;
      }
    }

    canvas.drawPath(dashedPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
