import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/providers/ui_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';
import 'package:velocity/features/auth/presentation/widgets/pro_upsell_card.dart';
import 'package:velocity/features/auth/presentation/widgets/user_profile_widget.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';

class ProjectSidebar extends ConsumerWidget {
  final DashboardTab selectedTab;
  final Function(DashboardTab) onItemSelected;
  final VoidCallback onSettings;

  const ProjectSidebar({
    super.key,
    required this.selectedTab,
    required this.onItemSelected,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCollapsed = ref.watch(sidebarCollapsedProvider);
    final width = isCollapsed ? 72.w : 215.w;
    final activeProjects = ref.watch(projectTabsProvider).toList();
    final activePath = ref.watch(activeTabPathProvider);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: width,
      color: context.semanticColors.sidebarBackground,
      child: Column(
        children: [
          12.sH,
          if (!isCollapsed) ...[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w),
              child: const UserProfileWidget(),
            ),
            12.sH,
            Divider(color: context.semanticColors.border, height: 1),
            12.sH,
          ],

          _buildNavItem(
            context,
            DashboardTab.home,
            'Home',
            'assets/svg/house-blank.svg',
            isCollapsed,
          ),
          _buildNavItem(
            context,
            DashboardTab.allProjects,
            'All Projects',
            'assets/svg/folder.svg',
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
                    'TABS',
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
              child: ReorderableListView.builder(
                itemCount: activeProjects.length,
                padding: EdgeInsets.zero,
                buildDefaultDragHandles: false,
                onReorder: (oldIndex, newIndex) {
                  if (oldIndex < newIndex) {
                    newIndex -= 1;
                  }

                  final newActiveProjects = List<Project>.from(activeProjects);
                  final item = newActiveProjects.removeAt(oldIndex);
                  newActiveProjects.insert(newIndex, item);

                  // Data order now matches visual order directly
                  ref
                      .read(projectTabsProvider.notifier)
                      .setTabs(newActiveProjects);
                },
                itemBuilder: (context, index) {
                  final project = activeProjects[index];
                  final isActive = project.path == activePath;
                  return ReorderableDragStartListener(
                    key: ValueKey(project.path),
                    index: index,
                    child: _ActiveProjectItem(
                      title: project.name,
                      projectPath: project.path,
                      isActive: isActive,
                      onTap: () {
                        if (!Directory(project.path).existsSync()) {
                          SnackbarUtils.showError(
                            context,
                            message: 'Project path not found: ${project.path}',
                          );
                          ref
                              .read(projectTabsProvider.notifier)
                              .closeTab(project.path);
                          return;
                        }
                        ref
                            .read(activeTabPathProvider.notifier)
                            .set(project.path);
                        ref.read(recentProjectsProvider.notifier).add(project);
                        ref
                            .read(dashboardTabProvider.notifier)
                            .setTab(DashboardTab.project);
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
                            ref
                                .read(dashboardTabProvider.notifier)
                                .setTab(DashboardTab.home);
                            ref.read(activeTabPathProvider.notifier).set(null);
                          } else {
                            // User Rule:
                            // 1. If first tab (index 0), go to next (index 1)
                            // 2. If not first tab, go to previous (index - 1)
                            Project nextProject;
                            if (index == 0) {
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
                    ),
                  );
                },
              ),
            ),
          ] else
            const Spacer(),

          if (!isCollapsed) const ProUpsellCard(),

          // Settings Item
          Padding(
            padding: EdgeInsets.only(bottom: 2.h),
            child: _buildNavItem(
              context,
              DashboardTab.settings,
              'Settings',
              'assets/svg/settings.svg',
              isCollapsed,
            ),
          ),
          if (!isCollapsed)
            FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox.shrink();
                return Padding(
                  padding: 12.padAll,
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: Text(
                      'v${snapshot.data!.version}',
                      style: TextStyle(
                        color: context.semanticColors.textSecondary.withOpacity(
                          0.5,
                        ),
                        fontSize: 10.sp,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    DashboardTab tab,
    String title,
    String iconPath,
    bool isCollapsed,
  ) {
    final isSelected = selectedTab == tab;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onItemSelected(tab),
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
                width: 14.sp,
                height: 14.sp,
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

class _ActiveProjectItem extends ConsumerStatefulWidget {
  final String title;
  final String projectPath;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const _ActiveProjectItem({
    required this.title,
    required this.projectPath,
    required this.isActive,
    required this.onTap,
    required this.onClose,
  });

  @override
  ConsumerState<_ActiveProjectItem> createState() => _ActiveProjectItemState();
}

class _ActiveProjectItemState extends ConsumerState<_ActiveProjectItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final statusAsync = ref.watch(projectStatusProvider(widget.projectPath));
    final changeCount = statusAsync.asData?.value.length ?? 0;
    final hasChanges = changeCount > 0;
    final changeLabel = changeCount > 99 ? '99+' : changeCount.toString();

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          child: Container(
            width: double.infinity,
            padding: (widget.isActive ? 21.padL : 24.padL) + 24.padR + 10.padV,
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
                  width: 14.sp,
                  height: 14.sp,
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
                if (hasChanges) ...[
                  8.sW,
                  Tooltip(
                    message:
                        '$changeCount uncommitted ${changeCount == 1 ? 'change' : 'changes'}',
                    child: Container(
                      constraints: BoxConstraints(minWidth: 18.w),
                      height: 16.h,
                      padding: EdgeInsets.symmetric(horizontal: 5.w),
                      decoration: BoxDecoration(
                        color: context.semanticColors.primary,
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        changeLabel,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9.sp,
                          fontWeight: FontWeight.w700,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                ],
                if (_isHovered) ...[
                  8.sW,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
