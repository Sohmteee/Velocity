import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';
import 'package:velocity/features/diff_viewer/domain/models/diff_line.dart';
import 'package:velocity/features/diff_viewer/domain/utils/diff_parser.dart';

/// Screen to browse full commit history with search and diff viewing
class CommitHistoryScreen extends ConsumerStatefulWidget {
  final String projectPath;
  final String projectName;
  final VoidCallback? onBack;

  const CommitHistoryScreen({
    super.key,
    required this.projectPath,
    required this.projectName,
    this.onBack,
  });

  @override
  ConsumerState<CommitHistoryScreen> createState() =>
      _CommitHistoryScreenState();
}

class _CommitHistoryScreenState extends ConsumerState<CommitHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<Map<String, String>> _commits = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _expandedCommitHash;
  String? _expandedDiff;
  bool _isLoadingDiff = false;
  bool _unifiedCommitView = true;
  final Set<String> _collapsedFiles = {};

  static const int _pageSize = 50;

  @override
  void initState() {
    super.initState();
    _loadCommits();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadCommits({bool refresh = false}) async {
    if (refresh) {
      setState(() {
        _commits = [];
        _hasMore = true;
        _isLoading = true;
      });
    }

    final gitService = ref.read(gitServiceProvider);
    final commits = await gitService.getCommitHistory(
      widget.projectPath,
      limit: _pageSize,
      skip: 0,
      searchQuery: _searchController.text.isEmpty
          ? null
          : _searchController.text,
    );

    setState(() {
      _commits = commits;
      _isLoading = false;
      _hasMore = commits.length >= _pageSize;
    });
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;

    setState(() => _isLoadingMore = true);

    final gitService = ref.read(gitServiceProvider);
    final commits = await gitService.getCommitHistory(
      widget.projectPath,
      limit: _pageSize,
      skip: _commits.length,
      searchQuery: _searchController.text.isEmpty
          ? null
          : _searchController.text,
    );

    setState(() {
      _commits.addAll(commits);
      _isLoadingMore = false;
      _hasMore = commits.length >= _pageSize;
    });
  }

  Future<void> _toggleCommitExpansion(String hash) async {
    if (_expandedCommitHash == hash) {
      setState(() {
        _expandedCommitHash = null;
        _expandedDiff = null;
      });
      return;
    }

    setState(() {
      _expandedCommitHash = hash;
      _expandedDiff = null;
      _isLoadingDiff = true;
      _collapsedFiles.clear();
    });

    final gitService = ref.read(gitServiceProvider);
    final diff = await gitService.getCommitDiff(widget.projectPath, hash);

    if (mounted && _expandedCommitHash == hash) {
      setState(() {
        _expandedDiff = diff;
        _isLoadingDiff = false;
      });
    }
  }

  void _copyHash(String hash) {
    Clipboard.setData(ClipboardData(text: hash));
    SnackbarUtils.showSuccess(
      context,
      message: 'Copied $hash to clipboard',
      title: 'Copied',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header with back button
        Padding(
          padding: 16.padAll,
          child: Row(
            children: [
              IconButton(
                icon: Icon(
                  Iconsax.arrow_left_copy,
                  color: context.semanticColors.textPrimary,
                ),
                onPressed: widget.onBack,
                tooltip: 'Back to Overview',
              ),
              SizedBox(width: 8.w),
              Text(
                'Commit History',
                style: TextStyle(
                  color: context.semanticColors.textPrimary,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                widget.projectName,
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 14.sp,
                ),
              ),
            ],
          ),
        ),
        // Search bar
        Padding(
          padding: EdgeInsets.all(16.w),
          child: TextField(
            controller: _searchController,
            style: TextStyle(
              color: context.semanticColors.textPrimary,
              fontSize: 14.sp,
            ),
            decoration: InputDecoration(
              hintText: 'Search by message, author, or hash...',
              hintStyle: TextStyle(color: context.semanticColors.textSecondary),
              prefixIcon: Icon(
                Iconsax.search_normal_copy,
                color: context.semanticColors.textSecondary,
              ),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(
                        Iconsax.close_circle_copy,
                        color: context.semanticColors.textSecondary,
                      ),
                      onPressed: () {
                        _searchController.clear();
                        _loadCommits(refresh: true);
                      },
                    )
                  : null,
              filled: true,
              fillColor: context.semanticColors.cardBackground,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.r),
                borderSide: BorderSide(color: context.semanticColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.r),
                borderSide: BorderSide(color: context.semanticColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.r),
                borderSide: BorderSide(color: context.semanticColors.primary),
              ),
            ),
            onSubmitted: (_) => _loadCommits(refresh: true),
            onChanged: (value) {
              setState(() {}); // Rebuild to show/hide clear button
            },
          ),
        ),

        // Commit count
        Padding(
          padding: 24.padH,
          child: Row(
            children: [
              Text(
                _isLoading
                    ? 'Loading...'
                    : '${_commits.length}${_hasMore ? '+' : ''} commits',
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 12.sp,
                ),
              ),
              const Spacer(),
              if (_searchController.text.isNotEmpty)
                Text(
                  'Filtered by: "${_searchController.text}"',
                  style: TextStyle(
                    color: context.semanticColors.primary,
                    fontSize: 12.sp,
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 8.h),

        // Commits list
        Expanded(
          child: _isLoading
              ? Center(
                  child: CircularProgressIndicator(
                    color: context.semanticColors.primary,
                  ),
                )
              : _commits.isEmpty
              ? Center(
                  child: Text(
                    _searchController.text.isNotEmpty
                        ? 'No commits match your search'
                        : 'No commits found',
                    style: TextStyle(
                      color: context.semanticColors.textSecondary,
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: 24.padH,
                  itemCount: _commits.length + (_hasMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == _commits.length) {
                      return _buildLoadMoreButton();
                    }
                    return _buildCommitItem(_commits[index]);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildLoadMoreButton() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 16.h),
      child: Center(
        child: _isLoadingMore
            ? CircularProgressIndicator(color: context.semanticColors.primary)
            : TextButton.icon(
                onPressed: _loadMore,
                icon: Icon(
                  Iconsax.arrow_down_1_copy,
                  color: context.semanticColors.primary,
                ),
                label: Text(
                  'Load More',
                  style: TextStyle(color: context.semanticColors.primary),
                ),
              ),
      ),
    );
  }

  Widget _buildCommitItem(Map<String, String> commit) {
    final hash = commit['hash'] ?? '';
    final fullHash = commit['fullHash'] ?? hash;
    final message = commit['message'] ?? '';
    final author = commit['author'] ?? 'Unknown';
    final email = commit['email'] ?? '';

    // Resolve GitHub username via contributor map, then fall back to commit data
    final ghMap = ref.watch(githubContributorMapProvider(widget.projectPath)).value ?? {};
    final username = ghMap[author] ?? ghMap[email] ?? commit['username'] ?? author;
    final dateStr = commit['date'];
    final date = dateStr != null ? DateTime.tryParse(dateStr) : null;
    final isExpanded = _expandedCommitHash == fullHash;

    // Get first line for subject
    final lines = message.split('\n');
    final subject = lines.first;
    final hasBody = lines.length > 1;

    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      decoration: BoxDecoration(
        color: context.semanticColors.cardBackground,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(
          color: isExpanded
              ? context.semanticColors.primary.withOpacity(0.5)
              : context.semanticColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Commit header
          InkWell(
            onTap: () => _toggleCommitExpansion(fullHash),
            borderRadius: BorderRadius.circular(8.r),
            child: Padding(
              padding: EdgeInsets.all(12.w),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Expand icon
                  Icon(
                    isExpanded ? Iconsax.arrow_up_2_copy : Iconsax.arrow_down_1_copy,
                    size: 20.sp,
                    color: context.semanticColors.textSecondary,
                  ),
                  SizedBox(width: 8.w),
                  // Avatar
                  CircleAvatar(
                    radius: 16.r,
                    backgroundColor: Colors.grey[800],
                    foregroundImage: NetworkImage(
                      'https://github.com/$username.png?s=64',
                    ),
                    onForegroundImageError: (_, _) {},
                    child: Text(
                      author.substring(0, 1).toUpperCase(),
                      style: TextStyle(color: Colors.white, fontSize: 12.sp),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  // Commit info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                subject,
                                style: TextStyle(
                                  color: context.semanticColors.textPrimary,
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (hasBody)
                              Padding(
                                padding: EdgeInsets.only(left: 8.w),
                                child: Icon(
                                  Iconsax.document_text_copy,
                                  size: 14.sp,
                                  color: context.semanticColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: 4.h),
                        Row(
                          children: [
                            // Hash (clickable to copy)
                            InkWell(
                              onTap: () => _copyHash(fullHash),
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6.w,
                                  vertical: 2.h,
                                ),
                                decoration: BoxDecoration(
                                  color: context.semanticColors.primary
                                      .withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4.r),
                                ),
                                child: Text(
                                  hash,
                                  style: TextStyle(
                                    color: context.semanticColors.primary,
                                    fontSize: 11.sp,
                                    fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: 8.w),
                            Text(
                              author,
                              style: TextStyle(
                                color: context.semanticColors.textSecondary,
                                fontSize: 12.sp,
                              ),
                            ),
                            Text(
                              ' • ',
                              style: TextStyle(
                                color: context.semanticColors.textSecondary,
                                fontSize: 12.sp,
                              ),
                            ),
                            Text(
                              date != null
                                  ? timeago.format(date.toLocal())
                                  : 'Unknown',
                              style: TextStyle(
                                color: context.semanticColors.textSecondary,
                                fontSize: 12.sp,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Expanded diff view
          if (isExpanded)
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: context.semanticColors.background,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(8.r),
                  bottomRight: Radius.circular(8.r),
                ),
              ),
              child: _isLoadingDiff
                  ? Padding(
                      padding: EdgeInsets.all(24.w),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: context.semanticColors.primary,
                        ),
                      ),
                    )
                  : _expandedDiff == null || _expandedDiff!.isEmpty
                  ? Padding(
                      padding: EdgeInsets.all(16.w),
                      child: Text(
                        'No changes in this commit',
                        style: TextStyle(
                          color: context.semanticColors.textSecondary,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    )
                  : _buildDiffView(_expandedDiff!),
            ),
        ],
      ),
    );
  }

  Widget _buildDiffView(String diff) {
    final colors = context.semanticColors;
    final fileDiffs = DiffParser.parseCommitDiff(diff);

    if (fileDiffs.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(16.w),
        child: Text(
          'No parseable changes',
          style: TextStyle(
            color: colors.textSecondary,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }

    // Total stats across all files
    final totalAdditions = fileDiffs.fold(0, (sum, f) => sum + f.additions);
    final totalDeletions = fileDiffs.fold(0, (sum, f) => sum + f.deletions);

    return Container(
      constraints: BoxConstraints(maxHeight: 500.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Stats bar + view toggle
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
            child: Row(
              children: [
                Text(
                  '${fileDiffs.length} ${fileDiffs.length == 1 ? 'file' : 'files'} changed',
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12.sp,
                  ),
                ),
                12.sW,
                Text(
                  '+$totalAdditions',
                  style: TextStyle(
                    color: Colors.green,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                8.sW,
                Text(
                  '-$totalDeletions',
                  style: TextStyle(
                    color: Colors.red,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                // View toggle
                _CommitDiffViewToggle(
                  isUnified: _unifiedCommitView,
                  onChanged: (v) => setState(() => _unifiedCommitView = v),
                  colors: colors,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.border),
          // File diffs
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: fileDiffs.length,
              itemBuilder: (context, index) {
                final fileDiff = fileDiffs[index];
                return _buildFileDiffSection(fileDiff, colors);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFileDiffSection(FileDiff fileDiff, SemanticThemeColors colors) {
    final fileName = fileDiff.filePath.split('/').last;
    final directory = fileDiff.filePath.contains('/')
        ? fileDiff.filePath.substring(
            0, fileDiff.filePath.lastIndexOf('/'))
        : '';
    final isCollapsed = _collapsedFiles.contains(fileDiff.filePath);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // File header
        InkWell(
          onTap: () {
            setState(() {
              if (isCollapsed) {
                _collapsedFiles.remove(fileDiff.filePath);
              } else {
                _collapsedFiles.add(fileDiff.filePath);
              }
            });
          },
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
            color: colors.hoverBackground.withOpacity(0.5),
            child: Row(
              children: [
                Icon(
                  isCollapsed
                      ? Iconsax.arrow_right_3_copy
                      : Iconsax.arrow_down_1_copy,
                  size: 14.sp,
                  color: colors.textSecondary,
                ),
                8.sW,
                Icon(
                  Iconsax.document_code_copy,
                  size: 14.sp,
                  color: colors.primary,
                ),
                8.sW,
                Flexible(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: fileName,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            fontFamily:
                                GoogleFonts.jetBrainsMono().fontFamily,
                          ),
                        ),
                        if (directory.isNotEmpty)
                          TextSpan(
                            text: '  $directory',
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 11.sp,
                              fontFamily:
                                  GoogleFonts.jetBrainsMono().fontFamily,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Spacer(),
                if (fileDiff.isNewFile)
                  _buildBadge('NEW', Colors.green, colors)
                else if (fileDiff.isDeletedFile)
                  _buildBadge('DELETED', Colors.red, colors)
                else if (fileDiff.isBinary)
                  _buildBadge('BINARY', colors.textSecondary, colors),
                if (!fileDiff.isBinary) ...[
                  8.sW,
                  Text(
                    '+${fileDiff.additions}',
                    style: TextStyle(
                      color: Colors.green,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                    ),
                  ),
                  6.sW,
                  Text(
                    '-${fileDiff.deletions}',
                    style: TextStyle(
                      color: Colors.red,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        // Diff content (collapsible)
        if (!isCollapsed && !fileDiff.isBinary && fileDiff.hunks.isNotEmpty)
          _unifiedCommitView
              ? _buildUnifiedFileDiff(fileDiff, colors)
              : _buildSplitFileDiff(fileDiff, colors),
        Divider(height: 1, color: colors.border),
      ],
    );
  }

  Widget _buildBadge(String label, Color color, SemanticThemeColors colors) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 1.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(4.r),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.sp,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildUnifiedFileDiff(FileDiff fileDiff, SemanticThemeColors colors) {
    final allLines = <DiffLine>[];
    for (final hunk in fileDiff.hunks) {
      allLines.addAll(hunk.lines);
    }

    return SizedBox(
      height: (allLines.length * 20.h).clamp(0, 300.h),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 2000,
          child: ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: allLines.length,
            itemExtent: 20.h,
            itemBuilder: (context, i) {
              final line = allLines[i];

              if (line.type == DiffLineType.hunkHeader) {
                return Container(
                  height: 20.h,
                  padding: EdgeInsets.only(left: 8.w),
                  color: colors.primary.withOpacity(0.08),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    line.content,
                    style: TextStyle(
                      fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                      fontSize: 11.sp,
                      color: colors.primary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                );
              }

              final bgColor = switch (line.type) {
                DiffLineType.addition => Colors.green.withOpacity(0.12),
                DiffLineType.deletion => Colors.red.withOpacity(0.12),
                _ => Colors.transparent,
              };
              final prefix = switch (line.type) {
                DiffLineType.addition => '+',
                DiffLineType.deletion => '-',
                _ => ' ',
              };
              final textColor = switch (line.type) {
                DiffLineType.addition => Colors.green,
                DiffLineType.deletion => Colors.red,
                _ => colors.textPrimary,
              };

              return Container(
                height: 20.h,
                color: bgColor,
                child: Row(
                  children: [
                    // Old line number
                    SizedBox(
                      width: 48.w,
                      child: Padding(
                        padding: EdgeInsets.only(right: 4.w),
                        child: Text(
                          line.oldLineNumber?.toString() ?? '',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontFamily:
                                GoogleFonts.jetBrainsMono().fontFamily,
                            fontSize: 11.sp,
                            color: colors.textSecondary.withOpacity(0.5),
                          ),
                        ),
                      ),
                    ),
                    // New line number
                    SizedBox(
                      width: 48.w,
                      child: Padding(
                        padding: EdgeInsets.only(right: 4.w),
                        child: Text(
                          line.newLineNumber?.toString() ?? '',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontFamily:
                                GoogleFonts.jetBrainsMono().fontFamily,
                            fontSize: 11.sp,
                            color: colors.textSecondary.withOpacity(0.5),
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 1,
                      color: colors.border.withOpacity(0.5),
                    ),
                    // Prefix (+/-)
                    SizedBox(
                      width: 16.w,
                      child: Text(
                        prefix,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily:
                              GoogleFonts.jetBrainsMono().fontFamily,
                          fontSize: 11.sp,
                          color: textColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        line.content,
                        style: TextStyle(
                          fontFamily:
                              GoogleFonts.jetBrainsMono().fontFamily,
                          fontSize: 11.sp,
                          color: textColor,
                          height: 1.4,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSplitFileDiff(FileDiff fileDiff, SemanticThemeColors colors) {
    final allRows = <(DiffLine?, DiffLine?)>[];
    for (final hunk in fileDiff.hunks) {
      allRows.addAll(DiffParser.toSideBySide(hunk));
    }

    return SizedBox(
      height: (allRows.length * 20.h).clamp(0, 300.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left pane (old)
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: 2000,
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: allRows.length,
                  itemExtent: 20.h,
                  itemBuilder: (context, i) {
                    final (left, _) = allRows[i];
                    return _buildSplitRow(left, isLeft: true, colors: colors);
                  },
                ),
              ),
            ),
          ),
          VerticalDivider(width: 1, color: colors.border),
          // Right pane (new)
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: 2000,
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: allRows.length,
                  itemExtent: 20.h,
                  itemBuilder: (context, i) {
                    final (_, right) = allRows[i];
                    return _buildSplitRow(
                      right,
                      isLeft: false,
                      colors: colors,
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSplitRow(
    DiffLine? line, {
    required bool isLeft,
    required SemanticThemeColors colors,
  }) {
    if (line == null) {
      return Container(
        height: 20.h,
        color: colors.hoverBackground.withOpacity(0.3),
      );
    }

    if (line.type == DiffLineType.hunkHeader) {
      return Container(
        height: 20.h,
        padding: EdgeInsets.only(left: 8.w),
        color: colors.primary.withOpacity(0.08),
        alignment: Alignment.centerLeft,
        child: Text(
          line.content,
          style: TextStyle(
            fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
            fontSize: 11.sp,
            color: colors.primary,
            fontStyle: FontStyle.italic,
          ),
          maxLines: 1,
          overflow: TextOverflow.clip,
        ),
      );
    }

    final lineNum = isLeft ? line.oldLineNumber : line.newLineNumber;
    final bgColor = switch (line.type) {
      DiffLineType.addition => Colors.green.withOpacity(0.12),
      DiffLineType.deletion => Colors.red.withOpacity(0.12),
      _ => Colors.transparent,
    };
    final textColor = switch (line.type) {
      DiffLineType.addition => Colors.green,
      DiffLineType.deletion => Colors.red,
      _ => colors.textPrimary,
    };

    return Container(
      height: 20.h,
      color: bgColor,
      child: Row(
        children: [
          SizedBox(
            width: 48.w,
            child: Padding(
              padding: EdgeInsets.only(right: 8.w),
              child: Text(
                lineNum?.toString() ?? '',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                  fontSize: 11.sp,
                  color: colors.textSecondary.withOpacity(0.5),
                ),
              ),
            ),
          ),
          Container(
            width: 1,
            color: colors.border.withOpacity(0.5),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              line.content,
              style: TextStyle(
                fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                fontSize: 11.sp,
                color: textColor,
                height: 1.4,
              ),
              maxLines: 1,
              overflow: TextOverflow.clip,
            ),
          ),
        ],
      ),
    );
  }
}

class _CommitDiffViewToggle extends StatelessWidget {
  final bool isUnified;
  final ValueChanged<bool> onChanged;
  final SemanticThemeColors colors;

  const _CommitDiffViewToggle({
    required this.isUnified,
    required this.onChanged,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.hoverBackground,
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: colors.border, width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ToggleBtn(
            label: 'Split',
            icon: Iconsax.slider_horizontal_copy,
            isActive: !isUnified,
            onTap: () => onChanged(false),
            colors: colors,
            isLeft: true,
          ),
          _ToggleBtn(
            label: 'Unified',
            icon: Iconsax.document_text_copy,
            isActive: isUnified,
            onTap: () => onChanged(true),
            colors: colors,
            isLeft: false,
          ),
        ],
      ),
    );
  }
}

class _ToggleBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;
  final SemanticThemeColors colors;
  final bool isLeft;

  const _ToggleBtn({
    required this.label,
    required this.icon,
    required this.isActive,
    required this.onTap,
    required this.colors,
    required this.isLeft,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
        decoration: BoxDecoration(
          color:
              isActive ? colors.primary.withOpacity(0.15) : Colors.transparent,
          borderRadius: BorderRadius.horizontal(
            left: isLeft ? Radius.circular(5.r) : Radius.zero,
            right: !isLeft ? Radius.circular(5.r) : Radius.zero,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 12.sp,
              color: isActive ? colors.primary : colors.textSecondary,
            ),
            SizedBox(width: 4.w),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.sp,
                color: isActive ? colors.primary : colors.textSecondary,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
