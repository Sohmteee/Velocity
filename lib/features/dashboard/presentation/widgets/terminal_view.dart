import 'package:flutter/material.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

class TerminalView extends StatelessWidget {
  final String output;

  const TerminalView({super.key, required this.output});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: 16.padAll,
      decoration: BoxDecoration(
        color: context.semanticColors.cardBackground, // VS Code Dark
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: context.semanticColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 10.r,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Terminal Header
          Row(
            children: [
              Icon(
                Icons.terminal,
                color: context.semanticColors.textSecondary,
                size: 16.sp,
              ),
              8.sW,
              Text(
                'TERMINAL',
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          Divider(color: context.semanticColors.border, height: 24.h),
          // Terminal Content
          Expanded(
            child: SingleChildScrollView(
              child: SelectableText(
                output,
                style: TextStyle(
                  color: context.semanticColors.textPrimary, // VS Code Text
                  fontFamily: 'Consolas',
                  fontSize: 13.sp,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
