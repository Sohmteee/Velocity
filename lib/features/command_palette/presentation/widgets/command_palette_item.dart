import 'package:flutter/material.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/command_palette/domain/models/palette_command.dart';
import 'package:velocity/features/command_palette/domain/utils/fuzzy_match.dart';

class CommandPaletteItem extends StatefulWidget {
  final PaletteCommand command;
  final bool isSelected;
  final FuzzyMatchResult? matchResult;
  final VoidCallback onTap;

  const CommandPaletteItem({
    super.key,
    required this.command,
    required this.isSelected,
    this.matchResult,
    required this.onTap,
  });

  @override
  State<CommandPaletteItem> createState() => _CommandPaletteItemState();
}

class _CommandPaletteItemState extends State<CommandPaletteItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final isHighlighted = widget.isSelected || _isHovered;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
          color: isHighlighted
              ? colors.primaryWithOpacity
              : Colors.transparent,
          child: Row(
            children: [
              if (widget.command.icon != null) ...[
                Icon(
                  widget.command.icon,
                  size: 16.sp,
                  color: isHighlighted
                      ? colors.textPrimary
                      : colors.textSecondary,
                ),
                10.sW,
              ],
              Expanded(
                child: _buildLabel(colors, isHighlighted),
              ),
              if (widget.command.shortcutLabel != null) ...[
                8.sW,
                _ShortcutBadge(
                  label: widget.command.shortcutLabel!,
                  colors: colors,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(SemanticThemeColors colors, bool isHighlighted) {
    final label = widget.command.label;
    final matchedIndices = widget.matchResult?.matchedIndices ?? [];
    final baseColor =
        isHighlighted ? colors.textPrimary : colors.textPrimary;
    final highlightColor = colors.primary;

    if (matchedIndices.isEmpty) {
      return Text(
        label,
        style: TextStyle(
          color: baseColor,
          fontSize: 13.sp,
        ),
        overflow: TextOverflow.ellipsis,
      );
    }

    // Build RichText with matched characters highlighted
    final matchSet = matchedIndices.toSet();
    final spans = <TextSpan>[];

    for (int i = 0; i < label.length; i++) {
      spans.add(
        TextSpan(
          text: label[i],
          style: TextStyle(
            color: matchSet.contains(i) ? highlightColor : baseColor,
            fontWeight:
                matchSet.contains(i) ? FontWeight.bold : FontWeight.normal,
            fontSize: 13.sp,
          ),
        ),
      );
    }

    return RichText(
      text: TextSpan(children: spans),
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _ShortcutBadge extends StatelessWidget {
  final String label;
  final SemanticThemeColors colors;

  const _ShortcutBadge({
    required this.label,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: colors.hoverBackground,
        borderRadius: BorderRadius.circular(4.r),
        border: Border.all(color: colors.border, width: 0.5),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: 11.sp,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
