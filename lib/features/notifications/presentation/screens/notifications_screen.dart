import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/providers/notification_provider.dart';
import 'package:velocity/core/services/notification_service.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/notifications/domain/models/app_notification.dart';

/// Full-screen notifications view (replaces the dialog)
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsProvider);
    final notifications = notificationsAsync.value ?? [];
    final service = ref.read(notificationServiceProvider);

    return Padding(
      padding: EdgeInsets.all(40.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          _buildHeader(context, ref, notifications, service),
          24.sH,
          Divider(color: context.semanticColors.border),
          24.sH,

          // Notifications list
          Expanded(
            child: notificationsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text(
                  'Error loading notifications',
                  style: GoogleFonts.lexend(
                    color: context.semanticColors.textSecondary,
                  ),
                ),
              ),
              data: (notifications) {
                if (notifications.isEmpty) {
                  return _buildEmptyState(context);
                }
                return ListView.separated(
                  itemCount: notifications.length,
                  separatorBuilder: (_, _) => 12.sH,
                  itemBuilder: (context, index) {
                    return _buildNotificationItem(
                      context,
                      notifications[index],
                      service,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    WidgetRef ref,
    List<AppNotification> notifications,
    NotificationService service,
  ) {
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
        SvgPicture.asset(
          'assets/svg/bell.svg',
          width: 28.w,
          height: 28.w,
          colorFilter: ColorFilter.mode(
            context.semanticColors.textPrimary,
            BlendMode.srcIn,
          ),
        ),
        16.sW,
        Expanded(
          child: Text(
            'Notifications',
            style: GoogleFonts.lexend(
              fontSize: 24.sp,
              fontWeight: FontWeight.bold,
              color: context.semanticColors.textPrimary,
            ),
          ),
        ),
        if (notifications.any((n) => !n.read))
          TextButton.icon(
            onPressed: () => service.markAllAsRead(),
            icon: Icon(
              Icons.done_all,
              size: 18.sp,
              color: context.semanticColors.primary,
            ),
            label: Text(
              'Mark all read',
              style: GoogleFonts.lexend(
                fontSize: 13.sp,
                color: context.semanticColors.primary,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SvgPicture.asset(
            'assets/svg/bell.svg',
            width: 64.w,
            height: 64.w,
            colorFilter: ColorFilter.mode(
              context.semanticColors.textSecondary.withOpacity(0.3),
              BlendMode.srcIn,
            ),
          ),
          24.sH,
          Text(
            'No notifications yet',
            style: GoogleFonts.lexend(
              fontSize: 20.sp,
              fontWeight: FontWeight.w600,
              color: context.semanticColors.textSecondary,
            ),
          ),
          12.sH,
          Text(
            'We\'ll notify you about important updates',
            style: GoogleFonts.lexend(
              fontSize: 14.sp,
              color: context.semanticColors.textSecondary.withOpacity(0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationItem(
    BuildContext context,
    AppNotification notification,
    NotificationService service,
  ) {
    final isUnread = !notification.read;
    final icon = _getIconForType(notification.type);
    final iconColor = _getColorForType(context, notification.type);

    return InkWell(
      onTap: () {
        // Mark as read
        if (isUnread) {
          service.markAsRead(notification.id);
        }
        // Show detail dialog
        _showNotificationDetail(context, notification);
      },
      borderRadius: BorderRadius.circular(12.r),
      child: Container(
        padding: 16.padAll,
        decoration: BoxDecoration(
          color: isUnread
              ? context.semanticColors.primary.withOpacity(0.05)
              : context.semanticColors.cardBackground,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: isUnread
                ? context.semanticColors.primary.withOpacity(0.2)
                : context.semanticColors.border,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon
            Container(
              padding: 12.padAll,
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: SvgPicture.asset(
                icon,
                width: 24.w,
                height: 24.w,
                colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
              ),
            ),
            16.sW,
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: GoogleFonts.lexend(
                            fontSize: 15.sp,
                            fontWeight: isUnread
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: context.semanticColors.textPrimary,
                          ),
                        ),
                      ),
                      if (isUnread)
                        Container(
                          width: 10.w,
                          height: 10.w,
                          decoration: BoxDecoration(
                            color: context.semanticColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  8.sH,
                  Text(
                    notification.message,
                    style: GoogleFonts.lexend(
                      fontSize: 13.sp,
                      color: context.semanticColors.textSecondary,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  10.sH,
                  Text(
                    _formatDate(notification.createdAt),
                    style: GoogleFonts.lexend(
                      fontSize: 11.sp,
                      color: context.semanticColors.textSecondary.withOpacity(
                        0.6,
                      ),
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

  void _showNotificationDetail(
    BuildContext context,
    AppNotification notification,
  ) {
    final iconColor = _getColorForType(context, notification.type);
    final icon = _getIconForType(notification.type);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.semanticColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        contentPadding: 24.padAll,
        content: SizedBox(
          width: 400.w,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: 12.padAll,
                    decoration: BoxDecoration(
                      color: iconColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: SvgPicture.asset(
                      icon,
                      width: 24.w,
                      height: 24.w,
                      colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
                    ),
                  ),
                  16.sW,
                  Expanded(
                    child: Text(
                      notification.title,
                      style: GoogleFonts.lexend(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: context.semanticColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: context.semanticColors.textSecondary,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              20.sH,
              Text(
                notification.message,
                style: GoogleFonts.lexend(
                  fontSize: 14.sp,
                  color: context.semanticColors.textPrimary,
                  height: 1.6,
                ),
              ),
              16.sH,
              Text(
                _formatDate(notification.createdAt),
                style: GoogleFonts.lexend(
                  fontSize: 12.sp,
                  color: context.semanticColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getIconForType(String type) {
    switch (type) {
      case 'subscription_activated':
      case 'subscription_created':
        return 'assets/svg/validating-receipt.svg';
      case 'payment_failed':
        return 'assets/svg/declined-receipt.svg';
      case 'subscription_cancelled':
      case 'subscription_expired':
        return 'assets/svg/error-receipt.svg';
      default:
        return 'assets/svg/bell.svg';
    }
  }

  Color _getColorForType(BuildContext context, String type) {
    switch (type) {
      case 'subscription_activated':
      case 'subscription_created':
        return Colors.green;
      case 'payment_failed':
        return Colors.red;
      case 'subscription_cancelled':
        return Colors.orange;
      case 'subscription_expired':
        return Colors.red;
      default:
        return context.semanticColors.primary;
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d, yyyy').format(date);
  }
}

/// Legacy dialog for backwards compatibility (if needed)
class NotificationsDialog extends ConsumerWidget {
  const NotificationsDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Redirect to full screen
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.pop(context);
      ref
          .read(dashboardTabProvider.notifier)
          .setTab(DashboardTab.notifications);
    });
    return const SizedBox.shrink();
  }
}
