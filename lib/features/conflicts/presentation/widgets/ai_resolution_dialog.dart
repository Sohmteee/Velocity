import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

/// Cap on the file size we send to the AI. Above this, the user gets a
/// friendly "too large" message instead — token cost + latency aren't worth
/// it past this point. ~200KB matches the Electron version.
const int _aiResolveMaxBytes = 200 * 1024;

/// Open the AI conflict-resolution dialog for [filePath] in [repoPath].
///
/// Returns true when the user accepts the AI's resolution (the file has
/// already been written + staged by then). Returns false / null when the
/// dialog is cancelled or the AI fails.
Future<bool?> showAiResolutionDialog(
  BuildContext context, {
  required String repoPath,
  required String filePath,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _AiResolutionDialog(
      repoPath: repoPath,
      filePath: filePath,
    ),
  );
}

class _AiResolutionDialog extends ConsumerStatefulWidget {
  final String repoPath;
  final String filePath;

  const _AiResolutionDialog({
    required this.repoPath,
    required this.filePath,
  });

  @override
  ConsumerState<_AiResolutionDialog> createState() =>
      _AiResolutionDialogState();
}

class _AiResolutionDialogState extends ConsumerState<_AiResolutionDialog> {
  String? _conflictedContent;
  String? _resolvedContent;
  String _status = 'Reading file…';
  String? _error;
  bool _accepting = false;
  bool _tooLarge = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      // Read the conflicted file once.
      final content = await ref
          .read(gitServiceProvider)
          .readConflictedFile(widget.repoPath, widget.filePath);
      if (!mounted) return;

      if (content.isEmpty) {
        setState(() => _error = 'Couldn\'t read the file (empty or missing).');
        return;
      }

      if (content.length > _aiResolveMaxBytes) {
        setState(() {
          _conflictedContent = content;
          _tooLarge = true;
          _status = '';
        });
        return;
      }

      setState(() {
        _conflictedContent = content;
        _status = 'Generating resolution…';
      });

      final settings = ref.read(settingsProvider);
      if (settings.apiConfigs.isEmpty) {
        setState(() => _error =
            'No AI API keys configured. Add one in Settings → AI to use this feature.');
        return;
      }

      final resolved = await ref
          .read(autoCommitServiceProvider)
          .resolveConflictWithFailover(
            filePath: widget.filePath,
            conflictedContent: content,
            settings: settings,
            onStatusUpdate: (s) {
              if (mounted) setState(() => _status = s);
            },
          );

      if (!mounted) return;
      setState(() {
        _resolvedContent = resolved;
        _status = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _status = '';
      });
    }
  }

  Future<void> _accept() async {
    final resolved = _resolvedContent;
    if (resolved == null || _accepting) return;
    setState(() => _accepting = true);
    try {
      await ref.read(gitServiceProvider).saveResolvedFile(
            widget.repoPath,
            widget.filePath,
            resolved,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _accepting = false;
        _error = 'Couldn\'t apply the resolution: $e';
      });
    }
  }

  void _cancel() => Navigator.of(context).pop(false);

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 24.h),
      backgroundColor: colors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 1100.w, maxHeight: 720.h),
        child: Column(
          children: [
            _Header(
              filePath: widget.filePath,
              onClose: _cancel,
            ),
            Divider(color: colors.border, height: 1),
            Expanded(child: _buildBody(colors)),
            Divider(color: colors.border, height: 1),
            _Footer(
              ready: _resolvedContent != null && _error == null && !_tooLarge,
              accepting: _accepting,
              onAccept: _accept,
              onCancel: _cancel,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(SemanticThemeColors colors) {
    if (_error != null) {
      return _ErrorBlock(message: _error!, onRetry: () {
        setState(() {
          _error = null;
          _resolvedContent = null;
          _status = 'Retrying…';
        });
        _start();
      });
    }

    if (_tooLarge) {
      return _TooLargeBlock(
        bytes: _conflictedContent?.length ?? 0,
        max: _aiResolveMaxBytes,
      );
    }

    if (_resolvedContent == null) {
      return _LoadingBlock(status: _status);
    }

    return _SideBySidePreview(
      conflicted: _conflictedContent ?? '',
      resolved: _resolvedContent!,
    );
  }
}

class _Header extends StatelessWidget {
  final String filePath;
  final VoidCallback onClose;

  const _Header({required this.filePath, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Row(
        children: [
          Icon(Iconsax.magicpen, size: 18.sp, color: Colors.purple.shade300),
          10.sW,
          Text(
            'AI suggested resolution',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 15.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          12.sW,
          Expanded(
            child: Text(
              filePath,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.sourceCodePro(
                color: colors.textSecondary,
                fontSize: 12.sp,
              ),
            ),
          ),
          IconButton(
            icon: Icon(Iconsax.close_circle_copy,
                size: 18.sp, color: colors.textSecondary),
            tooltip: 'Cancel',
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  final bool ready;
  final bool accepting;
  final VoidCallback onAccept;
  final VoidCallback onCancel;

  const _Footer({
    required this.ready,
    required this.accepting,
    required this.onAccept,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Row(
        children: [
          Text(
            'Review the right pane carefully — AI can hallucinate code.',
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 11.sp,
            ),
          ),
          const Spacer(),
          TextButton(
            onPressed: accepting ? null : onCancel,
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(color: colors.textSecondary),
            ),
          ),
          8.sW,
          ElevatedButton.icon(
            onPressed: ready && !accepting ? onAccept : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: Colors.white,
            ),
            icon: accepting
                ? SizedBox(
                    width: 12.sp,
                    height: 12.sp,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(Iconsax.tick_circle_copy, size: 14.sp),
            label: Text(accepting ? 'Applying…' : 'Accept'),
          ),
        ],
      ),
    );
  }
}

class _LoadingBlock extends StatelessWidget {
  final String status;
  const _LoadingBlock({required this.status});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 32.sp,
            height: 32.sp,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: colors.primary,
            ),
          ),
          16.sH,
          Text(
            status,
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 13.sp,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBlock extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorBlock({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Iconsax.warning_2_copy,
                size: 28.sp, color: Colors.red.shade300),
            12.sH,
            Text(
              'Couldn\'t generate a resolution',
              style: GoogleFonts.lexend(
                color: colors.textPrimary,
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            6.sH,
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.lexend(
                color: colors.textSecondary,
                fontSize: 12.sp,
              ),
            ),
            12.sH,
            TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

class _TooLargeBlock extends StatelessWidget {
  final int bytes;
  final int max;
  const _TooLargeBlock({required this.bytes, required this.max});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    String fmt(int b) {
      if (b >= 1024 * 1024) return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
      if (b >= 1024) return '${(b / 1024).toStringAsFixed(0)} KB';
      return '$b B';
    }

    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Iconsax.document_copy,
                size: 28.sp, color: colors.textSecondary.withOpacity(0.6)),
            12.sH,
            Text(
              'File too large for AI assist',
              style: GoogleFonts.lexend(
                color: colors.textPrimary,
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            6.sH,
            Text(
              'This file is ${fmt(bytes)} (cap is ${fmt(max)}). Resolve the '
              'conflict manually, or split it into smaller chunks before retrying.',
              textAlign: TextAlign.center,
              style: GoogleFonts.lexend(
                color: colors.textSecondary,
                fontSize: 12.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SideBySidePreview extends StatelessWidget {
  final String conflicted;
  final String resolved;
  const _SideBySidePreview({
    required this.conflicted,
    required this.resolved,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final mono = GoogleFonts.jetBrainsMono(
      fontSize: 11.sp,
      color: colors.textPrimary,
      height: 1.4,
    );

    return Row(
      children: [
        Expanded(
          child: _Pane(
            title: 'With conflict markers',
            content: conflicted,
            mono: mono,
            highlight: _conflictHighlights(conflicted),
          ),
        ),
        VerticalDivider(width: 1, color: colors.border),
        Expanded(
          child: _Pane(
            title: 'AI resolution',
            content: resolved,
            mono: mono,
          ),
        ),
      ],
    );
  }

  /// Returns a per-line "is conflict marker line" predicate so the left
  /// pane visually highlights `<<<<<<<`, `=======`, `>>>>>>>` rows.
  bool Function(int) _conflictHighlights(String text) {
    final markerLines = <int>{};
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      if (l.startsWith('<<<<<<<') ||
          l.startsWith('=======') ||
          l.startsWith('>>>>>>>')) {
        markerLines.add(i);
      }
    }
    return markerLines.contains;
  }
}

class _Pane extends StatelessWidget {
  final String title;
  final String content;
  final TextStyle mono;
  final bool Function(int)? highlight;

  const _Pane({
    required this.title,
    required this.content,
    required this.mono,
    this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final lines = content.split('\n');

    return Column(
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
          color: colors.hoverBackground,
          width: double.infinity,
          child: Text(
            title,
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 11.sp,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: 2000,
              child: ListView.builder(
                itemCount: lines.length,
                itemExtent: 18.h,
                itemBuilder: (_, i) {
                  final isMarker = highlight?.call(i) ?? false;
                  return Container(
                    color: isMarker
                        ? Colors.red.withOpacity(0.12)
                        : Colors.transparent,
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    alignment: Alignment.centerLeft,
                    child: Text(
                      lines[i].isEmpty ? ' ' : lines[i],
                      style: mono,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
