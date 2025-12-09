import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

/// Screen to browse full commit history with search and diff viewing
class CommitHistoryScreen extends ConsumerStatefulWidget {
  final String projectPath;
  final String projectName;

  const CommitHistoryScreen({
    super.key,
    required this.projectPath,
    required this.projectName,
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied $hash'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.semanticColors.background,
      appBar: AppBar(
        backgroundColor: context.semanticColors.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: context.semanticColors.textPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Commit History',
          style: TextStyle(
            color: context.semanticColors.textPrimary,
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: false,
        actions: [
          Padding(
            padding: EdgeInsets.only(right: 16.w),
            child: Text(
              widget.projectName,
              style: TextStyle(
                color: context.semanticColors.textSecondary,
                fontSize: 14.sp,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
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
                hintStyle: TextStyle(
                  color: context.semanticColors.textSecondary,
                ),
                prefixIcon: Icon(
                  Icons.search,
                  color: context.semanticColors.textSecondary,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.clear,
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
            padding: EdgeInsets.symmetric(horizontal: 16.w),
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
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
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
      ),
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
                  Icons.expand_more,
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
    final username = commit['username'] ?? author;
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
                    isExpanded ? Icons.expand_less : Icons.expand_more,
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
                    onForegroundImageError: (_, __) {},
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
                                  Icons.notes,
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
                                    fontFamily: 'monospace',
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
    final lines = diff.split('\n');

    return Container(
      constraints: BoxConstraints(maxHeight: 400.h),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(12.w),
        child: SelectableText.rich(
          TextSpan(
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.sp,
              height: 1.4,
            ),
            children: lines.map((line) {
              Color color;
              if (line.startsWith('+') && !line.startsWith('+++')) {
                color = Colors.green;
              } else if (line.startsWith('-') && !line.startsWith('---')) {
                color = Colors.red;
              } else if (line.startsWith('@@')) {
                color = Colors.cyan;
              } else if (line.startsWith('diff ') ||
                  line.startsWith('index ') ||
                  line.startsWith('---') ||
                  line.startsWith('+++')) {
                color = context.semanticColors.textSecondary;
              } else {
                color = context.semanticColors.textPrimary;
              }
              return TextSpan(
                text: '$line\n',
                style: TextStyle(color: color),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
