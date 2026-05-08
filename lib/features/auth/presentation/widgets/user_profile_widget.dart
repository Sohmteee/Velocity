import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/config/paywall_config.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/auth/presentation/providers/auth_provider.dart';
import 'package:velocity/features/auth/presentation/screens/login_screen.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

class UserProfileWidget extends ConsumerWidget {
  const UserProfileWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(authStateProvider);
    final user = userAsync.value;
    final isLoggedIn = user != null;
    final userAvatarUrl = user?.photoURL ?? '';
    final userName = user?.displayName ?? 'User';

    final settingsIsPro =
        ref.watch(settingsProvider.select((s) => s.isPro));
    // When paywall is off, every user reads as Pro everywhere.
    final isPro = !PaywallConfig.enabled || settingsIsPro;

    if (!isLoggedIn) {
      return InkWell(
        onTap: () {
          showDialog(
            context: context,
            builder: (context) => const LoginScreen(),
          );
        },
        borderRadius: BorderRadius.circular(8.r),
        child: Container(
          padding: 12.padAll,
          decoration: BoxDecoration(
            color: context.semanticColors.sidebarBackground,
            borderRadius: BorderRadius.circular(8.r),
            border: Border.all(color: context.semanticColors.border),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16.r,
                backgroundColor: context.semanticColors.primary.withOpacity(
                  0.1,
                ),
                child: SvgPicture.asset(
                  'assets/svg/github.svg',
                  width: 18.sp,
                  colorFilter: ColorFilter.mode(
                    context.semanticColors.primary,
                    BlendMode.srcIn,
                  ),
                ),
              ),
              12.sW,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sign In',
                      style: GoogleFonts.lexend(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                        color: context.semanticColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Sync settings',
                      style: GoogleFonts.lexend(
                        fontSize: 12.sp,
                        color: context.semanticColors.textSecondary,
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

    return InkWell(
      onTap: () {
        // Navigate to profile screen
        ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.profile);
        ref.read(activeTabPathProvider.notifier).set(null);
      },
      borderRadius: BorderRadius.circular(8.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: context.semanticColors.sidebarBackground,
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(color: context.semanticColors.border),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 14.r,
              backgroundImage: userAvatarUrl.isNotEmpty
                  ? NetworkImage(userAvatarUrl)
                  : null,
              onBackgroundImageError: userAvatarUrl.isNotEmpty
                  ? (_, _) {}
                  : null,
              backgroundColor: context.semanticColors.primary.withOpacity(0.1),
              child: userAvatarUrl.isEmpty
                  ? Text(
                      userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
                      style: TextStyle(
                        color: context.semanticColors.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.sp,
                      ),
                    )
                  : null,
            ),
            8.sW,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.lexend(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w500,
                            color: context.semanticColors.textPrimary,
                          ),
                        ),
                      ),
                      if (isPro) ...[
                        4.sW,
                        Icon(Iconsax.verify_copy, size: 12.sp, color: Colors.amber),
                      ],
                    ],
                  ),
                  Text(
                    '${isPro ? 'Pro' : 'Free'} User',
                    style: GoogleFonts.lexend(
                      fontSize: 11.sp,
                      color: context.semanticColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 24.w,
              height: 24.w,
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: SvgPicture.asset(
                  'assets/svg/user-logout.svg',
                  height: 14.sp,
                  colorFilter: ColorFilter.mode(
                    context.semanticColors.textSecondary,
                    BlendMode.srcIn,
                  ),
                ),
                onPressed: () => _showLogoutConfirmation(context, ref),
              ),
            ),
          ],
        ),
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
        insetPadding: 24.padAll,
        contentPadding: 24.padAll,
        actionsPadding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 24.h),
        constraints: BoxConstraints(maxWidth: 400.w),
        title: Row(
          children: [
            SvgPicture.asset(
              'assets/svg/user-logout.svg',
              colorFilter: ColorFilter.mode(
                context.semanticColors.textPrimary,
                BlendMode.srcIn,
              ),
              height: 24.sp,
              width: 24.sp,
            ),
            12.sW,
            Text(
              'Log Out',
              style: GoogleFonts.lexend(
                color: context.semanticColors.textPrimary,
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to log out?',
              style: GoogleFonts.lexend(
                color: context.semanticColors.textPrimary,
                fontSize: 16.sp,
              ),
            ),
            8.sH,
            Text(
              'Your local settings and projects will be preserved, but you will need to sign in again to access cloud features.',
              style: GoogleFonts.lexend(
                color: context.semanticColors.textSecondary,
                fontSize: 14.sp,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            ),
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(
                fontSize: 14.sp,
                color: context.semanticColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          8.sW,
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.withOpacity(0.1),
              foregroundColor: Colors.red,
              elevation: 0,
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
            ),
            child: Text(
              'Log Out',
              style: GoogleFonts.lexend(
                fontSize: 14.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authServiceProvider).signOut();
    }
  }
}
