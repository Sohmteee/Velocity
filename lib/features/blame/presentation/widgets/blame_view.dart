import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/blame/domain/models/blame_line.dart';
import 'package:velocity/features/blame/presentation/providers/blame_providers.dart';

/// Open the blame view for [filePath] inside [repoPath] at HEAD.
///
/// Shown as a `Dialog` rather than a route because it stacks naturally over
/// the project screen and dismisses with Esc.
Future<void> showBlameView(
  BuildContext context, {
  required String repoPath,
  required String filePath,
  String? ref,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => BlameView(
      repoPath: repoPath,
      filePath: filePath,
      ref: ref,
    ),
  );
}

class BlameView extends ConsumerWidget {
  final String repoPath;
  final String filePath;
  final String? ref;

  const BlameView({
    super.key,
    required this.repoPath,
    required this.filePath,
    this.ref,
  });

  @override
  Widget build(BuildContext context, WidgetRef wref) {
    final colors = context.semanticColors;
    final blameAsync = wref.watch(
      blameProvider(BlameKey(
        repoPath: repoPath,
        filePath: filePath,
        ref: ref,
      )),
    );

    return Dialog(
      insetPadding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 24.h),
      backgroundColor: colors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 1200.w, maxHeight: 800.h),
        child: Column(
          children: [
            _Header(filePath: filePath, ref: ref),
            Divider(color: colors.border, height: 1),
            Expanded(
              child: blameAsync.when(
                loading: () => const _BlameSkeleton(),
                error: (e, _) => _BlameError(
                  message: e.toString(),
                  onRetry: () => wref.invalidate(blameProvider(
                    BlameKey(
                      repoPath: repoPath,
                      filePath: filePath,
                      ref: ref,
                    ),
                  )),
                ),
                data: (lines) {
                  if (lines.isEmpty) {
                    return _EmptyBlame(colors: colors);
                  }
                  return _BlameList(lines: lines);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String filePath;
  final String? ref;

  const _Header({required this.filePath, required this.ref});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Row(
        children: [
          Icon(
            Iconsax.code_copy,
            size: 16.sp,
            color: colors.primary,
          ),
          10.sW,
          Expanded(
            child: Text(
              filePath,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.sourceCodePro(
                color: colors.textPrimary,
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (ref != null) ...[
            8.sW,
            Container(
              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
              decoration: BoxDecoration(
                color: colors.hoverBackground,
                borderRadius: BorderRadius.circular(4.r),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                ref!.length > 8 ? ref!.substring(0, 8) : ref!,
                style: GoogleFonts.sourceCodePro(
                  color: colors.textSecondary,
                  fontSize: 10.sp,
                ),
              ),
            ),
          ],
          IconButton(
            icon: Icon(
              Iconsax.close_circle_copy,
              size: 18.sp,
              color: colors.textSecondary,
            ),
            onPressed: () => Navigator.of(context).pop(),
            tooltip: 'Close',
          ),
        ],
      ),
    );
  }
}

class _BlameList extends StatelessWidget {
  final List<BlameLine> lines;
  const _BlameList({required this.lines});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: lines.length,
      itemExtent: 22.h,
      itemBuilder: (context, i) {
        final line = lines[i];
        // Sticky-group: only the first line of a same-SHA run shows commit
        // info. Reduces visual noise on big contiguous changes.
        final showCommitInfo = i == 0 || lines[i - 1].sha != line.sha;
        return _BlameRow(line: line, showCommitInfo: showCommitInfo);
      },
    );
  }
}

class _BlameRow extends StatelessWidget {
  final BlameLine line;
  final bool showCommitInfo;
  const _BlameRow({required this.line, required this.showCommitInfo});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final mono = GoogleFonts.jetBrainsMono(
      fontSize: 11.sp,
      height: 1.3,
    );

    return Container(
      height: 22.h,
      decoration: showCommitInfo
          ? BoxDecoration(
              border: Border(
                top: BorderSide(color: colors.border.withOpacity(0.3)),
              ),
            )
          : null,
      child: Row(
        children: [
          // Commit info gutter — author + relative time + short SHA, only
          // shown on the first line of each commit run.
          SizedBox(
            width: 220.w,
            child: showCommitInfo
                ? Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10.w),
                    child: Row(
                      children: [
                        Container(
                          width: 18.w,
                          height: 18.w,
                          decoration: BoxDecoration(
                            color: colors.primary.withOpacity(0.15),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            line.author.isNotEmpty
                                ? line.author[0].toUpperCase()
                                : '?',
                            style: GoogleFonts.lexend(
                              color: colors.primary,
                              fontSize: 9.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        6.sW,
                        Expanded(
                          child: Text(
                            line.isUncommitted
                                ? '(uncommitted)'
                                : line.author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.lexend(
                              color: colors.textPrimary,
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        6.sW,
                        Text(
                          line.isUncommitted
                              ? ''
                              : timeago.format(line.authorTime, locale: 'en_short'),
                          style: GoogleFonts.lexend(
                            color: colors.textSecondary,
                            fontSize: 10.sp,
                          ),
                        ),
                      ],
                    ),
                  )
                : null,
          ),
          // SHA gutter
          SizedBox(
            width: 64.w,
            child: showCommitInfo
                ? Tooltip(
                    message: line.summary.isEmpty ? line.sha : line.summary,
                    child: Padding(
                      padding: EdgeInsets.only(right: 8.w),
                      child: Text(
                        line.shortSha,
                        textAlign: TextAlign.right,
                        style: GoogleFonts.sourceCodePro(
                          color: line.isUncommitted
                              ? Colors.amber.shade400
                              : colors.textSecondary,
                          fontSize: 10.sp,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
          // Line number
          SizedBox(
            width: 44.w,
            child: Padding(
              padding: EdgeInsets.only(right: 8.w),
              child: Text(
                '${line.lineNumber}',
                textAlign: TextAlign.right,
                style: GoogleFonts.jetBrainsMono(
                  color: colors.textSecondary.withOpacity(0.5),
                  fontSize: 10.sp,
                ),
              ),
            ),
          ),
          Container(width: 1, color: colors.border.withOpacity(0.4)),
          // Content
          SizedBox(width: 8.w),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(
                line.content,
                style: mono.copyWith(color: colors.textPrimary),
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BlameSkeleton extends StatelessWidget {
  const _BlameSkeleton();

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
      child: ListView.builder(
        itemCount: 30,
        itemExtent: 22.h,
        itemBuilder: (_, _) => Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
          child: Row(
            children: [
              Container(
                width: 200.w,
                height: 12.h,
                color: colors.background,
              ),
              16.sW,
              Container(
                width: 50.w,
                height: 12.h,
                color: colors.background,
              ),
              16.sW,
              Expanded(
                child: Container(height: 12.h, color: colors.background),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BlameError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _BlameError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Iconsax.warning_2_copy,
            size: 28.sp,
            color: Colors.red.shade300,
          ),
          12.sH,
          Text(
            'Couldn\'t read blame for this file',
            style: GoogleFonts.lexend(
              color: colors.textPrimary,
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          6.sH,
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 32.w),
            child: Text(
              message.replaceAll('Exception: ', ''),
              textAlign: TextAlign.center,
              style: GoogleFonts.lexend(
                color: colors.textSecondary,
                fontSize: 11.sp,
              ),
            ),
          ),
          12.sH,
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}

class _EmptyBlame extends StatelessWidget {
  final SemanticThemeColors colors;
  const _EmptyBlame({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Iconsax.document_copy,
              size: 28.sp, color: colors.textSecondary.withOpacity(0.5)),
          8.sH,
          Text(
            'No blame information',
            style: GoogleFonts.lexend(
              color: colors.textSecondary,
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          4.sH,
          Text(
            'The file might be empty, untracked, or binary.',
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
