import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:toastification/toastification.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/firestore_service.dart';
import 'package:velocity/core/services/flutterwave_service.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/auth/domain/models/user_model.dart';
import 'package:velocity/features/auth/presentation/providers/auth_provider.dart';
import 'package:velocity/features/auth/presentation/widgets/pro_features_dialog.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(authStateProvider);
    final user = userAsync.value;
    final settings = ref.watch(settingsProvider);
    final isPro = settings.isPro;

    if (user == null) {
      return Center(
        child: Text(
          'Please sign in to view your profile',
          style: GoogleFonts.lexend(
            fontSize: 16.sp,
            color: context.semanticColors.textSecondary,
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.all(40.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with back button
          _buildHeader(context, ref),
          32.sH,
          // Profile Card with logout button
          _buildProfileCard(context, ref, user, isPro),
          24.sH,
          // Subscription Card
          _buildSubscriptionCard(context, ref, user, isPro),
          24.sH,
          // GitHub Stats Card
          _buildGitHubStatsCard(context, user),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: context.semanticColors.textPrimary,
          ),
          onPressed: () {
            ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.home);
          },
        ),
        12.sW,
        Text(
          'Profile',
          style: GoogleFonts.lexend(
            fontSize: 24.sp,
            fontWeight: FontWeight.bold,
            color: context.semanticColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildProfileCard(
    BuildContext context,
    WidgetRef ref,
    User user,
    bool isPro,
  ) {
    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: context.semanticColors.cardBackground,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: context.semanticColors.border),
      ),
      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 48.r,
            backgroundImage: user.photoURL != null && user.photoURL!.isNotEmpty
                ? NetworkImage(user.photoURL!)
                : null,
            backgroundColor: context.semanticColors.primary.withOpacity(0.1),
            child: user.photoURL == null || user.photoURL!.isEmpty
                ? Text(
                    user.displayName?.isNotEmpty == true
                        ? user.displayName![0].toUpperCase()
                        : 'U',
                    style: GoogleFonts.lexend(
                      fontSize: 32.sp,
                      fontWeight: FontWeight.bold,
                      color: context.semanticColors.primary,
                    ),
                  )
                : null,
          ),
          24.sW,
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.displayName ?? 'User',
                        style: GoogleFonts.lexend(
                          fontSize: 24.sp,
                          fontWeight: FontWeight.bold,
                          color: context.semanticColors.textPrimary,
                        ),
                      ),
                    ),
                    if (isPro) ...[
                      12.sW,
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20.r),
                          border: Border.all(
                            color: Colors.amber.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified,
                              size: 14.sp,
                              color: Colors.amber,
                            ),
                            4.sW,
                            Text(
                              'Pro',
                              style: GoogleFonts.lexend(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.amber.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                8.sH,
                Text(
                  user.email ?? '',
                  style: GoogleFonts.lexend(
                    fontSize: 14.sp,
                    color: context.semanticColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          // Logout button
          OutlinedButton.icon(
            onPressed: () => _showLogoutConfirmation(context, ref),
            icon: SvgPicture.asset(
              'assets/svg/user-logout.svg',
              height: 16.sp,
              colorFilter: const ColorFilter.mode(Colors.red, BlendMode.srcIn),
            ),
            label: Text(
              'Log Out',
              style: GoogleFonts.lexend(
                fontSize: 13.sp,
                fontWeight: FontWeight.w500,
                color: Colors.red,
              ),
            ),
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
              side: BorderSide(color: Colors.red.withOpacity(0.3)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionCard(
    BuildContext context,
    WidgetRef ref,
    User user,
    bool isPro,
  ) {
    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: isPro
            ? Colors.amber.withOpacity(0.05)
            : context.semanticColors.cardBackground,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: isPro
              ? Colors.amber.withOpacity(0.3)
              : context.semanticColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isPro ? Icons.star : Icons.star_border,
                size: 24.sp,
                color: isPro
                    ? Colors.amber
                    : context.semanticColors.textSecondary,
              ),
              12.sW,
              Text(
                'Subscription',
                style: GoogleFonts.lexend(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                  color: context.semanticColors.textPrimary,
                ),
              ),
            ],
          ),
          16.sH,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isPro ? 'Velocity Pro Active' : 'Free Plan',
                      style: GoogleFonts.lexend(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w500,
                        color: isPro
                            ? Colors.amber.shade700
                            : context.semanticColors.textPrimary,
                      ),
                    ),
                    if (isPro) ...[
                      8.sH,
                      // Plan type and expiry
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 4.h,
                            ),
                            decoration: BoxDecoration(
                              color: context.semanticColors.primary.withOpacity(
                                0.1,
                              ),
                              borderRadius: BorderRadius.circular(6.r),
                            ),
                            child: Text(
                              user.planType,
                              style: GoogleFonts.lexend(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w500,
                                color: context.semanticColors.primary,
                              ),
                            ),
                          ),
                          16.sW,
                          if (user.nextChargeDate != null) ...[
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 14.sp,
                              color: context.semanticColors.textSecondary,
                            ),
                            6.sW,
                            Text(
                              'Next billing: ${DateFormat('MMM d, yyyy').format(user.nextChargeDate!)}',
                              style: GoogleFonts.lexend(
                                fontSize: 12.sp,
                                color: context.semanticColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                    12.sH,
                    Text(
                      isPro
                          ? 'You have access to all Pro features including advanced AI models, multi-tab watching, and priority support.'
                          : 'Upgrade to Pro for advanced AI models, multi-tab watching, and more.',
                      style: GoogleFonts.lexend(
                        fontSize: 13.sp,
                        color: context.semanticColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          20.sH,
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                if (isPro) {
                  _showManageSubscriptionDialog(context, ref, user);
                } else {
                  showDialog(
                    context: context,
                    builder: (_) => const ProFeaturesDialog(),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: isPro
                    ? Colors.amber.withOpacity(0.1)
                    : context.semanticColors.primary,
                foregroundColor: isPro ? Colors.amber.shade700 : Colors.white,
                elevation: 0,
                padding: EdgeInsets.symmetric(vertical: 14.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              child: Text(
                isPro ? 'Manage Subscription' : 'Upgrade to Pro',
                style: GoogleFonts.lexend(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGitHubStatsCard(BuildContext context, User user) {
    // These would come from the Firestore user document
    // For now we'll show what we have access to
    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: context.semanticColors.cardBackground,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: context.semanticColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SvgPicture.asset(
                'assets/svg/github.svg',
                width: 24.w,
                height: 24.w,
                colorFilter: ColorFilter.mode(
                  context.semanticColors.textPrimary,
                  BlendMode.srcIn,
                ),
              ),
              12.sW,
              Text(
                'GitHub',
                style: GoogleFonts.lexend(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                  color: context.semanticColors.textPrimary,
                ),
              ),
              const Spacer(),
              if (user.githubProfileUrl != null)
                TextButton.icon(
                  onPressed: () {
                    launchUrl(Uri.parse(user.githubProfileUrl!));
                  },
                  icon: Icon(
                    Icons.open_in_new,
                    size: 16.sp,
                    color: context.semanticColors.primary,
                  ),
                  label: Text(
                    'View Profile',
                    style: GoogleFonts.lexend(
                      fontSize: 13.sp,
                      color: context.semanticColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          20.sH,
          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  context,
                  'Public Repos',
                  user.publicRepos?.toString() ?? '0',
                  Icons.folder_outlined,
                ),
              ),
              24.sW,
              Expanded(
                child: _buildStatItem(
                  context,
                  'Followers',
                  user.followers?.toString() ?? '0',
                  Icons.people_outlined,
                ),
              ),
              24.sW,
              Expanded(
                child: _buildStatItem(
                  context,
                  'Following',
                  user.following?.toString() ?? '0',
                  Icons.person_add_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: context.semanticColors.background,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: context.semanticColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 24.sp, color: context.semanticColors.primary),
          12.sH,
          Text(
            value,
            style: GoogleFonts.lexend(
              fontSize: 24.sp,
              fontWeight: FontWeight.bold,
              color: context.semanticColors.textPrimary,
            ),
          ),
          4.sH,
          Text(
            label,
            style: GoogleFonts.lexend(
              fontSize: 12.sp,
              color: context.semanticColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showLogoutConfirmation(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.semanticColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        title: Text(
          'Log Out',
          style: GoogleFonts.lexend(
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: context.semanticColors.textPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to log out?',
          style: GoogleFonts.lexend(
            fontSize: 14.sp,
            color: context.semanticColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(
                color: context.semanticColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.withOpacity(0.1),
              foregroundColor: Colors.red,
              elevation: 0,
            ),
            child: Text(
              'Log Out',
              style: GoogleFonts.lexend(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authServiceProvider).signOut();
      ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.home);
    }
  }

  void _showManageSubscriptionDialog(
    BuildContext context,
    WidgetRef ref,
    User user,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.semanticColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        title: Text(
          'Manage Subscription',
          style: GoogleFonts.lexend(
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: context.semanticColors.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Plan Info
            _buildSubscriptionInfoRow(
              context,
              'Plan',
              'Velocity Pro (${user.planType})',
            ),
            12.sH,
            _buildSubscriptionInfoRow(
              context,
              'Status',
              user.subscriptionStatus?.toUpperCase() ?? 'ACTIVE',
            ),
            if (user.nextChargeDate != null) ...[
              12.sH,
              _buildSubscriptionInfoRow(
                context,
                'Next Billing',
                DateFormat('MMM d, yyyy').format(user.nextChargeDate!),
              ),
            ],
            24.sH,
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.05),
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: Colors.red.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.red,
                    size: 20.sp,
                  ),
                  12.sW,
                  Expanded(
                    child: Text(
                      'Cancelling will revoke Pro features immediately.',
                      style: GoogleFonts.lexend(
                        fontSize: 12.sp,
                        color: Colors.red.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Close',
              style: GoogleFonts.lexend(
                color: context.semanticColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _showCancelConfirmation(context, ref, user);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.withOpacity(0.1),
              foregroundColor: Colors.red,
              elevation: 0,
            ),
            child: Text(
              'Cancel Subscription',
              style: GoogleFonts.lexend(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCancelConfirmation(
    BuildContext context,
    WidgetRef ref,
    User user,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: context.semanticColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        title: Text(
          'Cancel Subscription?',
          style: GoogleFonts.lexend(
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: Colors.red,
          ),
        ),
        content: Text(
          'Are you sure you want to cancel your Pro subscription? You will lose access to all Pro features immediately.',
          style: GoogleFonts.lexend(
            fontSize: 14.sp,
            color: context.semanticColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'Keep Subscription',
              style: GoogleFonts.lexend(
                color: context.semanticColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: Text(
              'Yes, Cancel',
              style: GoogleFonts.lexend(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _cancelSubscription(context, ref, user);
    }
  }

  Future<void> _cancelSubscription(
    BuildContext context,
    WidgetRef ref,
    User user,
  ) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: context.semanticColors.background,
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            16.sW,
            Text(
              'Cancelling subscription...',
              style: GoogleFonts.lexend(
                color: context.semanticColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );

    try {
      // Fetch subscription code from Firestore subscriptions collection
      final firestore = ref.read(firestoreServiceProvider);
      final subscriptionDoc = await firestore.getDocument(
        'subscriptions',
        user.uid,
      );

      String? subscriptionId;
      if (subscriptionDoc != null) {
        final subData = Map<String, dynamic>.from(subscriptionDoc as Map);
        subscriptionId = subData['flutterwaveSubscriptionId'] as String?;
        debugPrint('Cancel: Found subscription ID: $subscriptionId');
      }

      if (subscriptionId == null || subscriptionId.isEmpty) {
        if (context.mounted) Navigator.pop(context);
        if (context.mounted) {
          toastification.show(
            context: context,
            type: ToastificationType.error,
            style: ToastificationStyle.flat,
            title: const Text('Cannot Cancel'),
            description: const Text(
              'Subscription ID not found. Please contact support.',
            ),
            autoCloseDuration: const Duration(seconds: 5),
          );
        }
        return;
      }

      final flutterwaveService = FlutterwaveService();
      final result = await flutterwaveService.cancelSubscription(
        subscriptionId: subscriptionId,
      );

      // Close loading dialog
      if (context.mounted) Navigator.pop(context);

      if (result['success'] == true) {
        // Update local settings
        final settingsNotifier = ref.read(settingsProvider.notifier);
        settingsNotifier.setIsPro(false);

        // Refresh auth state to get updated subscription info
        await ref.read(authServiceProvider).refreshProStatusFromFirestore();

        if (context.mounted) {
          toastification.show(
            context: context,
            type: ToastificationType.success,
            style: ToastificationStyle.flat,
            title: const Text('Subscription Cancelled'),
            description: const Text(
              'Your Pro subscription has been cancelled.',
            ),
            autoCloseDuration: const Duration(seconds: 4),
          );

          // Navigate back to home
          ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.home);
        }
      } else {
        if (context.mounted) {
          toastification.show(
            context: context,
            type: ToastificationType.error,
            style: ToastificationStyle.flat,
            title: const Text('Cancellation Failed'),
            description: Text(result['message'] ?? 'Please try again later.'),
            autoCloseDuration: const Duration(seconds: 5),
          );
        }
      }
    } catch (e) {
      // Close loading dialog
      if (context.mounted) Navigator.pop(context);

      if (context.mounted) {
        toastification.show(
          context: context,
          type: ToastificationType.error,
          style: ToastificationStyle.flat,
          title: const Text('Error'),
          description: Text('Failed to cancel subscription: $e'),
          autoCloseDuration: const Duration(seconds: 5),
        );
      }
    }
  }

  Widget _buildSubscriptionInfoRow(
    BuildContext context,
    String label,
    String value,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.lexend(
            fontSize: 14.sp,
            color: context.semanticColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.lexend(
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            color: context.semanticColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
