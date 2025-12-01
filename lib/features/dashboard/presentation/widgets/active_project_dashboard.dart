import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/dashboard/domain/models/project_model.dart';
import 'package:velocity/features/dashboard/presentation/widgets/terminal_view.dart';

class ActiveProjectDashboard extends ConsumerStatefulWidget {
  final Project project;
  final String terminalOutput;

  final int refreshTrigger;

  const ActiveProjectDashboard({
    super.key,
    required this.project,
    required this.terminalOutput,
    this.refreshTrigger = 0,
  });

  @override
  ConsumerState<ActiveProjectDashboard> createState() =>
      _ActiveProjectDashboardState();
}

class _ActiveProjectDashboardState
    extends ConsumerState<ActiveProjectDashboard> {
  String _currentBranch = '...';

  List<Map<String, String>> _recentCommits = [];
  List<String> _status = [];

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  @override
  void didUpdateWidget(covariant ActiveProjectDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.project.path != widget.project.path ||
        oldWidget.terminalOutput != widget.terminalOutput ||
        oldWidget.refreshTrigger != widget.refreshTrigger) {
      _loadDashboardData();
    }
  }

  Future<void> _loadDashboardData() async {
    final branch = await ref
        .read(gitServiceProvider)
        .getCurrentBranch(widget.project.path);
    final commits = await ref
        .read(gitServiceProvider)
        .getRecentCommits(widget.project.path);
    final status = await ref
        .read(gitServiceProvider)
        .getStatus(widget.project.path);

    if (mounted) {
      setState(() {
        _currentBranch = branch;
        _recentCommits = commits;
        _status = status;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Top Dashboard Area
        Expanded(
          flex: 3,
          child: Container(
            padding: EdgeInsets.all(24.w),
            color: context.semanticColors.background,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left Column: Status & Info
                Expanded(
                  flex: 2,
                  child: Column(
                    children: [
                      _buildInfoCard(
                        title: 'Current Branch',
                        content: Row(
                          children: [
                            Icon(
                              Icons.call_split,
                              color: context.semanticColors.primary,
                            ),
                            8.sW,
                            Text(
                              _currentBranch,
                              style: TextStyle(
                                color: context.semanticColors.textPrimary,
                                fontSize: 18.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      16.sH,
                      Expanded(
                        child: _buildInfoCard(
                          title: 'Working Directory Status',
                          content: Expanded(
                            child: _status.isEmpty
                                ? Center(
                                    child: SingleChildScrollView(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.check_circle,
                                            color: Colors.greenAccent,
                                            size: 48.sp,
                                          ),
                                          16.sH,
                                          Text(
                                            'Clean Working Tree',
                                            style: TextStyle(
                                              color: context
                                                  .semanticColors
                                                  .textSecondary,
                                              fontSize: 14.sp,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    itemCount: _status.length,
                                    itemBuilder: (context, index) {
                                      final item = _status[index];
                                      return Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: 4.h,
                                        ),
                                        child: Row(
                                          children: [
                                            Text(
                                              item.substring(0, 2),
                                              style: TextStyle(
                                                color: Colors.amberAccent,
                                                fontFamily: 'monospace',
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14.sp,
                                              ),
                                            ),
                                            8.sW,
                                            Expanded(
                                              child: Text(
                                                item.substring(3),
                                                style: TextStyle(
                                                  color: context
                                                      .semanticColors
                                                      .textSecondary,
                                                  fontSize: 14.sp,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                24.sW,
                // Right Column: Recent Activity
                Expanded(
                  flex: 3,
                  child: _buildInfoCard(
                    title: 'Recent Activity',
                    content: Expanded(
                      child: _recentCommits.isEmpty
                          ? Center(
                              child: Text(
                                'No commits yet',
                                style: TextStyle(
                                  color: context.semanticColors.textSecondary,
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: _recentCommits.length,
                              separatorBuilder: (context, index) => Divider(
                                color: context.semanticColors.border,
                                height: 24.h,
                              ),
                              itemBuilder: (context, index) {
                                final commit = _recentCommits[index];
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Column(
                                      children: [
                                        Container(
                                          width: 10.w,
                                          height: 10.w,
                                          decoration: BoxDecoration(
                                            color:
                                                context.semanticColors.primary,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        if (index != _recentCommits.length - 1)
                                          Container(
                                            width: 2.w,
                                            height: 40.h,
                                            color:
                                                context.semanticColors.border,
                                          ),
                                      ],
                                    ),
                                    16.sW,
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            commit['message'] ?? '',
                                            style: TextStyle(
                                              color: context
                                                  .semanticColors
                                                  .textPrimary,
                                              fontSize: 14.sp,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          4.sH,
                                          Row(
                                            children: [
                                              Text(
                                                commit['author'] ?? '',
                                                style: TextStyle(
                                                  color: context
                                                      .semanticColors
                                                      .textSecondary,
                                                  fontSize: 12.sp,
                                                ),
                                              ),
                                              8.sW,
                                              Text(
                                                '•',
                                                style: TextStyle(
                                                  color: context
                                                      .semanticColors
                                                      .textSecondary,
                                                  fontSize: 12.sp,
                                                ),
                                              ),
                                              8.sW,
                                              Text(
                                                commit['date'] ?? '',
                                                style: TextStyle(
                                                  color: context
                                                      .semanticColors
                                                      .textSecondary,
                                                  fontSize: 12.sp,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Bottom Terminal Area
        Container(
          height: 200.h,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: context.semanticColors.border),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                color: context.semanticColors.cardBackground,
                child: Text(
                  'TERMINAL',
                  style: TextStyle(
                    color: context.semanticColors.textSecondary,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
              Expanded(child: TerminalView(output: widget.terminalOutput)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard({required String title, required Widget content}) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: context.semanticColors.cardBackground,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: context.semanticColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: context.semanticColors.textSecondary,
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          16.sH,
          content,
        ],
      ),
    );
  }
}
