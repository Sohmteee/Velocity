import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/auth/presentation/providers/auth_provider.dart';
import 'package:velocity/features/auth/presentation/screens/login_screen.dart';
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

    final settings = ref.watch(settingsProvider);
    final isPremium = settings.isPremium;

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
                backgroundColor: context.semanticColors.hoverBackground,
                child: Icon(
                  Icons.person_outline,
                  size: 18.sp,
                  color: context.semanticColors.textSecondary,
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

    return Container(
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
                    if (isPremium) ...[
                      4.sW,
                      Icon(Icons.verified, size: 12.sp, color: Colors.amber),
                    ],
                  ],
                ),
                Text(
                  isPremium ? 'Premium' : 'Free',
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
              onPressed: () async {
                await ref.read(authServiceProvider).signOut();
              },
            ),
          ),
        ],
      ),
    );
  }
}
