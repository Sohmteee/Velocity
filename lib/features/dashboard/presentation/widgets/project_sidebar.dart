import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/providers/ui_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';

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
    final activeProjects = ref.watch(projectTabsProvider).reversed.toList();
    final activePath = ref.watch(activeTabPathProvider);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: width,
      color: context.semanticColors.sidebarBackground,
      child: Column(
        children: [
          12.sH,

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

          if (!isCollapsed && activeProjects.isNotEmpty) ...[
            24.sH,
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'ACTIVE',
                    style: TextStyle(
                      color: context.semanticColors.textSecondary,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            8.sH,
            Expanded(
              child: ListView.builder(
                itemCount: activeProjects.length,
                padding: EdgeInsets.zero,
                itemBuilder: (context, index) {
                  final project = activeProjects[index];
                  final isActive = project.path == activePath;
                  return _ActiveProjectItem(
                    title: project.name,
                    isActive: isActive,
                    onTap: () {
                      ref
                          .read(activeTabPathProvider.notifier)
                          .set(project.path);
                      ref.read(recentProjectsProvider.notifier).add(project);
                      ref.read(dashboardIndexProvider.notifier).setIndex(-1);
                    },
                    onClose: () {
                      if (isActive) {
                        // Determine which tab to open next
                        final allProjects = ref.read(projectTabsProvider);
                        final index = allProjects.indexWhere(
                          (p) => p.path == project.path,
                        );

                        if (allProjects.length <= 1) {
                          // Closing the last tab, go to Home
                          ref.read(dashboardIndexProvider.notifier).setIndex(0);
                          ref.read(activeTabPathProvider.notifier).set(null);
                        } else {
                          // Open newer neighbor if exists, else older
                          // List is [Oldest, ..., Newest]
                          // If index < length - 1, there is a newer one at index + 1
                          // Else, open index - 1
                          Project nextProject;
                          if (index < allProjects.length - 1) {
                            nextProject = allProjects[index + 1];
                          } else {
                            nextProject = allProjects[index - 1];
                          }
                          ref
                              .read(activeTabPathProvider.notifier)
                              .set(nextProject.path);
                        }
                      }
                      ref
                          .read(projectTabsProvider.notifier)
                          .closeTab(project.path);
                    },
                  );
                },
              ),
            ),
          ] else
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
                      if (!isCollapsed) ...[
                        12.sW,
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
                        ),
                      ],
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
              if (!isCollapsed) ...[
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
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveProjectItem extends StatefulWidget {
  final String title;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const _ActiveProjectItem({
    required this.title,
    required this.isActive,
    required this.onTap,
    required this.onClose,
  });

  @override
  State<_ActiveProjectItem> createState() => _ActiveProjectItemState();
}

class _ActiveProjectItemState extends State<_ActiveProjectItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 10.h),
            decoration: widget.isActive
                ? BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: context.semanticColors.primary,
                        width: 3.w,
                      ),
                    ),
                    gradient: LinearGradient(
                      colors: [
                        context.semanticColors.primaryWithOpacity.withOpacity(
                          0.1,
                        ),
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
                  widget.isActive
                      ? 'assets/svg/folder-open.svg'
                      : 'assets/svg/folder.svg',
                  width: 16.sp,
                  height: 16.sp,
                  colorFilter: ColorFilter.mode(
                    widget.isActive
                        ? context.semanticColors.primary
                        : context.semanticColors.textSecondary,
                    BlendMode.srcIn,
                  ),
                ),
                12.sW,
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: widget.isActive
                          ? context.semanticColors.primary
                          : context.semanticColors.textSecondary,
                      fontSize: 13.sp,
                      fontWeight: widget.isActive
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
                if (_isHovered)
                  InkWell(
                    onTap: widget.onClose,
                    borderRadius: BorderRadius.circular(12.r),
                    child: Padding(
                      padding: EdgeInsets.all(4.w),
                      child: SvgPicture.asset(
                        'assets/svg/circle-xmark.svg',
                        width: 14.sp,
                        height: 14.sp,
                        colorFilter: ColorFilter.mode(
                          context.semanticColors.textSecondary,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
