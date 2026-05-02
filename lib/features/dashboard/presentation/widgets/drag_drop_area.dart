import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

class DragDropArea extends StatelessWidget {
  final VoidCallback onTap;

  const DragDropArea({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: context.semanticColors.cardBackground,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: context.semanticColors.border, width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: 24.padAll,
              decoration: BoxDecoration(
                color: context.semanticColors.primaryWithOpacity,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Iconsax.cloud_add_copy,
                size: 48.sp,
                color: context.semanticColors.primary,
              ),
            ),
            24.sH,
            Text(
              'Drag & Drop Folder',
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 18.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            8.sH,
            Text(
              'or click to browse',
              style: TextStyle(
                color: context.semanticColors.textSecondary,
                fontSize: 14.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
