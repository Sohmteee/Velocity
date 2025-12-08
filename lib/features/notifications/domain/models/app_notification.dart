/// Represents an in-app notification from the server
class AppNotification {
  final String id;
  final String type;
  final String title;
  final String message;
  final DateTime createdAt;
  final bool read;

  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.createdAt,
    required this.read,
  });

  /// Create from HTTP Firestore response (works for all platforms)
  factory AppNotification.fromMap(String id, Map<String, dynamic> data) {
    DateTime createdAt = DateTime.now();
    if (data['createdAt'] != null) {
      if (data['createdAt'] is DateTime) {
        createdAt = data['createdAt'];
      } else if (data['createdAt'] is String) {
        createdAt = DateTime.tryParse(data['createdAt']) ?? DateTime.now();
      }
    }

    return AppNotification(
      id: id,
      type: data['type'] ?? '',
      title: data['title'] ?? '',
      message: data['message'] ?? '',
      createdAt: createdAt,
      read: data['read'] ?? false,
    );
  }

  AppNotification copyWith({bool? read}) {
    return AppNotification(
      id: id,
      type: type,
      title: title,
      message: message,
      createdAt: createdAt,
      read: read ?? this.read,
    );
  }
}
