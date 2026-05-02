import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

enum _ActivityRange { month, quarter, year }

/// Full-screen repository statistics dashboard.
class RepoStatsScreen extends ConsumerStatefulWidget {
  final String projectPath;
  final String projectName;
  final VoidCallback? onBack;

  const RepoStatsScreen({
    super.key,
    required this.projectPath,
    required this.projectName,
    this.onBack,
  });

  @override
  ConsumerState<RepoStatsScreen> createState() => _RepoStatsScreenState();
}

class _RepoStatsScreenState extends ConsumerState<RepoStatsScreen> {
  _ActivityRange _activityRange = _ActivityRange.year;

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;

    // Watch all data
    final totalCommitsAsync = ref.watch(totalCommitCountProvider(widget.projectPath));
    final createdDateAsync = ref.watch(repoCreationDateProvider(widget.projectPath));
    final contributorsAsync = ref.watch(contributorStatsProvider(widget.projectPath));
    final ghMapAsync = ref.watch(githubContributorMapProvider(widget.projectPath));
    final activityAsync = ref.watch(commitActivityProvider(widget.projectPath));
    final branchListAsync = ref.watch(branchListProvider(widget.projectPath));
    final trackedFilesAsync = ref.watch(trackedFilesProvider(widget.projectPath));
    final mostChangedAsync = ref.watch(mostChangedFilesProvider(widget.projectPath));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
          child: Row(
            children: [
              IconButton(
                icon: Icon(
                  Iconsax.arrow_left_copy,
                  color: colors.textPrimary,
                ),
                onPressed: widget.onBack,
                tooltip: 'Back to Overview',
              ),
              12.sW,
              Icon(Iconsax.chart_copy, size: 22.sp, color: colors.primary),
              10.sW,
              Text(
                'Repository Statistics',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Text(
                widget.projectName,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 14.sp,
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: colors.border),

        // Content
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(24.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---- Overview cards row ----
                _buildOverviewCards(
                  colors,
                  totalCommits: totalCommitsAsync.value,
                  createdDate: createdDateAsync.value,
                  contributorCount: contributorsAsync.value?.length,
                  branchCount: _countBranches(branchListAsync.value),
                  fileCount: trackedFilesAsync.value?.length,
                ),
                24.sH,

                // ---- Two-column layout ----
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left column
                    Expanded(
                      flex: 3,
                      child: Column(
                        children: [
                          // Commit activity chart
                          _buildCard(
                            colors,
                            title: 'Commit Activity',
                            trailing: _buildRangeToggle(colors),
                            child: SizedBox(
                              height: 200.h,
                              child: activityAsync.when(
                                skipLoadingOnRefresh: true,
                                skipLoadingOnReload: true,
                                loading: () => Center(
                                  child: CircularProgressIndicator(
                                    color: colors.primary,
                                  ),
                                ),
                                error: (_, _) => _buildErrorState(colors),
                                data: (activity) =>
                                    _buildActivityChart(activity, colors),
                              ),
                            ),
                          ),
                          20.sH,
                          // Language breakdown
                          _buildCard(
                            colors,
                            title: 'Language Breakdown',
                            child: trackedFilesAsync.when(
                              skipLoadingOnRefresh: true,
                              skipLoadingOnReload: true,
                              loading: () => SizedBox(
                                height: 100.h,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: colors.primary,
                                  ),
                                ),
                              ),
                              error: (_, _) => _buildErrorState(colors),
                              data: (files) =>
                                  _buildLanguageBreakdown(files, colors),
                            ),
                          ),
                        ],
                      ),
                    ),
                    20.sW,
                    // Right column
                    Expanded(
                      flex: 2,
                      child: Column(
                        children: [
                          // Top contributors
                          _buildCard(
                            colors,
                            title: 'Top Contributors',
                            child: contributorsAsync.when(
                              skipLoadingOnRefresh: true,
                              skipLoadingOnReload: true,
                              loading: () => SizedBox(
                                height: 100.h,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: colors.primary,
                                  ),
                                ),
                              ),
                              error: (_, _) => _buildErrorState(colors),
                              data: (contributors) =>
                                  _buildContributorsList(
                                    contributors,
                                    colors,
                                    ghUsernameMap: ghMapAsync.value ?? {},
                                  ),
                            ),
                          ),
                          20.sH,
                          // Most changed files
                          _buildCard(
                            colors,
                            title: 'Most Active Files',
                            child: mostChangedAsync.when(
                              skipLoadingOnRefresh: true,
                              skipLoadingOnReload: true,
                              loading: () => SizedBox(
                                height: 100.h,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: colors.primary,
                                  ),
                                ),
                              ),
                              error: (_, _) => _buildErrorState(colors),
                              data: (files) =>
                                  _buildMostChangedFiles(files, colors),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---- Overview cards ----

  Widget _buildOverviewCards(
    SemanticThemeColors colors, {
    int? totalCommits,
    DateTime? createdDate,
    int? contributorCount,
    int? branchCount,
    int? fileCount,
  }) {
    return Row(
      children: [
        _buildStatCard(
          colors,
          icon: Iconsax.code_circle_copy,
          label: 'Commits',
          value: totalCommits != null ? _formatNumber(totalCommits) : '...',
          color: colors.primary,
        ),
        12.sW,
        _buildStatCard(
          colors,
          icon: Iconsax.people_copy,
          label: 'Contributors',
          value: contributorCount?.toString() ?? '...',
          color: Colors.teal,
        ),
        12.sW,
        _buildStatCard(
          colors,
          icon: Iconsax.hierarchy_copy,
          label: 'Branches',
          value: branchCount?.toString() ?? '...',
          color: Colors.purple,
        ),
        12.sW,
        _buildStatCard(
          colors,
          icon: Iconsax.document_code_copy,
          label: 'Files',
          value: fileCount != null ? _formatNumber(fileCount) : '...',
          color: Colors.orange,
        ),
        12.sW,
        _buildStatCard(
          colors,
          icon: Iconsax.calendar_1_copy,
          label: 'Age',
          value: createdDate != null ? timeago.format(createdDate) : '...',
          color: Colors.blue,
        ),
      ],
    );
  }

  Widget _buildStatCard(
    SemanticThemeColors colors, {
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: colors.cardBackground.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Icon(icon, size: 18.sp, color: color),
            ),
            12.sH,
            Text(
              value,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
            4.sH,
            Text(
              label,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Shared card wrapper ----

  Widget _buildCard(
    SemanticThemeColors colors, {
    required String title,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: colors.cardBackground.withOpacity(0.5),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (trailing != null) trailing,
            ],
          ),
          16.sH,
          child,
        ],
      ),
    );
  }

  Widget _buildErrorState(SemanticThemeColors colors) {
    return Center(
      child: Text(
        'Failed to load data',
        style: TextStyle(color: colors.textSecondary, fontSize: 12.sp),
      ),
    );
  }

  // ---- Activity chart ----

  Widget _buildRangeToggle(SemanticThemeColors colors) {
    return Container(
      decoration: BoxDecoration(
        color: colors.hoverBackground,
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: colors.border, width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: _ActivityRange.values.map((range) {
          final isActive = _activityRange == range;
          final label = switch (range) {
            _ActivityRange.month => '1M',
            _ActivityRange.quarter => '3M',
            _ActivityRange.year => '1Y',
          };
          return GestureDetector(
            onTap: () => setState(() => _activityRange = range),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: isActive
                    ? colors.primary.withOpacity(0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(5.r),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.sp,
                  color: isActive ? colors.primary : colors.textSecondary,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildActivityChart(Map<String, int> activityRaw, SemanticThemeColors colors) {
    if (activityRaw.isEmpty) {
      return Center(
        child: Text(
          'No commit activity data',
          style: TextStyle(color: colors.textSecondary, fontSize: 12.sp),
        ),
      );
    }

    // Determine date range
    final now = DateTime.now();
    final daysBack = switch (_activityRange) {
      _ActivityRange.month => 30,
      _ActivityRange.quarter => 90,
      _ActivityRange.year => 365,
    };
    final startDate = now.subtract(Duration(days: daysBack));

    // Build weekly buckets
    final weekCount = (daysBack / 7).ceil();
    final buckets = List<int>.filled(weekCount, 0);
    final bucketLabels = <String>[];

    for (int w = 0; w < weekCount; w++) {
      final weekStart = startDate.add(Duration(days: w * 7));
      final weekEnd = weekStart.add(const Duration(days: 7));

      for (final entry in activityRaw.entries) {
        final date = DateTime.tryParse(entry.key);
        if (date != null && !date.isBefore(weekStart) && date.isBefore(weekEnd)) {
          buckets[w] += entry.value;
        }
      }

      bucketLabels.add(
        '${weekStart.month}/${weekStart.day}',
      );
    }

    final maxVal = buckets.reduce((a, b) => a > b ? a : b);
    final effectiveMax = maxVal == 0 ? 4 : ((maxVal / 4).ceil() * 4);

    // Reserve space for x-axis labels below bars
    final labelAreaHeight = 18.h; // 4.h spacing + ~14.h text

    return LayoutBuilder(
      builder: (context, constraints) {
        final chartWidth = constraints.maxWidth - 40.w; // leave room for y labels
        final barWidth = (chartWidth / weekCount) - 2;
        final totalHeight = 180.h;
        final barAreaHeight = totalHeight - labelAreaHeight;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Y-axis labels — only spans bar area, not the label row
            SizedBox(
              width: 36.w,
              height: totalHeight,
              child: Column(
                children: [
                  SizedBox(
                    height: barAreaHeight,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('$effectiveMax', style: _axisLabelStyle(colors)),
                        Text('${effectiveMax ~/ 2}', style: _axisLabelStyle(colors)),
                        Text('0', style: _axisLabelStyle(colors)),
                      ],
                    ),
                  ),
                  SizedBox(height: labelAreaHeight),
                ],
              ),
            ),
            4.sW,
            // Bars
            Expanded(
              child: SizedBox(
                height: totalHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(weekCount, (i) {
                    final fraction = maxVal == 0 ? 0.0 : buckets[i] / effectiveMax;
                    final barHeight = (barAreaHeight * fraction).clamp(0.0, barAreaHeight);

                    // Show label for first, last, and every ~4th bar
                    final showLabel = i == 0 ||
                        i == weekCount - 1 ||
                        (weekCount > 8 && i % (weekCount ~/ 5) == 0);

                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 1.w),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Tooltip(
                              message: '${buckets[i]} commits\n${bucketLabels[i]}',
                              child: Container(
                                width: barWidth.clamp(2, 20),
                                height: barHeight > 0 ? barHeight : 2.h,
                                decoration: BoxDecoration(
                                  color: buckets[i] > 0
                                      ? colors.primary
                                      : colors.border,
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(2.r),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              height: labelAreaHeight,
                              child: showLabel
                                  ? Align(
                                      alignment: Alignment.bottomCenter,
                                      child: Text(
                                        bucketLabels[i],
                                        style: _axisLabelStyle(colors),
                                        maxLines: 1,
                                        overflow: TextOverflow.clip,
                                      ),
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  TextStyle _axisLabelStyle(SemanticThemeColors colors) {
    return TextStyle(
      color: colors.textSecondary.withOpacity(0.6),
      fontSize: 10.sp,
      fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
    );
  }

  // ---- Language breakdown ----

  static const _languageColors = <String, Color>{
    'Dart': Color(0xFF00B4AB),
    'JavaScript': Color(0xFFF1E05A),
    'TypeScript': Color(0xFF3178C6),
    'Python': Color(0xFF3572A5),
    'Java': Color(0xFFB07219),
    'Kotlin': Color(0xFFA97BFF),
    'Swift': Color(0xFFFA7343),
    'Go': Color(0xFF00ADD8),
    'Rust': Color(0xFFDEA584),
    'C': Color(0xFF555555),
    'C++': Color(0xFFF34B7D),
    'C#': Color(0xFF178600),
    'Ruby': Color(0xFF701516),
    'PHP': Color(0xFF4F5D95),
    'HTML': Color(0xFFE34C26),
    'CSS': Color(0xFF563D7C),
    'YAML': Color(0xFFCB171E),
    'JSON': Color(0xFF8BC34A),
    'Markdown': Color(0xFF083FA1),
    'XML': Color(0xFF0060AC),
    'Shell': Color(0xFF89E051),
    'SQL': Color(0xFFE38C00),
    'SVG': Color(0xFFFF9900),
  };

  static const _extToLanguage = <String, String>{
    'dart': 'Dart',
    'js': 'JavaScript',
    'jsx': 'JavaScript',
    'ts': 'TypeScript',
    'tsx': 'TypeScript',
    'py': 'Python',
    'java': 'Java',
    'kt': 'Kotlin',
    'kts': 'Kotlin',
    'swift': 'Swift',
    'go': 'Go',
    'rs': 'Rust',
    'c': 'C',
    'h': 'C',
    'cpp': 'C++',
    'hpp': 'C++',
    'cc': 'C++',
    'cs': 'C#',
    'rb': 'Ruby',
    'php': 'PHP',
    'html': 'HTML',
    'htm': 'HTML',
    'css': 'CSS',
    'scss': 'CSS',
    'yaml': 'YAML',
    'yml': 'YAML',
    'json': 'JSON',
    'md': 'Markdown',
    'xml': 'XML',
    'sh': 'Shell',
    'bash': 'Shell',
    'sql': 'SQL',
    'svg': 'SVG',
  };

  Widget _buildLanguageBreakdown(List<String> files, SemanticThemeColors colors) {
    if (files.isEmpty) {
      return Center(
        child: Text(
          'No files tracked',
          style: TextStyle(color: colors.textSecondary, fontSize: 12.sp),
        ),
      );
    }

    // Count files per language
    final langCounts = <String, int>{};
    int otherCount = 0;

    for (final file in files) {
      final ext = file.contains('.') ? file.split('.').last.toLowerCase() : '';
      final lang = _extToLanguage[ext];
      if (lang != null) {
        langCounts[lang] = (langCounts[lang] ?? 0) + 1;
      } else if (ext.isNotEmpty) {
        otherCount++;
      }
    }

    if (otherCount > 0) langCounts['Other'] = otherCount;

    // Sort by count descending
    final sorted = langCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final total = sorted.fold(0, (sum, e) => sum + e.value);
    final topEntries = sorted.take(8).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Stacked horizontal bar
        ClipRRect(
          borderRadius: BorderRadius.circular(4.r),
          child: SizedBox(
            height: 12.h,
            child: Row(
              children: topEntries.map((entry) {
                final fraction = entry.value / total;
                final color = _languageColors[entry.key] ??
                    colors.textSecondary.withOpacity(0.5);
                return Flexible(
                  flex: (fraction * 1000).round(),
                  child: Container(color: color),
                );
              }).toList(),
            ),
          ),
        ),
        16.sH,
        // Legend
        Wrap(
          spacing: 16.w,
          runSpacing: 8.h,
          children: topEntries.map((entry) {
            final pct = (entry.value / total * 100).toStringAsFixed(1);
            final color = _languageColors[entry.key] ??
                colors.textSecondary.withOpacity(0.5);
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10.w,
                  height: 10.w,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                6.sW,
                Text(
                  '${entry.key}  $pct%',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 12.sp,
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ],
    );
  }

  // ---- Contributors ----

  Widget _buildContributorsList(
    List<Map<String, String>> contributors,
    SemanticThemeColors colors, {
    Map<String, String> ghUsernameMap = const {},
  }) {
    if (contributors.isEmpty) {
      return Center(
        child: Text(
          'No contributors found',
          style: TextStyle(color: colors.textSecondary, fontSize: 12.sp),
        ),
      );
    }

    final totalCommits = contributors.fold(
      0,
      (sum, c) => sum + (int.tryParse(c['commits'] ?? '0') ?? 0),
    );
    final topContributors = contributors.take(10).toList();

    return Column(
      children: topContributors.asMap().entries.map((entry) {
        final index = entry.key;
        final contributor = entry.value;
        final name = contributor['name'] ?? 'Unknown';
        final email = contributor['email'] ?? '';
        final commits = int.tryParse(contributor['commits'] ?? '0') ?? 0;
        final fraction = totalCommits > 0 ? commits / totalCommits : 0.0;

        // Resolve GitHub username: map → noreply email → display name as last resort
        final username = ghUsernameMap[name]
            ?? ghUsernameMap[email]
            ?? (email.contains('@users.noreply.github.com')
                ? email.split('@').first.replaceAll(RegExp(r'^\d+\+'), '')
                : name);

        return Padding(
          padding: EdgeInsets.only(bottom: index < topContributors.length - 1 ? 10.h : 0),
          child: Row(
            children: [
              // Rank
              SizedBox(
                width: 20.w,
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 11.sp,
                    fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                  ),
                ),
              ),
              // Avatar
              CircleAvatar(
                radius: 14.r,
                backgroundColor: Colors.grey[800],
                foregroundImage: NetworkImage(
                  'https://github.com/$username.png?s=56',
                ),
                onForegroundImageError: (_, _) {},
                child: Text(
                  name.substring(0, 1).toUpperCase(),
                  style: TextStyle(color: Colors.white, fontSize: 10.sp),
                ),
              ),
              10.sW,
              // Name + bar
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    4.sH,
                    // Progress bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2.r),
                      child: SizedBox(
                        height: 4.h,
                        child: LinearProgressIndicator(
                          value: fraction,
                          backgroundColor: colors.border,
                          valueColor: AlwaysStoppedAnimation(
                            colors.primary.withOpacity(0.8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              12.sW,
              // Commit count
              Text(
                '$commits',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ---- Most changed files ----

  Widget _buildMostChangedFiles(
    List<Map<String, String>> files,
    SemanticThemeColors colors,
  ) {
    if (files.isEmpty) {
      return Center(
        child: Text(
          'No data available',
          style: TextStyle(color: colors.textSecondary, fontSize: 12.sp),
        ),
      );
    }

    final topFiles = files.take(10).toList();
    final maxChanges = int.tryParse(topFiles.first['changes'] ?? '0') ?? 1;

    return Column(
      children: topFiles.asMap().entries.map((entry) {
        final index = entry.key;
        final file = entry.value;
        final filePath = file['file'] ?? '';
        final changes = int.tryParse(file['changes'] ?? '0') ?? 0;
        final fileName = filePath.split('/').last;
        final directory = filePath.contains('/')
            ? filePath.substring(0, filePath.lastIndexOf('/'))
            : '';
        final fraction = changes / maxChanges;

        return Padding(
          padding: EdgeInsets.only(bottom: index < topFiles.length - 1 ? 8.h : 0),
          child: Row(
            children: [
              // File info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fileName,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (directory.isNotEmpty)
                      Text(
                        directory,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 10.sp,
                          fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              12.sW,
              // Bar + count
              SizedBox(
                width: 100.w,
                child: Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2.r),
                        child: SizedBox(
                          height: 4.h,
                          child: LinearProgressIndicator(
                            value: fraction,
                            backgroundColor: colors.border,
                            valueColor:
                                AlwaysStoppedAnimation(Colors.amber.withOpacity(0.8)),
                          ),
                        ),
                      ),
                    ),
                    8.sW,
                    Text(
                      '$changes',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 11.sp,
                        fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ---- Helpers ----

  int _countBranches(Map<String, List<String>>? branchMap) {
    if (branchMap == null) return 0;
    final local = branchMap['local']?.length ?? 0;
    final remote = branchMap['remote']?.length ?? 0;
    return local + remote;
  }

  String _formatNumber(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }
}
