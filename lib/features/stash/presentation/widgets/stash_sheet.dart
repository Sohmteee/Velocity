import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';
import 'package:velocity/features/stash/domain/models/stash_entry.dart';
import 'package:velocity/features/stash/presentation/providers/stash_providers.dart';

/// Open the stash sheet for [repoPath].
///
/// Shows existing stashes with Apply / Pop / Drop per row, plus a header
/// input + button to create a new stash. Closes when the user dismisses or
/// taps cancel.
Future<void> showStashSheet(BuildContext context, String repoPath) {
  return showDialog<void>(
    context: context,
    builder: (_) => StashSheet(repoPath: repoPath),
  );
}

class StashSheet extends ConsumerStatefulWidget {
  final String repoPath;
  const StashSheet({super.key, required this.repoPath});

  @override
  ConsumerState<StashSheet> createState() => _StashSheetState();
}

class _StashSheetState extends ConsumerState<StashSheet> {
  final _messageCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  /// Re-read every cache touched by stash actions so the project overview
  /// (changes / status / recent commits) stays in sync.
  void _invalidateAll() {
    // Both the raw provider (in git_providers.dart) and our typed view
    // need invalidation so any consumer of either picks up the change.
    ref.invalidate(stashListProvider(widget.repoPath));
    ref.invalidate(stashEntriesProvider(widget.repoPath));
    ref.invalidate(projectStatusProvider(widget.repoPath));
    ref.invalidate(diffStatsProvider(widget.repoPath));
    ref.invalidate(syncStatusProvider(widget.repoPath));
  }

  Future<void> _withBusy(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createStash() async {
    final msg = _messageCtrl.text.trim();
    await _withBusy(() async {
      try {
        await ref
            .read(gitServiceProvider)
            .stash(widget.repoPath, message: msg.isEmpty ? null : msg);
        _messageCtrl.clear();
        _invalidateAll();
        if (mounted) {
          SnackbarUtils.showSuccess(
            context,
            message: msg.isEmpty ? 'Stashed changes' : 'Stashed: $msg',
          );
        }
      } catch (e) {
        if (mounted) SnackbarUtils.showException(context, exception: e);
      }
    });
  }

  Future<void> _apply(StashEntry entry) async {
    await _withBusy(() async {
      try {
        await ref
            .read(gitServiceProvider)
            .stashApply(widget.repoPath, index: entry.index);
        _invalidateAll();
        if (mounted) {
          SnackbarUtils.showSuccess(context, message: 'Applied ${entry.selector}');
        }
      } catch (e) {
        if (mounted) SnackbarUtils.showException(context, exception: e);
      }
    });
  }

  Future<void> _pop(StashEntry entry) async {
    await _withBusy(() async {
      try {
        await ref
            .read(gitServiceProvider)
            .stashPop(widget.repoPath, index: entry.index);
        _invalidateAll();
        if (mounted) {
          SnackbarUtils.showSuccess(context, message: 'Popped ${entry.selector}');
        }
      } catch (e) {
        if (mounted) SnackbarUtils.showException(context, exception: e);
      }
    });
  }

  Future<void> _drop(StashEntry entry) async {
    // Two-step confirm — drop is destructive.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.semanticColors.cardBackground,
        title: Text(
          'Drop ${entry.selector}?',
          style: GoogleFonts.lexend(color: ctx.semanticColors.textPrimary),
        ),
        content: Text(
          'This permanently removes the stash. You can\'t undo this.',
          style: GoogleFonts.lexend(
            color: ctx.semanticColors.textSecondary,
            fontSize: 13.sp,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(color: ctx.semanticColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade400,
              foregroundColor: Colors.white,
            ),
            child: const Text('Drop'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await _withBusy(() async {
      try {
        await ref
            .read(gitServiceProvider)
            .stashDrop(widget.repoPath, index: entry.index);
        _invalidateAll();
        if (mounted) {
          SnackbarUtils.showSuccess(context, message: 'Dropped ${entry.selector}');
        }
      } catch (e) {
        if (mounted) SnackbarUtils.showException(context, exception: e);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final stashesAsync = ref.watch(stashEntriesProvider(widget.repoPath));

    return Dialog(
      backgroundColor: colors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560.w, maxHeight: 640.h),
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 36.w,
                    height: 36.w,
                    decoration: BoxDecoration(
                      color: colors.primary.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Iconsax.archive_2_copy,
                      size: 18.sp,
                      color: colors.primary,
                    ),
                  ),
                  12.sW,
                  Expanded(
                    child: Text(
                      'Stash',
                      style: GoogleFonts.lexend(
                        color: colors.textPrimary,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Iconsax.close_circle_copy,
                      size: 20.sp,
                      color: colors.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              16.sH,
              // New-stash row
              _NewStashRow(
                controller: _messageCtrl,
                busy: _busy,
                onCreate: _createStash,
              ),
              16.sH,
              Divider(color: colors.border, height: 1),
              16.sH,
              Text(
                'Existing stashes',
                style: GoogleFonts.lexend(
                  color: colors.textSecondary,
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              8.sH,
              Flexible(
                child: stashesAsync.when(
                  loading: () => const _StashListSkeleton(),
                  error: (e, _) => _StashErrorState(
                    message: e.toString(),
                    onRetry: () =>
                        ref.invalidate(stashEntriesProvider(widget.repoPath)),
                  ),
                  data: (entries) => entries.isEmpty
                      ? _StashEmptyState(colors: colors)
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: entries.length,
                          separatorBuilder: (_, _) => 6.sH,
                          itemBuilder: (_, i) => _StashRow(
                            entry: entries[i],
                            busy: _busy,
                            onApply: () => _apply(entries[i]),
                            onPop: () => _pop(entries[i]),
                            onDrop: () => _drop(entries[i]),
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

class _NewStashRow extends StatelessWidget {
  final TextEditingController controller;
  final bool busy;
  final VoidCallback onCreate;

  const _NewStashRow({
    required this.controller,
    required this.busy,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            enabled: !busy,
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 13.sp,
            ),
            decoration: InputDecoration(
              hintText: 'Optional message',
              hintStyle: GoogleFonts.lexend(
                color: colors.textSecondary,
                fontSize: 13.sp,
              ),
              filled: true,
              fillColor: colors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.r),
                borderSide: BorderSide(color: colors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.r),
                borderSide: BorderSide(color: colors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.r),
                borderSide: BorderSide(color: colors.primary),
              ),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            ),
            onSubmitted: (_) => onCreate(),
          ),
        ),
        12.sW,
        ElevatedButton.icon(
          onPressed: busy ? null : onCreate,
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8.r),
            ),
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
          ),
          icon: Icon(Iconsax.archive_add_copy, size: 14.sp),
          label: Text(
            'New stash',
            style: GoogleFonts.lexend(
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _StashRow extends StatelessWidget {
  final StashEntry entry;
  final bool busy;
  final VoidCallback onApply;
  final VoidCallback onPop;
  final VoidCallback onDrop;

  const _StashRow({
    required this.entry,
    required this.busy,
    required this.onApply,
    required this.onPop,
    required this.onDrop,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final branch = entry.branch;
    final msg = entry.displayMessage;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      entry.selector,
                      style: GoogleFonts.sourceCodePro(
                        color: colors.primary,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (branch != null) ...[
                      8.sW,
                      Container(
                        padding:
                            EdgeInsets.symmetric(horizontal: 6.w, vertical: 1.h),
                        decoration: BoxDecoration(
                          color: colors.hoverBackground,
                          borderRadius: BorderRadius.circular(4.r),
                          border: Border.all(color: colors.border),
                        ),
                        child: Text(
                          branch,
                          style: GoogleFonts.sourceCodePro(
                            color: colors.textSecondary,
                            fontSize: 10.sp,
                          ),
                        ),
                      ),
                    ],
                    8.sW,
                    Text(
                      entry.timeAgo,
                      style: GoogleFonts.lexend(
                        color: colors.textSecondary,
                        fontSize: 10.sp,
                      ),
                    ),
                  ],
                ),
                if (msg.isNotEmpty) ...[
                  4.sH,
                  Text(
                    msg,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.lexend(
                      color: colors.textPrimary,
                      fontSize: 12.sp,
                    ),
                  ),
                ],
              ],
            ),
          ),
          8.sW,
          _ActionButton(
            tooltip: 'Apply (keeps the stash)',
            icon: Iconsax.arrow_down_2_copy,
            color: colors.primary,
            enabled: !busy,
            onPressed: onApply,
          ),
          _ActionButton(
            tooltip: 'Pop (apply + drop)',
            icon: Iconsax.import_2_copy,
            color: Colors.green.shade400,
            enabled: !busy,
            onPressed: onPop,
          ),
          _ActionButton(
            tooltip: 'Drop (delete)',
            icon: Iconsax.trash_copy,
            color: Colors.red.shade400,
            enabled: !busy,
            onPressed: onDrop,
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color color;
  final bool enabled;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.enabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: enabled ? onPressed : null,
      tooltip: tooltip,
      iconSize: 16.sp,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.all(6.w),
      constraints: const BoxConstraints(),
      icon: Icon(icon, color: color),
    );
  }
}

class _StashListSkeleton extends StatelessWidget {
  const _StashListSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Skeletonizer(
      enabled: true,
      effect: ShimmerEffect(
        baseColor: colors.cardBackground,
        highlightColor: colors.hoverBackground,
        duration: const Duration(milliseconds: 1400),
      ),
      child: Column(
        children: List.generate(
          3,
          (_) => Padding(
            padding: EdgeInsets.symmetric(vertical: 4.h),
            child: Container(
              height: 60.h,
              decoration: BoxDecoration(
                color: colors.background,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: colors.border),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StashEmptyState extends StatelessWidget {
  final SemanticThemeColors colors;
  const _StashEmptyState({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 24.h),
      child: Column(
        children: [
          Icon(
            Iconsax.archive_copy,
            size: 32.sp,
            color: colors.textSecondary.withOpacity(0.5),
          ),
          12.sH,
          Text(
            'No stashes yet',
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          4.sH,
          Text(
            'Save your in-progress work and apply it later.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lexend(
              color: colors.textSecondary.withOpacity(0.7),
              fontSize: 11.sp,
            ),
          ),
        ],
      ),
    );
  }
}

class _StashErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _StashErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 24.h),
      child: Column(
        children: [
          Text(
            'Couldn\'t load stashes',
            style: GoogleFonts.lexend(
              color: Colors.red.shade300,
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          4.sH,
          Text(
            message.replaceAll('Exception: ', ''),
            textAlign: TextAlign.center,
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 11.sp,
            ),
          ),
          12.sH,
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
