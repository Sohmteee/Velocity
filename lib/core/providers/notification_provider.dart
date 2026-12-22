import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/firebase_auth_service.dart';
import 'package:velocity/core/services/notification_service.dart';
import 'package:velocity/features/auth/presentation/providers/auth_provider.dart';
import 'package:velocity/features/notifications/domain/models/app_notification.dart';
import 'package:velocity/firebase_options.dart';

/// Provider for the notification service instance
final notificationServiceProvider = Provider<NotificationService>((ref) {
  final auth = ref.watch(firebaseAuthServiceProvider);
  final service = NotificationService(
    projectId: DefaultFirebaseOptions.currentPlatform.projectId,
    apiKey: DefaultFirebaseOptions.currentPlatform.apiKey,
    getIdToken: auth.getIdToken,
  );

  // Start/stop listening based on auth state
  ref.listen(authStateProvider, (previous, next) {
    final user = next.value;
    if (user != null) {
      service.startListening(user.uid);
    } else {
      service.stopListening();
    }
  });

  ref.onDispose(() {
    service.dispose();
  });

  return service;
});

/// Provider for the list of notifications
final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final service = ref.watch(notificationServiceProvider);

  // Also start listening if user is already logged in
  final user = ref.watch(authStateProvider).value;
  if (user != null) {
    service.startListening(user.uid);
  }

  return service.notificationsStream;
});

/// Provider for unread notification count
final unreadNotificationCountProvider = Provider<int>((ref) {
  final notifications = ref.watch(notificationsProvider).value ?? [];
  return notifications.where((n) => !n.read).length;
});
