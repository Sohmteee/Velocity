import 'package:flutter/material.dart';
import 'package:gitpilot/core/services/git_service.dart';
import 'package:gitpilot/core/utils/responsive.dart';
import 'package:gitpilot/features/dashboard/domain/models/project_model.dart';
import 'package:gitpilot/features/dashboard/presentation/widgets/terminal_view.dart';

class ActiveProjectDashboard extends StatefulWidget {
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
  State<ActiveProjectDashboard> createState() => _ActiveProjectDashboardState();
}

class _ActiveProjectDashboardState extends State<ActiveProjectDashboard> {
  final GitService _gitService = GitService();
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
    final branch = await _gitService.getCurrentBranch(widget.project.path);
    final commits = await _gitService.getRecentCommits(widget.project.path);
    final status = await _gitService.getStatus(widget.project.path);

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
            color: const Color(0xFF1E1E1E),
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
                            const Icon(
                              Icons.call_split,
                              color: Colors.blueAccent,
                            ),
                            8.sW,
                            Text(
                              _currentBranch,
                              style: TextStyle(
                                color: Colors.white,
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
                                              color: Colors.white54,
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
                                                  color: Colors.white70,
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
                          ? const Center(
                              child: Text(
                                'No commits yet',
                                style: TextStyle(color: Colors.white24),
                              ),
                            )
                          : ListView.separated(
                              itemCount: _recentCommits.length,
                              separatorBuilder: (context, index) =>
                                  Divider(color: Colors.white10, height: 24.h),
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
                                          decoration: const BoxDecoration(
                                            color: Colors.blueAccent,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        if (index != _recentCommits.length - 1)
                                          Container(
                                            width: 2.w,
                                            height: 40.h,
                                            color: Colors.white10,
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
                                              color: Colors.white,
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
                                                  color: Colors.white54,
                                                  fontSize: 12.sp,
                                                ),
                                              ),
                                              8.sW,
                                              Text(
                                                '•',
                                                style: TextStyle(
                                                  color: Colors.white24,
                                                  fontSize: 12.sp,
                                                ),
                                              ),
                                              8.sW,
                                              Text(
                                                commit['date'] ?? '',
                                                style: TextStyle(
                                                  color: Colors.white54,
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
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Colors.white10)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                color: const Color(0xFF252526),
                child: Text(
                  'TERMINAL',
                  style: TextStyle(
                    color: Colors.white54,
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
        color: const Color(0xFF252526),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Colors.white70,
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
