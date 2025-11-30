import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:gitpilot/core/theme/semantic_theme_colors.dart';
import 'package:gitpilot/core/utils/responsive.dart';

class ProjectSidebar extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;
  final VoidCallback onSettings;

  const ProjectSidebar({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250.w,
      color: context.semanticColors.sidebarBackground,
      child: Column(
        children: [
          // App Logo/Title
          Padding(
            padding: EdgeInsets.all(24.w),
            child: Row(
              children: [
                Container(
                  width: 32.w,
                  height: 32.w,
                  decoration: BoxDecoration(
                    color: context.semanticColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      'GP',
                      style: TextStyle(
                        color: context.semanticColors.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.sp,
                      ),
                    ),
                  ),
                ),
                12.sW,
                Text(
                  'GitPilot',
                  style: TextStyle(
                    color: context.semanticColors.textPrimary,
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          32.sH,
          // Navigation Items
          _buildNavItem(context, 0, 'Home', 'assets/svg/house-blank.svg'),
          _buildNavItem(
            context,
            1,
            'All Projects',
            'assets/svg/folder-open.svg',
          ),
          _buildNavItem(
            context,
            2,
            'Integrations',
            'assets/svg/code-simple.svg',
          ),

          const Spacer(),

          // Settings Item
          Padding(
            padding: EdgeInsets.only(bottom: 24.h),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onSettings,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 24.w,
                    vertical: 16.h,
                  ),
                  decoration: selectedIndex == 3
                      ? BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: context.semanticColors.primary,
                              width: 3.w,
                            ),
                          ),
                          gradient: LinearGradient(
                            colors: [
                              context.semanticColors.primaryWithOpacity,
                              Colors.transparent,
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                        )
                      : null,
                  child: Row(
                    children: [
                      SvgPicture.asset(
                        'assets/svg/settings.svg',
                        width: 20.sp,
                        height: 20.sp,
                        colorFilter: ColorFilter.mode(
                          selectedIndex == 3
                              ? context.semanticColors.primary
                              : context.semanticColors.textSecondary,
                          BlendMode.srcIn,
                        ),
                      ),
                      12.sW,
                      Text(
                        'Settings',
                        style: TextStyle(
                          color: selectedIndex == 3
                              ? context.semanticColors.primary
                              : context.semanticColors.textSecondary,
                          fontSize: 14.sp,
                          fontWeight: selectedIndex == 3
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    int index,
    String title,
    String iconPath,
  ) {
    final isSelected = selectedIndex == index;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onItemSelected(index),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
          decoration: isSelected
              ? BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: context.semanticColors.primary,
                      width: 3.w,
                    ),
                  ),
                  gradient: LinearGradient(
                    colors: [
                      context.semanticColors.primaryWithOpacity,
                      Colors.transparent,
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                )
              : null,
          child: Row(
            children: [
              SvgPicture.asset(
                iconPath,
                width: 20.sp,
                height: 20.sp,
                colorFilter: ColorFilter.mode(
                  isSelected
                      ? context.semanticColors.primary
                      : context.semanticColors.textSecondary,
                  BlendMode.srcIn,
                ),
              ),
              12.sW,
              Text(
                title,
                style: TextStyle(
                  color: isSelected
                      ? context.semanticColors.primary
                      : context.semanticColors.textSecondary,
                  fontSize: 14.sp,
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
