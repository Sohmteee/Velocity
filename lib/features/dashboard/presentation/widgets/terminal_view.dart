import 'package:flutter/material.dart';
import 'package:gitpilot/core/utils/responsive.dart';

class TerminalView extends StatelessWidget {
  final String output;

  const TerminalView({super.key, required this.output});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: 16.padAll,
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E), // VS Code Dark
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.white10),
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
              Icon(Icons.terminal, color: Colors.white54, size: 16.sp),
              8.sW,
              Text(
                'TERMINAL',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          Divider(color: Colors.white10, height: 24.h),
          // Terminal Content
          Expanded(
            child: SingleChildScrollView(
              child: SelectableText(
                output,
                style: TextStyle(
                  color: const Color(0xFFD4D4D4), // VS Code Text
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
