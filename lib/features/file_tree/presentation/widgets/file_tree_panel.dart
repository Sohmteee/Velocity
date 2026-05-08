import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/blame/presentation/widgets/blame_view.dart';
import 'package:velocity/features/diff_viewer/presentation/widgets/side_by_side_diff_view.dart';
import 'package:velocity/features/file_tree/domain/models/file_tree_node.dart';
import 'package:velocity/features/file_tree/presentation/providers/file_tree_providers.dart';

/// A file explorer panel showing the repo's file tree with git status indicators.
class FileTreePanel extends ConsumerStatefulWidget {
  final String projectPath;
  final VoidCallback onClose;

  const FileTreePanel({
    super.key,
    required this.projectPath,
    required this.onClose,
  });

  @override
  ConsumerState<FileTreePanel> createState() => _FileTreePanelState();
}

class _FileTreePanelState extends ConsumerState<FileTreePanel> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _showOnlyChanged = false;

  // Track expanded state across rebuilds
  final Set<String> _expandedPaths = {''}; // root is always expanded

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final treeAsync = ref.watch(fileTreeProvider(widget.projectPath));

    return Container(
      width: 280.w,
      decoration: BoxDecoration(
        color: colors.cardBackground,
        border: Border(
          right: BorderSide(color: colors.border),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          _buildHeader(colors),
          Divider(height: 1, color: colors.border),
          // Search
          _buildSearchBar(colors),
          Divider(height: 1, color: colors.border),
          // Filter toggle
          _buildFilterBar(colors),
          Divider(height: 1, color: colors.border),
          // Tree — show previous data while refreshing to avoid flicker
          Expanded(
            child: treeAsync.when(
              skipLoadingOnRefresh: true,
              skipLoadingOnReload: true,
              loading: () => Center(
                child: CircularProgressIndicator(color: colors.primary),
              ),
              error: (e, _) => Center(
                child: Padding(
                  padding: 16.padAll,
                  child: Text(
                    'Failed to load file tree',
                    style: TextStyle(color: colors.textSecondary, fontSize: 12.sp),
                  ),
                ),
              ),
              data: (root) => _buildTree(root, colors),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(SemanticThemeColors colors) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      child: Row(
        children: [
          Icon(
            Iconsax.folder_2_copy,
            size: 16.sp,
            color: colors.primary,
          ),
          8.sW,
          Text(
            'Explorer',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          // Collapse all button
          _buildIconAction(
            icon: Iconsax.arrow_down_1_copy,
            tooltip: 'Collapse All',
            colors: colors,
            onTap: () {
              setState(() {
                _expandedPaths.clear();
                _expandedPaths.add(''); // keep root expanded
              });
            },
          ),
          4.sW,
          // Refresh
          _buildIconAction(
            icon: Iconsax.refresh_copy,
            tooltip: 'Refresh',
            colors: colors,
            onTap: () {
              ref.invalidate(trackedFilesProvider(widget.projectPath));
              ref.invalidate(projectStatusProvider(widget.projectPath));
            },
          ),
          4.sW,
          // Close panel
          _buildIconAction(
            icon: Iconsax.close_circle_copy,
            tooltip: 'Close Explorer',
            colors: colors,
            onTap: widget.onClose,
          ),
        ],
      ),
    );
  }

  Widget _buildIconAction({
    required IconData icon,
    required String tooltip,
    required SemanticThemeColors colors,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4.r),
        child: Padding(
          padding: EdgeInsets.all(4.w),
          child: Icon(icon, size: 14.sp, color: colors.textSecondary),
        ),
      ),
    );
  }

  Widget _buildSearchBar(SemanticThemeColors colors) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
      child: SizedBox(
        height: 28.h,
        child: TextField(
          controller: _searchController,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 12.sp,
            fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
          ),
          decoration: InputDecoration(
            hintText: 'Filter files...',
            hintStyle: TextStyle(
              color: colors.textSecondary,
              fontSize: 12.sp,
            ),
            prefixIcon: Padding(
              padding: EdgeInsets.all(6.w),
              child: Icon(
                Iconsax.search_normal_copy,
                size: 14.sp,
                color: colors.textSecondary,
              ),
            ),
            prefixIconConstraints: BoxConstraints(maxWidth: 28.w),
            suffixIcon: _searchQuery.isNotEmpty
                ? GestureDetector(
                    onTap: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    child: Icon(
                      Iconsax.close_circle_copy,
                      size: 14.sp,
                      color: colors.textSecondary,
                    ),
                  )
                : null,
            suffixIconConstraints: BoxConstraints(maxWidth: 28.w),
            filled: true,
            fillColor: colors.background,
            contentPadding: EdgeInsets.symmetric(horizontal: 8.w),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6.r),
              borderSide: BorderSide(color: colors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6.r),
              borderSide: BorderSide(color: colors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6.r),
              borderSide: BorderSide(color: colors.primary),
            ),
          ),
          onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
        ),
      ),
    );
  }

  Widget _buildFilterBar(SemanticThemeColors colors) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => setState(() => _showOnlyChanged = !_showOnlyChanged),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
              decoration: BoxDecoration(
                color: _showOnlyChanged
                    ? colors.primary.withOpacity(0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(4.r),
                border: Border.all(
                  color: _showOnlyChanged ? colors.primary : colors.border,
                  width: 0.5,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Iconsax.filter_copy,
                    size: 12.sp,
                    color: _showOnlyChanged ? colors.primary : colors.textSecondary,
                  ),
                  4.sW,
                  Text(
                    'Changed Only',
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: _showOnlyChanged ? colors.primary : colors.textSecondary,
                      fontWeight: _showOnlyChanged ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTree(FileTreeNode root, SemanticThemeColors colors) {
    final visibleChildren = _filterNodes(root.children);
    if (visibleChildren.isEmpty) {
      return Center(
        child: Padding(
          padding: 16.padAll,
          child: Text(
            _searchQuery.isNotEmpty
                ? 'No files match "$_searchQuery"'
                : _showOnlyChanged
                    ? 'No changed files'
                    : 'No files found',
            style: TextStyle(color: colors.textSecondary, fontSize: 12.sp),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      itemCount: visibleChildren.length,
      itemBuilder: (context, index) {
        return _buildNodeWidget(visibleChildren[index], colors, depth: 0);
      },
    );
  }

  List<FileTreeNode> _filterNodes(List<FileTreeNode> nodes) {
    final result = <FileTreeNode>[];

    for (final node in nodes) {
      if (_showOnlyChanged && !node.hasChanges && !node.hasDescendantChanges) {
        continue;
      }

      if (_searchQuery.isNotEmpty) {
        if (node.isDirectory) {
          // Show directory if any child matches
          final filteredChildren = _filterNodes(node.children);
          if (filteredChildren.isNotEmpty) {
            result.add(node);
          }
        } else {
          if (node.name.toLowerCase().contains(_searchQuery) ||
              node.path.toLowerCase().contains(_searchQuery)) {
            result.add(node);
          }
        }
      } else {
        result.add(node);
      }
    }

    return result;
  }

  Widget _buildNodeWidget(FileTreeNode node, SemanticThemeColors colors, {required int depth}) {
    if (node.isDirectory) {
      return _buildDirectoryNode(node, colors, depth: depth);
    }
    return _buildFileNode(node, colors, depth: depth);
  }

  Widget _buildDirectoryNode(FileTreeNode node, SemanticThemeColors colors, {required int depth}) {
    final isExpanded = _expandedPaths.contains(node.path);
    final children = _filterNodes(node.children);
    final changedCount = node.changedFileCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () {
            setState(() {
              if (isExpanded) {
                _expandedPaths.remove(node.path);
              } else {
                _expandedPaths.add(node.path);
              }
            });
          },
          child: Container(
            height: 26.h,
            padding: EdgeInsets.only(left: (12 + depth * 16).toDouble().w, right: 8.w),
            child: Row(
              children: [
                Icon(
                  isExpanded ? Iconsax.arrow_down_1_copy : Iconsax.arrow_right_3_copy,
                  size: 12.sp,
                  color: colors.textSecondary,
                ),
                6.sW,
                SvgPicture.asset(
                  isExpanded ? 'assets/svg/folder-open.svg' : 'assets/svg/folder.svg',
                  width: 14.sp,
                  height: 14.sp,
                  colorFilter: ColorFilter.mode(
                    node.hasDescendantChanges ? Colors.amber : colors.textSecondary,
                    BlendMode.srcIn,
                  ),
                ),
                6.sW,
                Expanded(
                  child: Text(
                    node.name,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (changedCount > 0)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Text(
                      '$changedCount',
                      style: TextStyle(
                        color: Colors.amber,
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (isExpanded)
          ...children.map(
            (child) => _buildNodeWidget(child, colors, depth: depth + 1),
          ),
      ],
    );
  }

  Widget _buildFileNode(FileTreeNode node, SemanticThemeColors colors, {required int depth}) {
    final statusColor = _getStatusColor(node.displayStatus);
    final statusLabel = _getStatusLabel(node.displayStatus);
    final hasChanges = node.hasChanges;

    return InkWell(
      onTap: hasChanges ? () => _openFileDiff(node) : null,
      onSecondaryTapDown: (details) =>
          _showFileContextMenu(context, node, details.globalPosition),
      child: Container(
        height: 26.h,
        padding: EdgeInsets.only(left: (12 + depth * 16 + 18).toDouble().w, right: 8.w),
        child: Row(
          children: [
            // File icon
            _buildFileIcon(node.name, colors, statusColor: statusColor),
            6.sW,
            // File name
            Expanded(
              child: Text(
                node.name,
                style: TextStyle(
                  color: hasChanges ? statusColor : colors.textPrimary,
                  fontSize: 12.sp,
                  fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Status indicator
            if (hasChanges)
              Container(
                width: 16.w,
                alignment: Alignment.center,
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileIcon(String fileName, SemanticThemeColors colors, {Color? statusColor}) {
    // Determine icon based on file extension
    final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
    final isCode = const {
      'dart', 'js', 'ts', 'jsx', 'tsx', 'py', 'java', 'kt', 'swift',
      'go', 'rs', 'c', 'cpp', 'h', 'cs', 'rb', 'php', 'html', 'css',
      'yaml', 'yml', 'json', 'toml', 'xml',
    }.contains(ext);

    return SvgPicture.asset(
      isCode ? 'assets/svg/code-simple.svg' : 'assets/svg/file-edit.svg',
      width: 14.sp,
      height: 14.sp,
      colorFilter: ColorFilter.mode(
        statusColor ?? colors.textSecondary,
        BlendMode.srcIn,
      ),
    );
  }

  Color _getStatusColor(GitFileStatus status) {
    return switch (status) {
      GitFileStatus.modified => Colors.amber,
      GitFileStatus.added => Colors.green,
      GitFileStatus.deleted => Colors.red,
      GitFileStatus.renamed => Colors.blue,
      GitFileStatus.untracked => Colors.green,
      GitFileStatus.clean => Colors.grey,
    };
  }

  String _getStatusLabel(GitFileStatus status) {
    return switch (status) {
      GitFileStatus.modified => 'M',
      GitFileStatus.added => 'A',
      GitFileStatus.deleted => 'D',
      GitFileStatus.renamed => 'R',
      GitFileStatus.untracked => 'U',
      GitFileStatus.clean => '',
    };
  }

  void _openFileDiff(FileTreeNode node) {
    final isStaged = node.stagedStatus != GitFileStatus.clean &&
        node.unstagedStatus == GitFileStatus.clean;

    showDialog(
      context: context,
      builder: (context) => SideBySideDiffView(
        repoPath: widget.projectPath,
        filePath: node.path,
        staged: isStaged,
        isNewFile: node.displayStatus == GitFileStatus.added ||
            node.displayStatus == GitFileStatus.untracked,
        isDeleted: node.displayStatus == GitFileStatus.deleted,
      ),
    );
  }

  /// Shows the right-click context menu for a file row at [position] in
  /// global coords. Items: View diff (when applicable), Blame, Show in folder.
  Future<void> _showFileContextMenu(
    BuildContext context,
    FileTreeNode node,
    Offset position,
  ) async {
    final colors = context.semanticColors;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final canDiff = node.hasChanges;
    final canBlame = node.displayStatus != GitFileStatus.untracked &&
        node.displayStatus != GitFileStatus.added;

    final selected = await showMenu<String>(
      context: context,
      color: colors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8.r),
        side: BorderSide(color: colors.border),
      ),
      position: RelativeRect.fromRect(
        position & const Size(40, 40),
        Offset.zero & overlay.size,
      ),
      items: [
        if (canDiff)
          PopupMenuItem<String>(
            value: 'diff',
            child: _menuRow(
              context,
              icon: Iconsax.code_circle_copy,
              label: 'View diff',
            ),
          ),
        if (canBlame)
          PopupMenuItem<String>(
            value: 'blame',
            child: _menuRow(
              context,
              icon: Iconsax.user_search_copy,
              label: 'Blame',
            ),
          ),
      ],
    );

    if (!context.mounted) return;
    switch (selected) {
      case 'diff':
        _openFileDiff(node);
      case 'blame':
        showBlameView(
          context,
          repoPath: widget.projectPath,
          filePath: node.path,
        );
    }
  }

  Widget _menuRow(
    BuildContext context, {
    required IconData icon,
    required String label,
  }) {
    final colors = context.semanticColors;
    return Row(
      children: [
        Icon(icon, size: 16.sp, color: colors.textPrimary),
        12.sW,
        Text(
          label,
          style: TextStyle(color: colors.textPrimary, fontSize: 13.sp),
        ),
      ],
    );
  }
}
