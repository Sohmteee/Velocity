import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:local_notifier/local_notifier.dart';
import 'package:velocity/features/notifications/domain/models/app_notification.dart';

/// Service for managing in-app notifications
/// Uses HTTP polling for Windows (no real-time Firestore SDK)
class NotificationService {
  final String projectId;
  final String apiKey;

  /// Supplies a Firebase ID token for authenticated Firestore reads.
  final Future<String?> Function()? getIdToken;

  Timer? _pollTimer;
  final _notificationsController =
      StreamController<List<AppNotification>>.broadcast();
  List<AppNotification> _cachedNotifications = [];
  String? _currentUserId;

  NotificationService({
    required this.projectId,
    required this.apiKey,
    this.getIdToken,
  });

  String get _baseUrl =>
      'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents';

  Stream<List<AppNotification>> get notificationsStream =>
      _notificationsController.stream;

  List<AppNotification> get notifications => _cachedNotifications;

  int get unreadCount => _cachedNotifications.where((n) => !n.read).length;

  /// Start listening for notifications for a user
  void startListening(String userId) {
    _currentUserId = userId;

    // Poll every 30 seconds for new notifications
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _fetchNotifications(userId);
    });

    // Fetch immediately
    _fetchNotifications(userId);
  }

  /// Stop listening for notifications
  void stopListening() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _currentUserId = null;
    _cachedNotifications = [];
    _notificationsController.add([]);
  }

  /// Fetch notifications from Firestore
  Future<void> _fetchNotifications(String userId) async {
    try {
      final url =
          '$_baseUrl/notifications/$userId/items?key=$apiKey&orderBy=createdAt%20desc&pageSize=50';
      final headers = <String, String>{};
      final token = await getIdToken?.call();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
      final response = await http.get(Uri.parse(url), headers: headers);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final documents = data['documents'] as List<dynamic>? ?? [];

        final newNotifications = <AppNotification>[];
        for (final doc in documents) {
          final name = doc['name'] as String;
          final docId = name.split('/').last;
          final fields = doc['fields'] as Map<String, dynamic>?;

          if (fields != null) {
            final parsed = _parseFirestoreFields(fields);
            newNotifications.add(AppNotification.fromMap(docId, parsed));
          }
        }

        // Check for new notifications and show desktop notification
        final previousIds = _cachedNotifications.map((n) => n.id).toSet();
        for (final notif in newNotifications) {
          if (!previousIds.contains(notif.id) && !notif.read) {
            _showDesktopNotification(notif);
          }
        }

        _cachedNotifications = newNotifications;
        _notificationsController.add(newNotifications);
      }
    } catch (e) {
      debugPrint('NotificationService: Error fetching notifications: $e');
    }
  }

  /// Parse Firestore REST API field format
  Map<String, dynamic> _parseFirestoreFields(Map<String, dynamic> fields) {
    final result = <String, dynamic>{};

    for (final entry in fields.entries) {
      final value = entry.value as Map<String, dynamic>;
      if (value.containsKey('stringValue')) {
        result[entry.key] = value['stringValue'];
      } else if (value.containsKey('booleanValue')) {
        result[entry.key] = value['booleanValue'];
      } else if (value.containsKey('timestampValue')) {
        result[entry.key] = DateTime.tryParse(value['timestampValue'] ?? '');
      } else if (value.containsKey('integerValue')) {
        result[entry.key] = int.tryParse(value['integerValue'] ?? '0') ?? 0;
      }
    }

    return result;
  }

  /// Mark a notification as read
  Future<void> markAsRead(String notificationId) async {
    if (_currentUserId == null) return;

    try {
      final url =
          '$_baseUrl/notifications/$_currentUserId/items/$notificationId?key=$apiKey&updateMask.fieldPaths=read';
      await http.patch(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fields': {
            'read': {'booleanValue': true},
          },
        }),
      );

      // Update local cache
      final index = _cachedNotifications.indexWhere(
        (n) => n.id == notificationId,
      );
      if (index != -1) {
        _cachedNotifications[index] = _cachedNotifications[index].copyWith(
          read: true,
        );
        _notificationsController.add(_cachedNotifications);
      }
    } catch (e) {
      debugPrint('NotificationService: Error marking as read: $e');
    }
  }

  /// Mark all notifications as read
  Future<void> markAllAsRead() async {
    for (final notif in _cachedNotifications.where((n) => !n.read)) {
      await markAsRead(notif.id);
    }
  }

  /// Show a desktop notification
  void _showDesktopNotification(AppNotification notification) {
    try {
      final localNotif = LocalNotification(
        title: notification.title,
        body: notification.message,
      );
      localNotif.show();
    } catch (e) {
      debugPrint('NotificationService: Error showing desktop notification: $e');
    }
  }

  /// Force refresh notifications
  Future<void> refresh() async {
    if (_currentUserId != null) {
      await _fetchNotifications(_currentUserId!);
    }
  }

  void dispose() {
    _pollTimer?.cancel();
    _notificationsController.close();
  }
}
