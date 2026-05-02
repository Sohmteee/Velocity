import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';

class AllProjectsScreen extends ConsumerStatefulWidget {
  final VoidCallback onNewProject;
  final Function(Project) onProjectSelected;
  final VoidCallback onConnectGitHub;

  const AllProjectsScreen({
    super.key,
    required this.onNewProject,
    required this.onProjectSelected,
    required this.onConnectGitHub,
  });

  @override
  ConsumerState<AllProjectsScreen> createState() => _AllProjectsScreenState();
}

class _AllProjectsScreenState extends ConsumerState<AllProjectsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sortedProjectsAsync = ref.watch(sortedProjectsProvider);
    final recentProjectsList = ref.watch(recentProjectsProvider);
    final allProjects = sortedProjectsAsync.value ?? recentProjectsList;

    // Filter projects
    final projects = allProjects.where((project) {
      final query = _searchQuery.toLowerCase();
      return project.name.toLowerCase().contains(query) ||
          project.path.toLowerCase().contains(query);
    }).toList();

    return Padding(
      padding: EdgeInsets.all(40.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'All Projects',
                    style: TextStyle(
                      color: context.semanticColors.textPrimary,
                      fontSize: 32.sp,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                  8.sH,
                  Text(
                    'View and manage all your tracked repositories.',
                    style: TextStyle(
                      color: context.semanticColors.textSecondary,
                      fontSize: 15.sp,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  // Search Bar
                  Container(
                    width: 300.w,
                    height: 38.h,
                    decoration: BoxDecoration(
                      color: context.semanticColors.cardBackground,
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: context.semanticColors.border),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value;
                        });
                      },
                      textAlignVertical: TextAlignVertical.center,
                      style: TextStyle(
                        color: context.semanticColors.textPrimary,
                        fontSize: 13.sp,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search projects...',
                        hintStyle: TextStyle(
                          color: context.semanticColors.textSecondary,
                          fontSize: 13.sp,
                        ),
                        prefixIcon: Padding(
                          padding: 10.5.padAll,
                          child: SvgPicture.asset(
                            'assets/svg/search.svg',
                            colorFilter: ColorFilter.mode(
                              context.semanticColors.textSecondary,
                              BlendMode.srcIn,
                            ),
                            width: 18.sp,
                            height: 18.sp,
                          ),
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  16.sW,
                  ElevatedButton.icon(
                    onPressed: widget.onNewProject,
                    icon: Icon(Iconsax.add_copy, size: 20.sp),
                    label: const Text('Add New Project'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.semanticColors.primary,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(
                        horizontal: 24.w,
                        vertical: 16.h,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      textStyle: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          32.sH,
          // Grid Layout
          Expanded(
            child: projects.isEmpty
                ? Center(
                    child: Text(
                      _searchQuery.isEmpty
                          ? 'No projects found. Add one to get started!'
                          : 'No projects found matching "$_searchQuery"',
                      style: TextStyle(
                        color: context.semanticColors.textSecondary,
                        fontSize: 16.sp,
                      ),
                    ),
                  )
                : GridView.builder(
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 350.w,
                      mainAxisSpacing: 24.h,
                      crossAxisSpacing: 24.w,
                      childAspectRatio: 2.2, // Adjust based on card content
                    ),
                    itemCount: projects.length,
                    itemBuilder: (context, index) {
                      return _ProjectCard(
                        project: projects[index],
                        onTap: () => widget.onProjectSelected(projects[index]),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ProjectCard extends ConsumerStatefulWidget {
  final Project project;
  final VoidCallback onTap;

  const _ProjectCard({required this.project, required this.onTap});

  @override
  ConsumerState<_ProjectCard> createState() => _ProjectCardState();
}

class _ProjectCardState extends ConsumerState<_ProjectCard> {
  bool _isHovering = false;

  Future<void> _showDeleteConfirmation(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.semanticColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
        insetPadding: 24.padAll,
        contentPadding: 18.padAll,
        actionsPadding: 14.padAll,
        constraints: BoxConstraints(maxWidth: 600.w),
        titleTextStyle: GoogleFonts.lexend(
          color: context.semanticColors.textPrimary,
          fontSize: 20.sp,
          fontWeight: FontWeight.bold,
        ),
        contentTextStyle: GoogleFonts.lexend(
          color: context.semanticColors.textPrimary,
          fontSize: 16.sp,
        ),
        title: const Text('Delete Project?'),
        content: Text(
          'Remove "${widget.project.name}" from list? Files will not be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: context.semanticColors.textSecondary,
                fontSize: 16.sp,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text('Delete', style: TextStyle(fontSize: 16.sp)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final path = widget.project.path;
      // Remove from recent projects
      ref.read(recentProjectsProvider.notifier).remove(path);

      // Check if it was the active tab
      final activePath = ref.read(activeTabPathProvider);
      if (activePath == path) {
        final allProjects = ref.read(projectTabsProvider);
        final index = allProjects.indexWhere((p) => p.path == path);

        if (allProjects.length <= 1) {
          // Closing the last tab, go to Home
          ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.home);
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
          ref.read(activeTabPathProvider.notifier).set(nextProject.path);
        }
      }

      // Remove from open tabs
      ref.read(projectTabsProvider.notifier).closeTab(path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recentCommitsAsync = ref.watch(
      recentCommitsProvider(widget.project.path),
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovering = true),
      onExit: (_) => setState(() => _isHovering = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(12.r),
          hoverColor: context.semanticColors.hoverBackground,
          child: Stack(
            children: [
              Container(
                padding: EdgeInsets.all(24.w),
                decoration: BoxDecoration(
                  color: context.semanticColors.cardBackground.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: context.semanticColors.border.withOpacity(0.1),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48.w,
                          height: 48.w,
                          padding: EdgeInsets.all(10.w),
                          decoration: BoxDecoration(
                            color: context.semanticColors.primary.withOpacity(
                              0.2,
                            ),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: SvgPicture.asset(
                            'assets/svg/folder.svg',
                            colorFilter: ColorFilter.mode(
                              context.semanticColors.primary,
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
                                widget.project.name,
                                style: TextStyle(
                                  color: context.semanticColors.textPrimary,
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              4.sH,
                              Text(
                                widget.project.path,
                                style: TextStyle(
                                  color: context.semanticColors.textSecondary,
                                  fontSize: 12.sp,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    recentCommitsAsync.when(
                      data: (commits) {
                        final lastCommitText = commits.isNotEmpty
                            ? 'Last commit: ${timeago.format(DateTime.parse(commits.first['date']!).toLocal())}'
                            : 'No commits yet';
                        return Text(
                          lastCommitText,
                          style: TextStyle(
                            color: context.semanticColors.textSecondary,
                            fontSize: 13.sp,
                          ),
                        );
                      },
                      loading: () => Text(
                        'Loading...',
                        style: TextStyle(
                          color: context.semanticColors.textSecondary,
                          fontSize: 13.sp,
                        ),
                      ),
                      error: (_, _) => Text(
                        'Error loading status',
                        style: TextStyle(
                          color: Colors.red.withOpacity(0.7),
                          fontSize: 13.sp,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_isHovering)
                Positioned(
                  bottom: 12.h,
                  right: 12.w,
                  child: InkWell(
                    onTap: () => _showDeleteConfirmation(context),
                    borderRadius: BorderRadius.circular(20.r),
                    child: Container(
                      padding: EdgeInsets.all(8.w),
                      decoration: BoxDecoration(
                        color: context.semanticColors.cardBackground,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: context.semanticColors.border,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: SvgPicture.asset(
                        'assets/svg/trash.svg',
                        width: 16.w,
                        height: 16.w,
                        colorFilter: const ColorFilter.mode(
                          Colors.red,
                          BlendMode.srcIn,
                        ),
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
}
