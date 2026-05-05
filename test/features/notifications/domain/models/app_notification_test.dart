import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/notifications/domain/models/app_notification.dart';

void main() {
  group('AppNotification.fromMap', () {
    test('parses complete map with string createdAt', () {
      final notification = AppNotification.fromMap('id1', {
        'type': 'update',
        'title': 'New version available',
        'message': 'Update to v2.0',
        'createdAt': '2024-06-15T10:00:00Z',
        'read': false,
      });
      expect(notification.id, 'id1');
      expect(notification.type, 'update');
      expect(notification.title, 'New version available');
      expect(notification.message, 'Update to v2.0');
      expect(notification.createdAt, DateTime.utc(2024, 6, 15, 10));
      expect(notification.read, false);
    });

    test('parses map with DateTime createdAt', () {
      final dateTime = DateTime(2024, 3, 10, 8, 30);
      final notification = AppNotification.fromMap('id2', {
        'type': 'info',
        'title': 'Title',
        'message': 'Msg',
        'createdAt': dateTime,
        'read': true,
      });
      expect(notification.createdAt, dateTime);
    });

    test('falls back to DateTime.now() when createdAt is null', () {
      final before = DateTime.now();
      final notification = AppNotification.fromMap('id3', {
        'type': 'info',
        'title': 'T',
        'message': 'M',
        'createdAt': null,
        'read': false,
      });
      final after = DateTime.now();
      expect(notification.createdAt.isAfter(before.subtract(const Duration(seconds: 1))), true);
      expect(notification.createdAt.isBefore(after.add(const Duration(seconds: 1))), true);
    });

    test('handles unparseable createdAt string (falls back to now)', () {
      final before = DateTime.now();
      final notification = AppNotification.fromMap('id4', {
        'type': 'x',
        'title': 'T',
        'message': 'M',
        'createdAt': 'not-a-date',
        'read': false,
      });
      final after = DateTime.now();
      expect(notification.createdAt.isAfter(before.subtract(const Duration(seconds: 1))), true);
      expect(notification.createdAt.isBefore(after.add(const Duration(seconds: 1))), true);
    });

    test('defaults type to empty string when null', () {
      final notification = AppNotification.fromMap('id', {
        'type': null,
        'title': 'T',
        'message': 'M',
        'read': false,
      });
      expect(notification.type, '');
    });

    test('defaults title to empty string when null', () {
      final notification = AppNotification.fromMap('id', {
        'type': 'x',
        'title': null,
        'message': 'M',
        'read': false,
      });
      expect(notification.title, '');
    });

    test('defaults message to empty string when null', () {
      final notification = AppNotification.fromMap('id', {
        'type': 'x',
        'title': 'T',
        'message': null,
        'read': false,
      });
      expect(notification.message, '');
    });

    test('defaults read to false when null', () {
      final notification = AppNotification.fromMap('id', {
        'type': 'x',
        'title': 'T',
        'message': 'M',
        'read': null,
      });
      expect(notification.read, false);
    });
  });

  group('copyWith', () {
    test('changes read to true', () {
      final original = AppNotification(
        id: 'id1',
        type: 'update',
        title: 'Title',
        message: 'Message',
        createdAt: DateTime(2024, 1, 1),
        read: false,
      );
      final copy = original.copyWith(read: true);
      expect(copy.read, true);
      expect(copy.id, 'id1');
      expect(copy.type, 'update');
      expect(copy.title, 'Title');
      expect(copy.message, 'Message');
    });

    test('preserves other fields when changing read', () {
      final date = DateTime(2024, 6, 1);
      final original = AppNotification(
        id: 'abc',
        type: 'promo',
        title: 'Promo',
        message: 'Get pro!',
        createdAt: date,
        read: true,
      );
      final copy = original.copyWith(read: false);
      expect(copy.id, 'abc');
      expect(copy.type, 'promo');
      expect(copy.title, 'Promo');
      expect(copy.message, 'Get pro!');
      expect(copy.createdAt, date);
      expect(copy.read, false);
    });

    test('returns same read value when not provided', () {
      final original = AppNotification(
        id: 'id',
        type: 't',
        title: 'ti',
        message: 'm',
        createdAt: DateTime.now(),
        read: true,
      );
      final copy = original.copyWith();
      expect(copy.read, true);
    });
  });
}
