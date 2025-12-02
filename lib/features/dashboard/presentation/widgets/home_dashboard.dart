import 'dart:ui';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';

class HomeDashboard extends ConsumerStatefulWidget {
  final List<Project> recentProjects;
  final Function(Project) onProjectSelected;
  final VoidCallback onNewProject;
  final Function(String) onFileDropped;
  final VoidCallback? onViewAll;
  final VoidCallback onConnectGitHub;

  const HomeDashboard({
    super.key,
    required this.recentProjects,
    required this.onProjectSelected,
    required this.onNewProject,
    required this.onFileDropped,
    required this.onConnectGitHub,
    this.onViewAll,
  });

  @override
  ConsumerState<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends ConsumerState<HomeDashboard> {
  bool _isDragging = false;
  final TextEditingController _urlController = TextEditingController();

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: 40.padH + 20.padT + 20.padB,
          child: _buildWelcomeSection(),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: 40.padH + 40.padB,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                36.sH,
                _buildActionCards(),
                36.sH,
                _buildRecentWorkSection(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWelcomeSection() {
    return Column(
      children: [
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min, // Make the Row take minimum width
            children: [
              SvgPicture.asset(
                'assets/svg/icon.svg',
                width: 48.sp,
                height: 48.sp,
              ),
              // Offset the text to create the overlap effect
              Transform.translate(
                offset: Offset(-(48.sp * 0.2), 0), // Adjust overlap
                child: Text(
                  'elocity',
                  style: TextStyle(
                    color: context.semanticColors.textPrimary,
                    fontSize: 32.sp,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        16.sH,
        Text(
          'Your automated Git companion. Get started by adding your first project repository. Zero setup required.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.semanticColors.textSecondary,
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
          child: DropTarget(
            onDragDone: (detail) {
              setState(() {
                _isDragging = false;
              });
              if (detail.files.isNotEmpty) {
                widget.onFileDropped(detail.files.first.path);
              }
            },
            onDragEntered: (detail) {
              setState(() {
                _isDragging = true;
              });
            },
            onDragExited: (detail) {
              setState(() {
                _isDragging = false;
              });
            },
            child: _buildActionCard(
              isDashed: true,
              iconPath: 'assets/svg/file-upload.svg',
              title: _isDragging
                  ? 'Drop folder here'
                  : 'Drag & drop a folder or browse files',
              subtitle: 'Add an existing project from your computer.',
              buttonText: 'Browse Files',
              buttonIconPath: 'assets/svg/folder-open.svg',
              onPressed: widget.onNewProject,
              isPrimary: true,
              isActiveDrop: _isDragging,
            ),
          ),
        ),
        24.sW,
        Expanded(child: _buildGitHubCloneCard()),
      ],
    );
  }

  Widget _buildGitHubCloneCard() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final githubBgColor = isDark ? Colors.white : Colors.black;
    final githubFgColor = isDark ? Colors.black : Colors.white;

    return Container(
      height: 358.h,
      padding: EdgeInsets.all(32.w),
      decoration: BoxDecoration(
        color: context.semanticColors.cardBackground,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: context.semanticColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SvgPicture.asset(
            'assets/svg/github.svg',
            width: 48.w,
            height: 48.w,
            colorFilter: ColorFilter.mode(
              context.semanticColors.textPrimary,
              BlendMode.srcIn,
            ),
          ),
          16.sH,
          Text(
            'Clone a GitHub repository',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.semanticColors.textPrimary,
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          8.sH,
          Text(
            'Sign in to browse your repositories or paste a URL.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.semanticColors.textSecondary,
              fontSize: 13.sp,
            ),
          ),
          24.sH,
          SizedBox(
            width: double.infinity,
            height: 44.h,
            child: ElevatedButton.icon(
              onPressed: widget.onConnectGitHub,
              icon: SvgPicture.asset(
                'assets/svg/github.svg',
                width: 20.sp,
                height: 20.sp,
                colorFilter: ColorFilter.mode(githubFgColor, BlendMode.srcIn),
              ),
              label: const Text('Connect to GitHub'),
              style: ElevatedButton.styleFrom(
                backgroundColor: githubBgColor,
                foregroundColor: githubFgColor,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
                textStyle: GoogleFonts.lexend(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          16.sH,
          Row(
            children: [
              Expanded(child: Divider(color: context.semanticColors.border)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: Text(
                  'OR',
                  style: TextStyle(
                    color: context.semanticColors.textSecondary,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Expanded(child: Divider(color: context.semanticColors.border)),
            ],
          ),
          16.sH,
          _buildUrlInput(),
        ],
      ),
    );
  }

  Widget _buildUrlInput() {
    return Container(
      height: 44.h,
      decoration: BoxDecoration(
        color: context.semanticColors.background,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: context.semanticColors.border),
      ),
      alignment: Alignment.center,
      padding: EdgeInsets.only(left: 16.w, right: 8.w),
      child: Row(
        children: [
          SvgPicture.asset(
            'assets/svg/link.svg',
            width: 16.sp,
            height: 16.sp,
            colorFilter: ColorFilter.mode(
              context.semanticColors.textSecondary,
              BlendMode.srcIn,
            ),
          ),
          12.sW,
          Expanded(
            child: TextField(
              controller: _urlController,
              onChanged: (value) {
                setState(() {});
              },
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 14.sp,
              ),
              decoration: InputDecoration(
                hintText: 'Paste a repository URL',
                hintStyle: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 14.sp,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_urlController.text.isNotEmpty)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  if (_urlController.text.isNotEmpty) {
                    ref
                        .read(cloneScreenArgumentsProvider.notifier)
                        .set(
                          CloneScreenArguments(initialUrl: _urlController.text),
                        );
                    ref
                        .read(dashboardTabProvider.notifier)
                        .setTab(DashboardTab.cloneRepo);
                  }
                },
                child: Container(
                  width: 28.w,
                  height: 28.w,
                  decoration: BoxDecoration(
                    color: context.semanticColors.primary,
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  padding: EdgeInsets.all(6.w),
                  child: SvgPicture.asset(
                    'assets/svg/arrow-right.svg', // Need to check if this exists or use Icon
                    colorFilter: const ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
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
    bool isActiveDrop = false,
    bool isGithubButton = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final githubBgColor = isDark ? Colors.white : Colors.black;
    final githubFgColor = isDark ? Colors.black : Colors.white;

    return Container(
      height: 358.h,
      decoration: BoxDecoration(
        color: isActiveDrop
            ? context.semanticColors.primary.withOpacity(0.1)
            : context.semanticColors.cardBackground,
        borderRadius: BorderRadius.circular(12.r),
        border: isActiveDrop
            ? Border.all(color: context.semanticColors.primary, width: 2)
            : (isDashed
                  ? null
                  : Border.all(color: context.semanticColors.border)),
      ),
      child: CustomPaint(
        painter: (isDashed && !isActiveDrop)
            ? _DashedBorderPainter(
                color: context.semanticColors.borderDashed,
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
                      ? context.semanticColors.primaryWithOpacity
                      : context.semanticColors.sidebarBackground,
                  shape: BoxShape.circle,
                ),
                child: SvgPicture.asset(
                  iconPath,
                  colorFilter: ColorFilter.mode(
                    isPrimary
                        ? context.semanticColors.primary
                        : (isGithubButton
                              ? githubBgColor
                              : context.semanticColors.textPrimary),
                    BlendMode.srcIn,
                  ),
                ),
              ),
              16.sH,
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.semanticColors.textPrimary,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              8.sH,
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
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
                      isPrimary
                          ? Colors.white
                          : (isGithubButton
                                ? githubFgColor
                                : context.semanticColors.textPrimary),
                      BlendMode.srcIn,
                    ),
                  ),
                  label: Text(buttonText, overflow: TextOverflow.ellipsis),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isPrimary
                        ? context.semanticColors.primary
                        : (isGithubButton
                              ? githubBgColor
                              : context.semanticColors.cardBackground),
                    foregroundColor: isPrimary
                        ? Colors.white
                        : (isGithubButton
                              ? githubFgColor
                              : context.semanticColors.textPrimary),
                    elevation: 0,
                    side: (isPrimary || isGithubButton)
                        ? null
                        : BorderSide(color: context.semanticColors.border),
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
    final showViewAll = widget.onViewAll != null;
    final displayProjects = showViewAll
        ? widget.recentProjects.take(3).toList()
        : widget.recentProjects;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Work',
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 20.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (showViewAll)
              TextButton(
                onPressed: widget.onViewAll,
                child: Text(
                  'View All',
                  style: TextStyle(
                    color: context.semanticColors.primary,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
        16.sH,
        if (displayProjects.isEmpty)
          Container(
            padding: EdgeInsets.all(32.w),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.semanticColors.cardBackground,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: context.semanticColors.border),
            ),
            child: Text(
              'No recent projects found',
              style: TextStyle(
                color: context.semanticColors.textSecondary,
                fontSize: 16.sp,
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: displayProjects.length,
            separatorBuilder: (context, index) => 12.sH,
            itemBuilder: (context, index) {
              return RecentProjectItem(
                project: displayProjects[index],
                onTap: () => widget.onProjectSelected(displayProjects[index]),
              );
            },
          ),
      ],
    );
  }
}

class RecentProjectItem extends ConsumerWidget {
  final Project project;
  final VoidCallback onTap;

  const RecentProjectItem({
    super.key,
    required this.project,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentCommitsAsync = ref.watch(recentCommitsProvider(project.path));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12.r),
        hoverColor: context.semanticColors.hoverBackground,
        child: Container(
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: context.semanticColors.cardBackground,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: context.semanticColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 42.w,
                height: 42.w,
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: context.semanticColors.primaryWithOpacity,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: SvgPicture.asset(
                  'assets/svg/folder-open.svg',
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
                      project.name,
                      style: TextStyle(
                        color: context.semanticColors.textPrimary,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    4.sH,
                    Text(
                      project.path,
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
              recentCommitsAsync.when(
                data: (commits) {
                  if (commits.isEmpty) {
                    return Text(
                      'No commits yet',
                      style: TextStyle(
                        color: context.semanticColors.textSecondary,
                        fontSize: 12.sp,
                      ),
                    );
                  }
                  final lastCommitDate = DateTime.parse(
                    commits.first['date'] ?? DateTime.now().toIso8601String(),
                  );
                  final lastCommit = commits.first;
                  final message = lastCommit['message'] ?? 'No message';
                  final author = lastCommit['author'] ?? 'Unknown';
                  final hash = lastCommit['hash'] ?? '';

                  return Tooltip(
                    waitDuration: const Duration(milliseconds: 500),
                    showDuration: const Duration(seconds: 5),
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: context.semanticColors.cardBackground,
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: context.semanticColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    richMessage: TextSpan(
                      children: [
                        TextSpan(
                          text: '$message\n',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.sp,
                            color: context.semanticColors.textPrimary,
                          ),
                        ),
                        TextSpan(
                          text: '\n$author',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: context.semanticColors.textSecondary,
                          ),
                        ),
                        TextSpan(
                          text: ' • ${timeago.format(lastCommitDate)}',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: context.semanticColors.textSecondary,
                          ),
                        ),
                        if (hash.isNotEmpty)
                          TextSpan(
                            text: '\n$hash',
                            style: TextStyle(
                              fontSize: 10.sp,
                              fontFamily: GoogleFonts.jetbrainsMono().fontFamily,
                              color: context.semanticColors.textSecondary
                                  .withOpacity(0.7),
                              height: 1.5,
                            ),
                          ),
                      ],
                    ),
                    child: Text(
                      'Last commit: ${timeago.format(lastCommitDate)}',
                      style: TextStyle(
                        color: context.semanticColors.textSecondary,
                        fontSize: 12.sp,
                      ),
                    ),
                  );
                },
                loading: () => SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.semanticColors.textSecondary,
                  ),
                ),
                error: (_, _) => Text(
                  'Error loading',
                  style: TextStyle(color: Colors.red, fontSize: 12.sp),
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
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
