import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

class TabLimitWarningDialog extends ConsumerWidget {
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const TabLimitWarningDialog({
    super.key,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = ref.watch(projectTabsProvider);
    final oldestTab = tabs.isNotEmpty ? tabs.first : null;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      backgroundColor: context.semanticColors.background,
      title: Row(
        children: [
          Icon(Iconsax.warning_2_copy, color: Colors.orange, size: 24.sp),
          12.sW,
          Text(
            'Tab Limit Reached',
            style: GoogleFonts.lexend(
              fontWeight: FontWeight.bold,
              fontSize: 18.sp,
              color: context.semanticColors.textPrimary,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'You have reached the maximum number of open tabs.',
            style: GoogleFonts.lexend(
              fontSize: 14.sp,
              color: context.semanticColors.textPrimary,
            ),
          ),
          12.sH,
          if (oldestTab != null) ...[
            Text(
              'Opening this project will close your oldest tab:',
              style: GoogleFonts.lexend(
                fontSize: 14.sp,
                color: context.semanticColors.textSecondary,
              ),
            ),
            8.sH,
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: context.semanticColors.cardBackground,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: context.semanticColors.border),
              ),
              child: Row(
                children: [
                  SvgPicture.asset(
                    'assets/svg/folder-open.svg',
                    width: 16.w,
                    height: 16.w,
                    colorFilter: ColorFilter.mode(
                      context.semanticColors.textSecondary,
                      BlendMode.srcIn,
                    ),
                  ),
                  8.sW,
                  Expanded(
                    child: Text(
                      oldestTab.name,
                      style: GoogleFonts.lexend(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: context.semanticColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            12.sH,
          ],
          Text(
            'Do you want to proceed?',
            style: GoogleFonts.lexend(
              fontSize: 14.sp,
              color: context.semanticColors.textPrimary,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: onCancel,
          child: Text(
            'Cancel',
            style: GoogleFonts.lexend(
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
              color: context.semanticColors.textSecondary,
            ),
          ),
        ),
        FilledButton(
          onPressed: onConfirm,
          style: FilledButton.styleFrom(
            backgroundColor: context.semanticColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8.r),
            ),
          ),
          child: Text(
            'Replace Oldest',
            style: GoogleFonts.lexend(
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
