import 'package:flutter/material.dart';
import 'package:flutter_iconly/flutter_iconly.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/providers/paystack_providers.dart';
import 'package:velocity/core/services/pricing_service.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/auth/presentation/providers/auth_provider.dart';
import 'package:velocity/features/auth/presentation/providers/location_provider.dart';
import 'package:velocity/features/auth/presentation/screens/login_screen.dart';
import 'package:velocity/features/auth/presentation/widgets/pro_success_dialog.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

class ProFeaturesDialog extends ConsumerStatefulWidget {
  const ProFeaturesDialog({super.key});

  @override
  ConsumerState<ProFeaturesDialog> createState() => _ProFeaturesDialogState();
}

class _ProFeaturesDialogState extends ConsumerState<ProFeaturesDialog> {
  bool _isYearly = true; // Default to Yearly

  @override
  Widget build(BuildContext context) {
    final userCountryAsync = ref.watch(userCountryProvider);
    final pricingAsync = ref.watch(pricingProvider);
    final isNigerian = userCountryAsync.value == 'NG';

    // Default to hardcoded values if loading or error, otherwise use Firestore data
    final pricingData = pricingAsync.value;

    // Monthly Prices
    final monthlyNgn = pricingData?.ngnPrice;
    final monthlyUsd = pricingData?.usdPrice;

    // Yearly Prices
    final yearlyNgn = pricingData?.yearlyNgnPrice;
    final yearlyUsd = pricingData?.yearlyUsdPrice;

    final symbol = isNigerian ? '₦' : '\$';

    // Calculate display values
    String? proPriceDisplay;
    String? proPeriodDisplay;
    // String? savingsDisplay;

    if (_isYearly) {
      final price = isNigerian ? yearlyNgn : yearlyUsd;

      if (price != null) {
        final monthlyEq = price / 12;

        // Format monthly equivalent nicely
        // precision: 0 for NGN (no kobo in display usually), 2 for USD
        final monthlyEqStr = isNigerian
            ? NumberFormat('#,###').format(monthlyEq)
            : NumberFormat('#,##0.00').format(monthlyEq);

        proPriceDisplay = '$symbol$monthlyEqStr';
        proPeriodDisplay = '/month';
      }
    } else {
      final price = isNigerian ? monthlyNgn : monthlyUsd;
      if (price != null) {
        proPriceDisplay = '$symbol${NumberFormat('#,###.##').format(price)}';
        proPeriodDisplay = '/month';
      }
    }

    final isLoading = pricingAsync.isLoading;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
      child: Container(
        width: 800.w,
        constraints: BoxConstraints(maxHeight: 700.h),
        decoration: BoxDecoration(
          color: context.semanticColors.background,
          borderRadius: BorderRadius.circular(24.r),
          border: Border.all(color: context.semanticColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 32,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: Column(
          children: [
            // Header with Toggle
            _buildHeader(context),

            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Free Plan Column
                  Expanded(
                    child: _buildPlanColumn(
                      context,
                      title: 'Free',
                      price: isNigerian ? '₦0' : '\$0',
                      period: '/month',
                      features: [
                        _Feature('3 Active Projects', true),
                        _Feature('Basic AI Models', true),
                        _Feature('1 Commit Style', true),
                        _Feature('Single Tab Watcher', true),
                        _Feature('Community Support', true),
                        _Feature('High Context Window', false),
                        _Feature('Custom Commit Prompts', false),
                        _Feature('Semantic Commit Standards', false),
                        _Feature('Real-time Background Sync', false),
                        _Feature('Smart Conflict Detection', false),
                      ],
                      isPro: false,
                      isLoading: false,
                    ),
                  ),
                  // Divider
                  Container(width: 1, color: context.semanticColors.border),
                  // Pro Plan Column
                  Expanded(
                    child: _buildPlanColumn(
                      context,
                      title: 'Pro',
                      price: proPriceDisplay,
                      period: proPeriodDisplay,
                      // subtitle: savingsDisplay,
                      features: [
                        _Feature('10 Active Projects', true),
                        _Feature('Advanced AI Models', true),
                        _Feature('5 Commit Styles', true),
                        _Feature('Multi-Tab Watcher', true),
                        _Feature('Priority Support', true),
                        _Feature('High Context Window', true),
                        _Feature('Custom Commit Prompts', true),
                        _Feature('Semantic Commit Standards', true),
                        _Feature('Real-time Background Sync', true),
                        _Feature('Smart Conflict Detection', true),
                      ],
                      isPro: true,
                      isLoading: isLoading,
                      onUpgrade: () async {
                        final user = ref.read(currentUserProvider);
                        if (user == null) {
                          Navigator.of(context).pop(); // Close dialog
                          showDialog(
                            context: context,
                            builder: (context) => LoginScreen(
                              onLoginSuccess: () {
                                showDialog(
                                  context: context,
                                  builder: (context) =>
                                      const ProFeaturesDialog(),
                                );
                              },
                            ),
                          );
                          return;
                        }

                        if (pricingData == null) {
                          SnackbarUtils.showError(
                            context,
                            message:
                                'Unable to fetch pricing. Please check your internet connection.',
                          );
                          return;
                        }

                        // Calculate amount in kobo (NGN * 100)
                        final double? priceToCharge = _isYearly
                            ? (isNigerian ? yearlyNgn : yearlyUsd)
                            : (isNigerian ? monthlyNgn : monthlyUsd);

                        if (priceToCharge == null) {
                          SnackbarUtils.showError(
                            context,
                            message: 'Pricing information unavailable.',
                          );
                          return;
                        }

                        try {
                          // Show loading indicator
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (context) => const Center(
                              child: CircularProgressIndicator(),
                            ),
                          );

                          // Initialize Paystack Transaction
                          final paystackService = ref.read(
                            paystackServiceProvider,
                          );

                          final amountInKobo = (priceToCharge * 100)
                              .toInt()
                              .toString();

                          final transactionData = await paystackService
                              .initializeTransaction(
                                email: user.email ?? 'no-email@velocity.app',
                                amount: amountInKobo,
                              );

                          // Close loading indicator
                          if (context.mounted) Navigator.of(context).pop();

                          final authUrl = transactionData['authorization_url'];
                          final reference = transactionData['reference'];
                          debugPrint(
                            'Pro: Got auth URL and reference: $reference',
                          );

                          // IMPORTANT: Capture the notifier BEFORE popping any dialogs
                          // Otherwise ref becomes invalid after widget unmounts
                          final settingsNotifier = ref.read(
                            settingsProvider.notifier,
                          );

                          if (await canLaunchUrl(Uri.parse(authUrl))) {
                            debugPrint('Pro: Launching browser for payment...');
                            await launchUrl(Uri.parse(authUrl));

                            // Show Verification Dialog (replaces the current dialog)
                            if (context.mounted) {
                              // First close the Pro dialog
                              Navigator.of(context).pop();

                              // Then show verification dialog
                              showDialog(
                                context: context,
                                barrierDismissible: false,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text('Complete Payment'),
                                  content: const Text(
                                    'Please complete the payment in your browser. Once done, click the button below.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(dialogContext).pop(),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () async {
                                        debugPrint(
                                          'Pro: User clicked "I have paid"',
                                        );
                                        // Show loading with server verification message
                                        showDialog(
                                          context: dialogContext,
                                          barrierDismissible: false,
                                          builder: (_) => AlertDialog(
                                            content: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const CircularProgressIndicator(),
                                                16.sH,
                                                Text(
                                                  'Verifying payment...',
                                                  style: GoogleFonts.lexend(
                                                    fontSize: 14.sp,
                                                  ),
                                                ),
                                                8.sH,
                                                Text(
                                                  'This may take a few seconds',
                                                  style: GoogleFonts.lexend(
                                                    fontSize: 12.sp,
                                                    color: Colors.grey,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );

                                        // Get auth service for server-side verification
                                        final authService = ref.read(
                                          authServiceProvider,
                                        );

                                        debugPrint(
                                          'Pro: Running parallel verification...',
                                        );

                                        // Run both verifications in parallel
                                        final serverFuture = authService
                                            .waitForProActivation(
                                              timeout: const Duration(
                                                seconds: 10,
                                              ),
                                              pollInterval: const Duration(
                                                seconds: 2,
                                              ),
                                            )
                                            .then((result) => (
                                                  'server',
                                                  result,
                                                ));

                                        final clientFuture = paystackService
                                            .verifyTransaction(reference)
                                            .then((result) => (
                                                  'client',
                                                  result,
                                                ));

                                        // Use whichever succeeds first (returns true)
                                        bool verified = false;
                                        String verificationSource = 'none';

                                        try {
                                          // Wait for first successful verification
                                          final results = await Future.wait([
                                            serverFuture,
                                            clientFuture,
                                          ]);

                                          // Check results - prefer server if both succeed
                                          for (final result in results) {
                                            if (result.$2) {
                                              verified = true;
                                              verificationSource = result.$1;
                                              break;
                                            }
                                          }
                                        } catch (e) {
                                          debugPrint(
                                            'Pro: Verification error: $e',
                                          );
                                        }

                                        debugPrint(
                                          'Pro: Verification result: $verified (source: $verificationSource)',
                                        );

                                        // Close loading
                                        if (dialogContext.mounted) {
                                          Navigator.of(dialogContext).pop();
                                        }

                                        if (verified) {
                                          debugPrint(
                                            'Pro: Payment verified! Upgrading user...',
                                          );

                                          if (dialogContext.mounted) {
                                            // Get the root navigator context BEFORE popping
                                            final rootContext = Navigator.of(
                                              dialogContext,
                                              rootNavigator: true,
                                            ).context;

                                            // Close verify dialog
                                            Navigator.of(dialogContext).pop();

                                            // Upgrade user (using captured notifier)
                                            // Only set locally if we did client-side verification
                                            if (verificationSource == 'client') {
                                              debugPrint(
                                                'Pro: Calling setIsPro(true) for client-side...',
                                              );
                                              await settingsNotifier.setIsPro(
                                                true,
                                              );
                                            } else {
                                              // Server already set isPro, just sync settings
                                              debugPrint(
                                                'Pro: Server verified, refreshing settings...',
                                              );
                                              await authService
                                                  .refreshProStatusFromFirestore();
                                            }
                                            debugPrint(
                                              'Pro: Pro status updated!',
                                            );

                                            // Show Success Dialog using root context
                                            debugPrint(
                                              'Pro: Showing success dialog...',
                                            );
                                            showDialog(
                                              context: rootContext,
                                              barrierDismissible: true,
                                              builder: (_) =>
                                                  const ProSuccessDialog(),
                                            );
                                          }
                                        } else {
                                          debugPrint(
                                            'Pro: Verification FAILED!',
                                          );
                                          if (dialogContext.mounted) {
                                            SnackbarUtils.showError(
                                              dialogContext,
                                              message:
                                                  'Payment verification failed. Please try again or contact support.',
                                            );
                                          }
                                        }
                                      },
                                      child: const Text('I have paid'),
                                    ),
                                  ],
                                ),
                              );
                            }
                          } else {
                            throw 'Could not launch $authUrl';
                          }
                        } catch (e) {
                          // Close loading if open (simplified error handling)
                          if (context.mounted) Navigator.of(context).pop();
                          debugPrint('Payment Error: $e');
                          if (context.mounted) {
                            SnackbarUtils.showError(
                              context,
                              message: 'Payment Initialization Failed: $e',
                            );
                          }
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(24.w, 24.h, 24.w, 0),
      child: Column(
        children: [
          Text(
            'Unlock Your Full Potential',
            style: GoogleFonts.lexend(
              fontSize: 28.sp,
              fontWeight: FontWeight.bold,
              color: context.semanticColors.textPrimary,
              height: 1.2,
            ),
            textAlign: TextAlign.center,
          ),
          8.sH,
          Text(
            'Supercharge your workflow with advanced features designed for power users.',
            style: GoogleFonts.lexend(
              fontSize: 16.sp,
              color: context.semanticColors.textSecondary,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          16.sH,
          // Sliding Billing Toggle
          Container(
            width: 360.w,
            height: 52.h,
            padding: EdgeInsets.all(4.w),
            decoration: BoxDecoration(
              color: context.semanticColors.cardBackground,
              borderRadius: BorderRadius.circular(100.r),
              border: Border.all(color: context.semanticColors.border),
            ),
            child: Stack(
              children: [
                // The Slider
                AnimatedAlign(
                  alignment: _isYearly
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOutCubic,
                  child: Container(
                    width: 176.w,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: context.semanticColors.primary,
                      borderRadius: BorderRadius.circular(100.r),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
                // The Text Labels
                Row(
                  children: [
                    _buildSlidingToggleOption(
                      title: 'Monthly',
                      isSelected: !_isYearly,
                      onTap: () => setState(() => _isYearly = false),
                    ),
                    _buildSlidingToggleOption(
                      title: 'Yearly (Save ~20%)',
                      isSelected: _isYearly,
                      onTap: () => setState(() => _isYearly = true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlidingToggleOption({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.translucent,
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: GoogleFonts.lexend(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : context.semanticColors.textSecondary,
            ),
            child: Text(title),
          ),
        ),
      ),
    );
  }

  Widget _buildPlanColumn(
    BuildContext context, {
    required String title,
    required String? price,
    required String? period,
    required List<_Feature> features,
    required bool isPro,
    bool isLoading = false,
    // String? subtitle,
    VoidCallback? onUpgrade,
  }) {
    return Container(
      padding: EdgeInsets.all(24.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Plan Title
          Row(
            children: [
              Text(
                title,
                style: GoogleFonts.lexend(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: isPro
                      ? context.semanticColors.primary
                      : context.semanticColors.textPrimary,
                ),
              ),
              if (isPro) ...[
                8.sW,
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 6.h,
                  ),
                  decoration: BoxDecoration(
                    color: context.semanticColors.primary,
                    borderRadius: BorderRadius.circular(99.r),
                  ),
                  child: Text(
                    'RECOMMENDED',
                    style: GoogleFonts.lexend(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
          10.sH,
          // Price
          if (price != null) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Skeletonizer(
                      enabled: isLoading,
                      child: Text(
                        price,
                        style: GoogleFonts.lexend(
                          fontSize: 32.sp,
                          fontWeight: FontWeight.bold,
                          color: context.semanticColors.textPrimary,
                        ),
                      ),
                    ),
                    if (period != null) ...[
                      4.sW,
                      Text(
                        period,
                        style: GoogleFonts.lexend(
                          fontSize: 14.sp,
                          color: context.semanticColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
                // if (subtitle != null) ...[
                //   4.sH,
                //   Text(
                //     subtitle,
                //     style: GoogleFonts.lexend(
                //       fontSize: 12.sp,
                //       fontWeight: FontWeight.w600,
                //       color: Colors.green,
                //     ),
                //   ),
                // ],
              ],
            ),
          ],
          12.sH,
          // Features
          Expanded(
            child: ListView.separated(
              itemCount: features.length,
              separatorBuilder: (_, _) => 12.sH,
              itemBuilder: (context, index) {
                final feature = features[index];
                return Row(
                  children: [
                    Icon(
                      feature.included
                          ? IconlyBold.tickSquare
                          : IconlyLight.closeSquare,
                      size: 20.sp,
                      color: feature.included
                          ? (isPro
                                ? context.semanticColors.primary
                                : Colors.green)
                          : context.semanticColors.textSecondary.withOpacity(
                              0.5,
                            ),
                    ),
                    12.sW,
                    Text(
                      feature.text,
                      style: GoogleFonts.lexend(
                        fontSize: 14.sp,
                        color: feature.included
                            ? context.semanticColors.textPrimary
                            : context.semanticColors.textSecondary,
                        decoration: feature.included
                            ? null
                            : TextDecoration.lineThrough,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          if (isPro) ...[
            24.sH,
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onUpgrade,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.semanticColors.primary,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 20.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Upgrade to Pro',
                  style: GoogleFonts.lexend(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ] else ...[
            24.sH,
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () {}, // Already on free
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.semanticColors.textPrimary,
                  side: BorderSide(color: context.semanticColors.border),
                  padding: EdgeInsets.symmetric(vertical: 20.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                ),
                child: Text(
                  'Current Plan',
                  style: GoogleFonts.lexend(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Feature {
  final String text;
  final bool included;

  _Feature(this.text, this.included);
}
