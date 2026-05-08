import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';
import 'package:velocity/features/conflicts/domain/models/conflict_models.dart';
import 'package:velocity/features/conflicts/presentation/providers/conflict_providers.dart';
import 'package:velocity/features/conflicts/presentation/widgets/ai_resolution_dialog.dart';

/// Full-screen panel for viewing and resolving merge conflicts.
class ConflictResolutionPanel extends ConsumerStatefulWidget {
  final String projectPath;
  final String projectName;
  final VoidCallback? onBack;

  const ConflictResolutionPanel({
    super.key,
    required this.projectPath,
    required this.projectName,
    this.onBack,
  });

  @override
  ConsumerState<ConflictResolutionPanel> createState() =>
      _ConflictResolutionPanelState();
}

class _ConflictResolutionPanelState
    extends ConsumerState<ConflictResolutionPanel> {
  String? _selectedFile;
  bool _isBusy = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final conflictsAsync =
        ref.watch(conflictedFilesProvider(widget.projectPath));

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
              Icon(Iconsax.warning_2_copy,
                  size: 22.sp, color: Colors.orange.shade400),
              10.sW,
              Text(
                'Conflict Resolution',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              // Abort merge button
              TextButton.icon(
                onPressed: _isBusy ? null : () => _abortMerge(context),
                icon: Icon(Iconsax.close_circle_copy,
                    size: 16.sp, color: Colors.red.shade400),
                label: Text(
                  'Abort Merge',
                  style: GoogleFonts.lexend(
                    fontSize: 13.sp,
                    color: Colors.red.shade400,
                  ),
                ),
              ),
              16.sW,
              IconButton(
                icon: Icon(Iconsax.refresh_copy,
                    color: colors.textSecondary, size: 18.sp),
                tooltip: 'Refresh',
                onPressed: () => ref.invalidate(
                    conflictedFilesProvider(widget.projectPath)),
              ),
              12.sW,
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

        // Body
        Expanded(
          child: conflictsAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: colors.primary),
            ),
            error: (e, _) => _buildErrorState(context, e),
            data: (files) => files.isEmpty
                ? _buildNoConflictsState(context)
                : _buildConflictView(context, files),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState(BuildContext context, Object error) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Iconsax.warning_2_copy,
              size: 48.sp, color: Colors.orange.shade400),
          16.sH,
          Text(
            'Failed to check for conflicts',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          8.sH,
          Text(
            error.toString().replaceAll('Exception: ', ''),
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 12.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoConflictsState(BuildContext context) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Iconsax.tick_circle_copy,
            size: 64.sp,
            color: Colors.green.shade400,
          ),
          20.sH,
          Text(
            'No Conflicts',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          8.sH,
          Text(
            'There are no merge conflicts to resolve.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 13.sp,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConflictView(BuildContext context, List<String> files) {
    // Auto-select first file if none selected
    if (_selectedFile == null || !files.contains(_selectedFile)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() => _selectedFile = files.first);
        }
      });
    }

    return Row(
      children: [
        // File list sidebar
        SizedBox(
          width: 260.w,
          child: _buildFileList(context, files),
        ),
        VerticalDivider(width: 1, color: context.semanticColors.border),
        // File detail / diff view
        Expanded(
          child: _selectedFile != null
              ? _buildFileDetail(context, _selectedFile!)
              : Center(
                  child: Text(
                    'Select a file to view conflicts',
                    style: GoogleFonts.lexend(
                      color: context.semanticColors.textSecondary,
                      fontSize: 14.sp,
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildFileList(BuildContext context, List<String> files) {
    final colors = context.semanticColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.all(12.r),
          child: Row(
            children: [
              Icon(Iconsax.document_copy,
                  size: 16.sp, color: colors.textSecondary),
              8.sW,
              Text(
                'Conflicted Files',
                style: GoogleFonts.lexend(
                  color: colors.textPrimary,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: Colors.red.shade400.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Text(
                  '${files.length}',
                  style: GoogleFonts.lexend(
                    color: Colors.red.shade400,
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: colors.border),
        Expanded(
          child: ListView.builder(
            itemCount: files.length,
            padding: EdgeInsets.symmetric(vertical: 4.h),
            itemBuilder: (context, index) {
              final file = files[index];
              final isSelected = file == _selectedFile;
              final fileName = file.split('/').last;
              final dirPath = file.contains('/')
                  ? file.substring(0, file.lastIndexOf('/'))
                  : '';

              return InkWell(
                onTap: () => setState(() => _selectedFile = file),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 10.h,
                  ),
                  color: isSelected
                      ? colors.primaryWithOpacity
                      : Colors.transparent,
                  child: Row(
                    children: [
                      Icon(
                        Iconsax.warning_2_copy,
                        size: 14.sp,
                        color: Colors.orange.shade400,
                      ),
                      8.sW,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fileName,
                              style: GoogleFonts.lexend(
                                color: isSelected
                                    ? colors.primary
                                    : colors.textPrimary,
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (dirPath.isNotEmpty)
                              Text(
                                dirPath,
                                style: GoogleFonts.sourceCodePro(
                                  color: colors.textSecondary,
                                  fontSize: 10.sp,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        // Bulk actions
        Divider(height: 1, color: colors.border),
        Padding(
          padding: EdgeInsets.all(10.r),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isBusy
                      ? null
                      : () => _acceptAllOurs(context, files),
                  icon: Icon(Iconsax.arrow_left_1, size: 14.sp),
                  label: Text(
                    'Accept All Ours',
                    style: GoogleFonts.lexend(fontSize: 11.sp),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.blue.shade400,
                    side: BorderSide(
                        color: Colors.blue.shade400.withValues(alpha: 0.4)),
                    padding: EdgeInsets.symmetric(vertical: 8.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                  ),
                ),
              ),
              6.sH,
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isBusy
                      ? null
                      : () => _acceptAllTheirs(context, files),
                  icon: Icon(Iconsax.arrow_right_1, size: 14.sp),
                  label: Text(
                    'Accept All Theirs',
                    style: GoogleFonts.lexend(fontSize: 11.sp),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.green.shade400,
                    side: BorderSide(
                        color:
                            Colors.green.shade400.withValues(alpha: 0.4)),
                    padding: EdgeInsets.symmetric(vertical: 8.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFileDetail(BuildContext context, String filePath) {
    final colors = context.semanticColors;
    final key = '${widget.projectPath}|||$filePath';
    final conflictAsync = ref.watch(conflictFileProvider(key));

    return conflictAsync.when(
      loading: () =>
          Center(child: CircularProgressIndicator(color: colors.primary)),
      error: (e, _) => Center(
        child: Text(
          'Failed to load file: $e',
          style: GoogleFonts.lexend(color: colors.textSecondary),
        ),
      ),
      data: (conflict) => Column(
        children: [
          // File toolbar
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
            color: colors.cardBackground,
            child: Row(
              children: [
                Icon(Iconsax.document_code,
                    size: 16.sp, color: colors.textSecondary),
                8.sW,
                Expanded(
                  child: Text(
                    filePath,
                    style: GoogleFonts.sourceCodePro(
                      color: colors.textPrimary,
                      fontSize: 12.sp,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${conflict.conflictCount} ${conflict.conflictCount == 1 ? 'conflict' : 'conflicts'}',
                  style: GoogleFonts.lexend(
                    color: Colors.orange.shade400,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                16.sW,
                // Accept ours
                _buildActionButton(
                  label: 'Accept Ours',
                  color: Colors.blue.shade400,
                  icon: Iconsax.arrow_left_1,
                  onTap: () => _acceptOurs(context, filePath),
                ),
                8.sW,
                // Accept theirs
                _buildActionButton(
                  label: 'Accept Theirs',
                  color: Colors.green.shade400,
                  icon: Iconsax.arrow_right_1,
                  onTap: () => _acceptTheirs(context, filePath),
                ),
                8.sW,
                // AI suggested resolution — disabled when no AI keys are
                // configured (the dialog routes the user to settings).
                _buildActionButton(
                  label: 'AI Resolve',
                  color: Colors.purple.shade300,
                  icon: Iconsax.magicpen,
                  onTap: () => _aiResolve(context, filePath),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.border),
          // Side-by-side conflict view
          Expanded(
            child: _buildSideBySideView(context, conflict),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required String label,
    required Color color,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: _isBusy ? null : onTap,
      borderRadius: BorderRadius.circular(6.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6.r),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.sp, color: color),
            6.sW,
            Text(
              label,
              style: GoogleFonts.lexend(
                color: color,
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSideBySideView(BuildContext context, ConflictFile conflict) {
    final colors = context.semanticColors;

    if (conflict.sections.isEmpty) {
      return Center(
        child: Text(
          'No conflict markers found in this file.',
          style: GoogleFonts.lexend(
            color: colors.textSecondary,
            fontSize: 13.sp,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.all(16.r),
      itemCount: conflict.sections.length,
      separatorBuilder: (_, _) => 16.sH,
      itemBuilder: (context, index) {
        final section = conflict.sections[index];
        return _buildConflictSectionCard(context, section, index);
      },
    );
  }

  Widget _buildConflictSectionCard(
    BuildContext context,
    ConflictSection section,
    int index,
  ) {
    final colors = context.semanticColors;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            color: Colors.orange.shade400.withValues(alpha: 0.1),
            child: Row(
              children: [
                Icon(Iconsax.warning_2,
                    size: 14.sp, color: Colors.orange.shade400),
                8.sW,
                Text(
                  'Conflict ${index + 1}',
                  style: GoogleFonts.lexend(
                    color: Colors.orange.shade400,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  'Line ${section.startLine}',
                  style: GoogleFonts.sourceCodePro(
                    color: colors.textSecondary,
                    fontSize: 11.sp,
                  ),
                ),
              ],
            ),
          ),
          // Side-by-side content
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Ours (left)
                Expanded(
                  child: _buildSidePanel(
                    context,
                    label: 'Current (Ours)',
                    content: section.ours,
                    bgColor: Colors.blue.shade400.withValues(alpha: 0.06),
                    headerColor: Colors.blue.shade400,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  color: colors.border,
                ),
                // Theirs (right)
                Expanded(
                  child: _buildSidePanel(
                    context,
                    label: 'Incoming (Theirs)',
                    content: section.theirs,
                    bgColor: Colors.green.shade400.withValues(alpha: 0.06),
                    headerColor: Colors.green.shade400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidePanel(
    BuildContext context, {
    required String label,
    required String content,
    required Color bgColor,
    required Color headerColor,
  }) {
    final colors = context.semanticColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Side label
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
          color: headerColor.withValues(alpha: 0.08),
          child: Text(
            label,
            style: GoogleFonts.lexend(
              color: headerColor,
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        // Code content
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(10.r),
          color: bgColor,
          child: content.trim().isEmpty
              ? Text(
                  '(empty)',
                  style: GoogleFonts.sourceCodePro(
                    color: colors.textSecondary,
                    fontSize: 12.sp,
                    fontStyle: FontStyle.italic,
                  ),
                )
              : SelectableText(
                  content,
                  style: GoogleFonts.sourceCodePro(
                    color: colors.textPrimary,
                    fontSize: 12.sp,
                    height: 1.5,
                  ),
                ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  Future<void> _acceptOurs(BuildContext context, String filePath) async {
    setState(() => _isBusy = true);
    try {
      await ref
          .read(gitServiceProvider)
          .acceptOurs(widget.projectPath, filePath);
      _refreshAfterResolve();
      if (context.mounted) {
        SnackbarUtils.showSuccess(context, message: 'Accepted ours: $filePath');
      }
    } catch (e) {
      if (context.mounted) {
        SnackbarUtils.showError(context, message: 'Failed: $e');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _aiResolve(BuildContext context, String filePath) async {
    if (_isBusy) return;
    final accepted = await showAiResolutionDialog(
      context,
      repoPath: widget.projectPath,
      filePath: filePath,
    );
    if (accepted == true) {
      _refreshAfterResolve();
      if (context.mounted) {
        SnackbarUtils.showSuccess(context, message: 'AI resolved: $filePath');
      }
    }
  }

  Future<void> _acceptTheirs(BuildContext context, String filePath) async {
    setState(() => _isBusy = true);
    try {
      await ref
          .read(gitServiceProvider)
          .acceptTheirs(widget.projectPath, filePath);
      _refreshAfterResolve();
      if (context.mounted) {
        SnackbarUtils.showSuccess(context,
            message: 'Accepted theirs: $filePath');
      }
    } catch (e) {
      if (context.mounted) {
        SnackbarUtils.showError(context, message: 'Failed: $e');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _acceptAllOurs(
      BuildContext context, List<String> files) async {
    setState(() => _isBusy = true);
    try {
      final gitService = ref.read(gitServiceProvider);
      for (final file in files) {
        await gitService.acceptOurs(widget.projectPath, file);
      }
      _refreshAfterResolve();
      if (context.mounted) {
        SnackbarUtils.showSuccess(context,
            message: 'Accepted ours for all ${files.length} files');
      }
    } catch (e) {
      if (context.mounted) {
        SnackbarUtils.showError(context, message: 'Failed: $e');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _acceptAllTheirs(
      BuildContext context, List<String> files) async {
    setState(() => _isBusy = true);
    try {
      final gitService = ref.read(gitServiceProvider);
      for (final file in files) {
        await gitService.acceptTheirs(widget.projectPath, file);
      }
      _refreshAfterResolve();
      if (context.mounted) {
        SnackbarUtils.showSuccess(context,
            message: 'Accepted theirs for all ${files.length} files');
      }
    } catch (e) {
      if (context.mounted) {
        SnackbarUtils.showError(context, message: 'Failed: $e');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _abortMerge(BuildContext context) async {
    setState(() => _isBusy = true);
    try {
      await ref.read(gitServiceProvider).abortMerge(widget.projectPath);
      ref.invalidate(projectStatusProvider(widget.projectPath));
      ref.invalidate(conflictedFilesProvider(widget.projectPath));
      if (context.mounted) {
        SnackbarUtils.showSuccess(context, message: 'Merge aborted');
        widget.onBack?.call();
      }
    } catch (e) {
      if (context.mounted) {
        SnackbarUtils.showError(context, message: 'Failed to abort: $e');
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _refreshAfterResolve() {
    ref.invalidate(conflictedFilesProvider(widget.projectPath));
    if (_selectedFile != null) {
      ref.invalidate(
          conflictFileProvider('${widget.projectPath}|||$_selectedFile'));
    }
    ref.invalidate(projectStatusProvider(widget.projectPath));
  }
}
