import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/diff_viewer/domain/models/diff_line.dart';
import 'package:velocity/features/diff_viewer/domain/utils/diff_parser.dart';
import 'package:velocity/features/blame/presentation/widgets/blame_view.dart';
import 'package:velocity/features/diff_viewer/domain/utils/word_diff.dart';
import 'package:velocity/features/diff_viewer/presentation/providers/diff_providers.dart';

/// A full-screen overlay that shows a side-by-side diff for a file.
class SideBySideDiffView extends ConsumerStatefulWidget {
  final String repoPath;
  final String filePath;
  final bool staged;
  final bool isNewFile;
  final bool isDeleted;

  const SideBySideDiffView({
    super.key,
    required this.repoPath,
    required this.filePath,
    this.staged = false,
    this.isNewFile = false,
    this.isDeleted = false,
  });

  @override
  ConsumerState<SideBySideDiffView> createState() => _SideBySideDiffViewState();
}

class _SideBySideDiffViewState extends ConsumerState<SideBySideDiffView> {
  final ScrollController _leftScrollController = ScrollController();
  final ScrollController _rightScrollController = ScrollController();
  final ScrollController _horizontalLeftController = ScrollController();
  final ScrollController _horizontalRightController = ScrollController();
  bool _syncing = false;
  bool _unifiedView = false;

  @override
  void initState() {
    super.initState();
    _leftScrollController.addListener(_syncLeftToRight);
    _rightScrollController.addListener(_syncRightToLeft);
    _horizontalLeftController.addListener(_syncHorizontalLeftToRight);
    _horizontalRightController.addListener(_syncHorizontalRightToLeft);
  }

  @override
  void dispose() {
    _leftScrollController.removeListener(_syncLeftToRight);
    _rightScrollController.removeListener(_syncRightToLeft);
    _horizontalLeftController.removeListener(_syncHorizontalLeftToRight);
    _horizontalRightController.removeListener(_syncHorizontalRightToLeft);
    _leftScrollController.dispose();
    _rightScrollController.dispose();
    _horizontalLeftController.dispose();
    _horizontalRightController.dispose();
    super.dispose();
  }

  void _syncLeftToRight() {
    if (_syncing) return;
    _syncing = true;
    if (_rightScrollController.hasClients) {
      _rightScrollController.jumpTo(_leftScrollController.offset);
    }
    _syncing = false;
  }

  void _syncRightToLeft() {
    if (_syncing) return;
    _syncing = true;
    if (_leftScrollController.hasClients) {
      _leftScrollController.jumpTo(_rightScrollController.offset);
    }
    _syncing = false;
  }

  void _syncHorizontalLeftToRight() {
    if (_syncing) return;
    _syncing = true;
    if (_horizontalRightController.hasClients) {
      _horizontalRightController.jumpTo(_horizontalLeftController.offset);
    }
    _syncing = false;
  }

  void _syncHorizontalRightToLeft() {
    if (_syncing) return;
    _syncing = true;
    if (_horizontalLeftController.hasClients) {
      _horizontalLeftController.jumpTo(_horizontalRightController.offset);
    }
    _syncing = false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final params = (
      repoPath: widget.repoPath,
      filePath: widget.filePath,
      staged: widget.staged,
    );
    final diffAsync = ref.watch(fileDiffProvider(params));

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.r),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: BoxDecoration(
              color: colors.background.withOpacity(0.92),
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              children: [
                _buildHeader(colors),
                Divider(height: 1, color: colors.border),
                Expanded(
                  child: diffAsync.when(
                    loading: () => Center(
                      child: CircularProgressIndicator(
                        color: colors.primary,
                      ),
                    ),
                    error: (e, _) => Center(
                      child: Text(
                        'Failed to load diff: $e',
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                    data: (fileDiff) => _buildDiffContent(fileDiff, colors),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(SemanticThemeColors colors) {
    final fileName = widget.filePath.split('/').last;
    final directory = widget.filePath.contains('/')
        ? widget.filePath.substring(0, widget.filePath.lastIndexOf('/'))
        : '';

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
      child: Row(
        children: [
          Icon(
            Iconsax.document_code_copy,
            size: 18.sp,
            color: colors.primary,
          ),
          10.sW,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fileName,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (directory.isNotEmpty)
                  Text(
                    directory,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11.sp,
                    ),
                  ),
              ],
            ),
          ),
          // Badge: staged / unstaged
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
            decoration: BoxDecoration(
              color: widget.staged
                  ? Colors.green.withOpacity(0.15)
                  : Colors.orange.withOpacity(0.15),
              borderRadius: BorderRadius.circular(4.r),
            ),
            child: Text(
              widget.staged ? 'Staged' : 'Unstaged',
              style: TextStyle(
                color: widget.staged ? Colors.green : Colors.orange,
                fontSize: 11.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          12.sW,
          // Toggle view mode
          _ViewToggle(
            isUnified: _unifiedView,
            onChanged: (v) => setState(() => _unifiedView = v),
            colors: colors,
          ),
          8.sW,
          // Blame jump — opens git blame for this file at HEAD.
          IconButton(
            onPressed: () => showBlameView(
              context,
              repoPath: widget.repoPath,
              filePath: widget.filePath,
            ),
            icon: Icon(
              Iconsax.user_search_copy,
              color: colors.textSecondary,
              size: 20.sp,
            ),
            tooltip: 'Blame',
            splashRadius: 16.r,
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(
              Iconsax.close_circle_copy,
              color: colors.textSecondary,
              size: 20.sp,
            ),
            tooltip: 'Close',
            splashRadius: 16.r,
          ),
        ],
      ),
    );
  }

  Widget _buildDiffContent(FileDiff fileDiff, SemanticThemeColors colors) {
    if (fileDiff.isBinary) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Iconsax.document_copy, size: 48.sp, color: colors.textSecondary),
            12.sH,
            Text(
              'Binary file — cannot display diff',
              style: TextStyle(color: colors.textSecondary, fontSize: 14.sp),
            ),
          ],
        ),
      );
    }

    if (fileDiff.hunks.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Iconsax.tick_circle_copy, size: 48.sp, color: Colors.green),
            12.sH,
            Text(
              widget.isNewFile
                  ? 'New file — no previous version to compare'
                  : widget.isDeleted
                      ? 'File deleted'
                      : 'No changes detected',
              style: TextStyle(color: colors.textSecondary, fontSize: 14.sp),
            ),
          ],
        ),
      );
    }

    // Stats bar
    final statsBar = _buildStatsBar(fileDiff, colors);

    if (_unifiedView) {
      return Column(
        children: [
          statsBar,
          Divider(height: 1, color: colors.border),
          Expanded(child: _buildUnifiedView(fileDiff, colors)),
        ],
      );
    }

    return Column(
      children: [
        statsBar,
        Divider(height: 1, color: colors.border),
        // Column headers
        _buildColumnHeaders(colors),
        Divider(height: 1, color: colors.border),
        Expanded(child: _buildSplitView(fileDiff, colors)),
      ],
    );
  }

  Widget _buildStatsBar(FileDiff fileDiff, SemanticThemeColors colors) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
      child: Row(
        children: [
          Text(
            '${fileDiff.hunks.length} ${fileDiff.hunks.length == 1 ? 'hunk' : 'hunks'}',
            style: TextStyle(color: colors.textSecondary, fontSize: 12.sp),
          ),
          16.sW,
          Text(
            '+${fileDiff.additions}',
            style: TextStyle(
              color: Colors.green,
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          10.sW,
          Text(
            '-${fileDiff.deletions}',
            style: TextStyle(
              color: Colors.red,
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColumnHeaders(SemanticThemeColors colors) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Original',
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              'Modified',
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- Split (side-by-side) view ----

  Widget _buildSplitView(FileDiff fileDiff, SemanticThemeColors colors) {
    // Build all side-by-side rows from all hunks
    final allRows = <(DiffLine?, DiffLine?)>[];
    for (final hunk in fileDiff.hunks) {
      allRows.addAll(DiffParser.toSideBySide(hunk));
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left pane (old)
        Expanded(
          child: SingleChildScrollView(
            controller: _horizontalLeftController,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: 2000, // wide enough for long lines
              child: ListView.builder(
                controller: _leftScrollController,
                itemCount: allRows.length,
                itemExtent: 20.h,
                itemBuilder: (context, i) {
                  final (left, right) = allRows[i];
                  return _buildDiffRow(
                    left,
                    partner: right,
                    isLeft: true,
                    colors: colors,
                  );
                },
              ),
            ),
          ),
        ),
        VerticalDivider(width: 1, color: colors.border),
        // Right pane (new)
        Expanded(
          child: SingleChildScrollView(
            controller: _horizontalRightController,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: 2000,
              child: ListView.builder(
                controller: _rightScrollController,
                itemCount: allRows.length,
                itemExtent: 20.h,
                itemBuilder: (context, i) {
                  final (left, right) = allRows[i];
                  return _buildDiffRow(
                    right,
                    partner: left,
                    isLeft: false,
                    colors: colors,
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDiffRow(
    DiffLine? line, {
    DiffLine? partner,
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
          // Line number gutter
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
          Container(width: 1, color: colors.border.withOpacity(0.5)),
          SizedBox(width: 8.w),
          Expanded(
            child: _DiffLineText(
              line: line,
              partner: partner,
              isLeft: isLeft,
              baseColor: textColor,
            ),
          ),
        ],
      ),
    );
  }

  // ---- Unified view ----

  Widget _buildUnifiedView(FileDiff fileDiff, SemanticThemeColors colors) {
    final allLines = <DiffLine>[];
    for (final hunk in fileDiff.hunks) {
      allLines.addAll(hunk.lines);
    }
    // For each line, pre-compute its partner (the matching add for a del,
    // or matching del for an add) so word-level highlighting can fire.
    // Pairing is index-by-index inside each consecutive del/add run.
    final partners = List<DiffLine?>.filled(allLines.length, null);
    var i = 0;
    while (i < allLines.length) {
      if (allLines[i].type != DiffLineType.deletion) {
        i++;
        continue;
      }
      final delsStart = i;
      while (i < allLines.length &&
          allLines[i].type == DiffLineType.deletion) {
        i++;
      }
      final addsStart = i;
      while (i < allLines.length &&
          allLines[i].type == DiffLineType.addition) {
        i++;
      }
      final delsEnd = addsStart;
      final addsEnd = i;
      final delsLen = delsEnd - delsStart;
      final addsLen = addsEnd - addsStart;
      final pair = delsLen < addsLen ? delsLen : addsLen;
      for (var k = 0; k < pair; k++) {
        partners[delsStart + k] = allLines[addsStart + k];
        partners[addsStart + k] = allLines[delsStart + k];
      }
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: 2000,
        child: ListView.builder(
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
                          fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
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
                          fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                          fontSize: 11.sp,
                          color: colors.textSecondary.withOpacity(0.5),
                        ),
                      ),
                    ),
                  ),
                  Container(width: 1, color: colors.border.withOpacity(0.5)),
                  // Prefix (+/-)
                  SizedBox(
                    width: 16.w,
                    child: Text(
                      prefix,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
                        fontSize: 11.sp,
                        color: textColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Expanded(
                    child: _DiffLineText(
                      line: line,
                      partner: partners[i],
                      isLeft: line.type == DiffLineType.deletion,
                      baseColor: textColor,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Renders a single diff line, highlighting only the *changed tokens* when
/// the line has a partner on the other side (del↔add).
///
/// Falls back to a single-color [Text] for context lines, hunk headers,
/// or unpaired add/del runs (no partner = whole-line treatment).
class _DiffLineText extends StatelessWidget {
  final DiffLine line;
  final DiffLine? partner;
  final bool isLeft;
  final Color baseColor;

  const _DiffLineText({
    required this.line,
    required this.partner,
    required this.isLeft,
    required this.baseColor,
  });

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontFamily: GoogleFonts.jetBrainsMono().fontFamily,
      fontSize: 11.sp,
      color: baseColor,
      height: 1.4,
    );

    final canHighlight = partner != null &&
        ((line.type == DiffLineType.addition &&
                partner!.type == DiffLineType.deletion) ||
            (line.type == DiffLineType.deletion &&
                partner!.type == DiffLineType.addition));

    if (!canHighlight) {
      return Text(
        line.content,
        style: base,
        maxLines: 1,
        overflow: TextOverflow.clip,
      );
    }

    final result = isLeft
        ? wordDiff(line.content, partner!.content).left
        : wordDiff(partner!.content, line.content).right;

    // Slightly darker / saturated background just for the changed run.
    final highlight = line.type == DiffLineType.addition
        ? Colors.green.withOpacity(0.32)
        : Colors.red.withOpacity(0.32);

    return Text.rich(
      TextSpan(
        children: [
          for (final t in result)
            TextSpan(
              text: t.text,
              style: t.changed
                  ? base.copyWith(
                      backgroundColor: highlight,
                      fontWeight: FontWeight.w600,
                    )
                  : base,
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.clip,
    );
  }
}

// ---- Toggle button ----

class _ViewToggle extends StatelessWidget {
  final bool isUnified;
  final ValueChanged<bool> onChanged;
  final SemanticThemeColors colors;

  const _ViewToggle({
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
          _ToggleButton(
            label: 'Split',
            icon: Iconsax.slider_horizontal_copy,
            isActive: !isUnified,
            onTap: () => onChanged(false),
            colors: colors,
            isLeft: true,
          ),
          _ToggleButton(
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

class _ToggleButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;
  final SemanticThemeColors colors;
  final bool isLeft;

  const _ToggleButton({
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
          color: isActive ? colors.primary.withOpacity(0.15) : Colors.transparent,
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
            4.sW,
            Text(
              label,
              style: TextStyle(
                fontSize: 11.sp,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                color: isActive ? colors.primary : colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
