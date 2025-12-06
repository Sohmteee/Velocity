import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_iconly/flutter_iconly.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

class ProSuccessDialog extends StatefulWidget {
  const ProSuccessDialog({super.key});

  @override
  State<ProSuccessDialog> createState() => _ProSuccessDialogState();
}

class _ProSuccessDialogState extends State<ProSuccessDialog> {
  late ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 3),
    );
    _confettiController.play();
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
          child: Container(
            width: 500.w, // Slightly narrower than the pricing table
            decoration: BoxDecoration(
              color: context.semanticColors.background,
              borderRadius: BorderRadius.circular(24.r),
              border: Border.all(color: context.semanticColors.primary),
              boxShadow: [
                BoxShadow(
                  color: context.semanticColors.primary.withOpacity(0.2),
                  blurRadius: 60,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            padding: EdgeInsets.all(40.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Icon - App Logo
                Container(
                  padding: EdgeInsets.all(20.w),
                  decoration: BoxDecoration(
                    color: context.semanticColors.primary.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: SvgPicture.asset(
                    'assets/svg/icon.svg',
                    width: 48.w,
                    height: 48.h,
                    colorFilter: ColorFilter.mode(
                      context.semanticColors.primary,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
                24.sH,
                // Title
                Text(
                  'Welcome to Pro!',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.lexend(
                    fontSize: 28.sp,
                    fontWeight: FontWeight.bold,
                    color: context.semanticColors.textPrimary,
                  ),
                ),
                12.sH,
                // Subtitle
                Text(
                  'Thank you for upgrading. You now have full access to Velocity\'s most powerful features.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.lexend(
                    fontSize: 16.sp,
                    color: context.semanticColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                32.sH,
                // Features List
                Container(
                  padding: EdgeInsets.all(24.w),
                  decoration: BoxDecoration(
                    color: context.semanticColors.background.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: context.semanticColors.border),
                  ),
                  child: Column(
                    children: [
                      _buildFeatureItem(context, 'Advanced AI Models'),
                      12.sH,
                      _buildFeatureItem(context, 'All Commit Styles'),
                      12.sH,
                      _buildFeatureItem(context, 'All Open Tabs Watcher'),
                      12.sH,
                      _buildFeatureItem(context, 'Priority Support'),
                      12.sH,
                      _buildFeatureItem(context, 'High Context Window'),
                      12.sH,
                      _buildFeatureItem(context, 'Custom Commit Prompts'),
                    ],
                  ),
                ),
                32.sH,
                // Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.semanticColors.primary,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 20.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'Get Started',
                      style: GoogleFonts.lexend(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ConfettiWidget(
          confettiController: _confettiController,
          blastDirectionality: BlastDirectionality.explosive,
          shouldLoop: false,
          colors: const [
            Colors.green,
            Colors.blue,
            Colors.pink,
            Colors.orange,
            Colors.purple,
          ],
        ),
      ],
    );
  }

  Widget _buildFeatureItem(BuildContext context, String text) {
    return Row(
      children: [
        Icon(
          IconlyBold.tickSquare,
          size: 20.sp,
          color: context.semanticColors.primary,
        ),
        12.sW,
        Text(
          text,
          style: GoogleFonts.lexend(
            fontSize: 14.sp,
            color: context.semanticColors.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
