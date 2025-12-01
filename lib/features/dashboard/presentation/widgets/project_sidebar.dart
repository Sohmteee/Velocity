import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:velocity/core/providers/ui_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

class ProjectSidebar extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final isCollapsed = ref.watch(sidebarCollapsedProvider);
    final width = isCollapsed ? 72.w : 200.w;

    return AnimatedContainer(
      duration: 200.ms,
      width: width,
      color: context.semanticColors.sidebarBackground,
      child: Column(
        children: [
          _buildNavItem(
            context,
            0,
            'Home',
            'assets/svg/house-blank.svg',
            isCollapsed,
          ),
          _buildNavItem(
            context,
            1,
            'All Projects',
            'assets/svg/folder-open.svg',
            isCollapsed,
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
                    horizontal: isCollapsed ? 0 : 24.w,
                    vertical: 16.h,
                  ),
                  decoration: selectedIndex == 2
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
                    mainAxisAlignment: isCollapsed
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    children: [
                      SvgPicture.asset(
                        'assets/svg/settings.svg',
                        width: 20.sp,
                        height: 20.sp,
                        colorFilter: ColorFilter.mode(
                          selectedIndex == 2
                              ? context.semanticColors.primary
                              : context.semanticColors.textSecondary,
                          BlendMode.srcIn,
                        ),
                      ),
                      12.sW
                          .animate(target: isCollapsed ? 0 : 1)
                          .width(end: 12.w, curve: Curves.easeInOut),
                      Text(
                            'Settings',
                            style: TextStyle(
                              color: selectedIndex == 2
                                  ? context.semanticColors.primary
                                  : context.semanticColors.textSecondary,
                              fontSize: 14.sp,
                              fontWeight: selectedIndex == 2
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          )
                          .animate(target: isCollapsed ? 0 : 1)
                          .fade(curve: Curves.easeInOut)
                          .slideX(begin: -0.2, end: 0, curve: Curves.easeInOut),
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
    bool isCollapsed,
  ) {
    final isSelected = selectedIndex == index;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onItemSelected(index),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: isCollapsed ? 0 : 24.w,
            vertical: 16.h,
          ),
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
            mainAxisAlignment: isCollapsed
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              SvgPicture.asset(
                iconPath,
                width: 18.sp,
                height: 18.sp,
                colorFilter: ColorFilter.mode(
                  isSelected
                      ? context.semanticColors.primary
                      : context.semanticColors.textSecondary,
                  BlendMode.srcIn,
                ),
              ),
              12.sW
                  .animate(target: isCollapsed ? 0 : 1)
                  .width(end: 12.w, curve: Curves.easeInOut),
              Text(
                    title,
                    style: TextStyle(
                      color: isSelected
                          ? context.semanticColors.primary
                          : context.semanticColors.textSecondary,
                      fontSize: 14.sp,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  )
                  .animate(target: isCollapsed ? 0 : 1)
                  .fade(curve: Curves.easeInOut)
                  .slideX(begin: -0.2, end: 0, curve: Curves.easeInOut),
            ],
          ),
        ),
      ),
    );
  }
}
