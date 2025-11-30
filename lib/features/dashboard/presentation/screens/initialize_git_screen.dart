import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:gitpilot/core/theme/semantic_theme_colors.dart';
import 'package:gitpilot/core/utils/responsive.dart';

class InitializeGitScreen extends StatelessWidget {
  final String projectPath;
  final VoidCallback onInitialize;

  const InitializeGitScreen({
    super.key,
    required this.projectPath,
    required this.onInitialize,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Main Content
        Expanded(
          child: Center(
            child: Container(
              width: 512.w, // max-w-lg
              padding: EdgeInsets.all(48.w),
              decoration: BoxDecoration(
                color: context.semanticColors.cardBackground,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: context.semanticColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Icon
                  Container(
                    width: 80.w,
                    height: 80.w,
                    decoration: BoxDecoration(
                      color: context.semanticColors.primaryWithOpacity,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.auto_awesome,
                      color: context.semanticColors.primary,
                      size: 48.sp,
                    ),
                  ),
                  24.sH,
                  // Title
                  Text(
                    'Initialize Git Project',
                    style: TextStyle(
                      color: context.semanticColors.textPrimary,
                      fontSize: 30.sp, // text-3xl
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                  8.sH,
                  // Description
                  Text(
                    'This directory is not yet a Git repository. Initialize it to start tracking changes, manage versions, and collaborate with your team.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.semanticColors.textSecondary,
                      fontSize: 16.sp,
                      height: 1.5,
                    ),
                  ),
                  32.sH,
                  // Button
                  SizedBox(
                    width: double.infinity,
                    height: 52.h,
                    child: ElevatedButton.icon(
                      onPressed: onInitialize,
                      icon: SvgPicture.asset(
                        'assets/svg/add.svg',
                        width: 24.sp,
                        height: 24.sp,
                        colorFilter: const ColorFilter.mode(
                          Colors.white,
                          BlendMode.srcIn,
                        ),
                      ),
                      label: Text(
                        'Initialize Git Repository',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.semanticColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
