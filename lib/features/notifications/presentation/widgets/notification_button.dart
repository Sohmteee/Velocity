import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:velocity/core/providers/notification_provider.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/notifications/presentation/screens/notifications_screen.dart';

class NotificationButton extends ConsumerWidget {
  const NotificationButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(unreadNotificationCountProvider);
    final hasUnread = unreadCount > 0;

    return InkWell(
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => const NotificationsDialog(),
        );
      },
      borderRadius: BorderRadius.circular(8.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: hasUnread
              ? context.semanticColors.primary.withOpacity(0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                SvgPicture.asset(
                  hasUnread
                      ? 'assets/svg/bell-notification-social-media.svg'
                      : 'assets/svg/bell.svg',
                  width: 18.w,
                  height: 18.w,
                  colorFilter: ColorFilter.mode(
                    hasUnread
                        ? context.semanticColors.primary
                        : context.semanticColors.textSecondary,
                    BlendMode.srcIn,
                  ),
                ),
                if (hasUnread)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      width: 8.w,
                      height: 8.w,
                      decoration: BoxDecoration(
                        color: context.semanticColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: context.semanticColors.sidebarBackground,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            12.sW,
            Expanded(
              child: Text(
                'Notifications',
                style: GoogleFonts.lexend(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w500,
                  color: hasUnread
                      ? context.semanticColors.primary
                      : context.semanticColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
