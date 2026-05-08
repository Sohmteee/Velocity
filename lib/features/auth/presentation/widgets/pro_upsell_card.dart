import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/config/paywall_config.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/auth/presentation/widgets/pro_features_dialog.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

class ProUpsellCard extends ConsumerWidget {
  const ProUpsellCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // No paywall in this build → no upsell. Otherwise hide once Pro.
    if (!PaywallConfig.enabled) return const SizedBox.shrink();
    final isPro = ref.watch(settingsProvider.select((s) => s.isPro));
    if (isPro) return const SizedBox.shrink();

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      padding: 16.padAll,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            context.semanticColors.primary.withOpacity(0.1),
            context.semanticColors.primary.withOpacity(0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: context.semanticColors.primary.withOpacity(0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Iconsax.star_1_copy, color: Colors.amber, size: 20.sp),
              8.sW,
              Expanded(
                child: Text(
                  'Unlock Full Potential',
                  style: GoogleFonts.lexend(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: context.semanticColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          8.sH,
          Text(
            'Experience the full power of Velocity with advanced AI models, seamless cloud sync, and exclusive pro tools.',
            style: GoogleFonts.lexend(
              fontSize: 12.sp,
              color: context.semanticColors.textSecondary,
            ),
          ),
          12.sH,
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => const ProFeaturesDialog(),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: context.semanticColors.primary,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 8.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6.r),
                ),
              ),
              child: Text(
                'Explore Features',
                style: GoogleFonts.lexend(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
