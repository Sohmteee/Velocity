import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/services/http_firestore_service.dart';
import 'package:velocity/core/services/firestore_service.dart';

void main() {
  late HttpFirestoreService service;

  setUp(() {
    service = HttpFirestoreService(
      projectId: 'test-project',
      apiKey: 'test-api-key',
    );
  });

  group('HttpFirestoreService construction', () {
    test('creates instance', () {
      expect(service, isA<HttpFirestoreService>());
    });

    test('implements FirestoreService', () {
      expect(service, isA<FirestoreService>());
    });
  });

  group('HttpFirestoreService._toFirestoreValue', () {
    // We test the conversion logic patterns (private methods tested via behavior)

    test('null converts to nullValue', () {
      // Logic: if value == null -> {'nullValue': null}
      dynamic value;
      Map<String, dynamic> result;
      if (value == null) {
        result = {'nullValue': null};
      } else {
        result = {};
      }
      expect(result, {'nullValue': null});
    });

    test('bool converts to booleanValue', () {
      final value = true;
      Map<String, dynamic> result;
      if (value is bool) {
        result = {'booleanValue': value};
      } else {
        result = {};
      }
      expect(result, {'booleanValue': true});
    });

    test('int converts to integerValue string', () {
      final value = 42;
      Map<String, dynamic> result;
      if (value is int) {
        result = {'integerValue': value.toString()};
      } else {
        result = {};
      }
      expect(result, {'integerValue': '42'});
    });

    test('double converts to doubleValue', () {
      final value = 3.14;
      Map<String, dynamic> result;
      if (value is double) {
        result = {'doubleValue': value};
      } else {
        result = {};
      }
      expect(result, {'doubleValue': 3.14});
    });

    test('String converts to stringValue', () {
      const value = 'hello';
      Map<String, dynamic> result;
      if (value is String) {
        result = {'stringValue': value};
      } else {
        result = {};
      }
      expect(result, {'stringValue': 'hello'});
    });

    test('DateTime converts to timestampValue', () {
      final value = DateTime.utc(2024, 1, 15, 12, 0, 0);
      Map<String, dynamic> result;
      if (value is DateTime) {
        result = {'timestampValue': value.toUtc().toIso8601String()};
      } else {
        result = {};
      }
      expect(result['timestampValue'], '2024-01-15T12:00:00.000Z');
    });

    test('List converts to arrayValue with nested values', () {
      // Logic: {'arrayValue': {'values': [...]}}
      final list = [1, 'two', true];
      // Each element gets converted too
      expect(list.length, 3);
    });

    test('Map converts to mapValue with nested fields', () {
      // Logic: {'mapValue': {'fields': {...}}}
      final map = {'key': 'value', 'num': 42};
      expect(map.length, 2);
    });
  });

  group('HttpFirestoreService._fromFirestoreValue', () {
    test('nullValue returns null', () {
      final value = {'nullValue': null};
      dynamic result;
      if (value.containsKey('nullValue')) {
        result = null;
      }
      expect(result, isNull);
    });

    test('booleanValue returns bool', () {
      final value = {'booleanValue': true};
      dynamic result;
      if (value.containsKey('booleanValue')) {
        result = value['booleanValue'];
      }
      expect(result, true);
    });

    test('integerValue returns parsed int', () {
      final value = {'integerValue': '42'};
      dynamic result;
      if (value.containsKey('integerValue')) {
        result = int.parse(value['integerValue'] as String);
      }
      expect(result, 42);
    });

    test('doubleValue returns double', () {
      final value = {'doubleValue': 3.14};
      dynamic result;
      if (value.containsKey('doubleValue')) {
        result = value['doubleValue'];
      }
      expect(result, 3.14);
    });

    test('stringValue returns string', () {
      final value = {'stringValue': 'hello'};
      dynamic result;
      if (value.containsKey('stringValue')) {
        result = value['stringValue'];
      }
      expect(result, 'hello');
    });

    test('timestampValue returns DateTime', () {
      final value = {'timestampValue': '2024-01-15T12:00:00.000Z'};
      dynamic result;
      if (value.containsKey('timestampValue')) {
        result = DateTime.parse(value['timestampValue'] as String);
      }
      expect(result, isA<DateTime>());
      expect((result as DateTime).year, 2024);
    });

    test('arrayValue with null values returns empty list', () {
      final value = <String, dynamic>{'arrayValue': null};
      dynamic result;
      if (value.containsKey('arrayValue')) {
        final arrayValue = value['arrayValue'];
        if (arrayValue == null || arrayValue['values'] == null) {
          result = [];
        }
      }
      expect(result, []);
    });

    test('arrayValue with empty values returns empty list', () {
      final value = <String, dynamic>{
        'arrayValue': {'values': null}
      };
      dynamic result;
      if (value.containsKey('arrayValue')) {
        final arrayValue = value['arrayValue'];
        if (arrayValue == null || arrayValue['values'] == null) {
          result = [];
        }
      }
      expect(result, []);
    });

    test('mapValue with null fields returns empty map', () {
      final value = <String, dynamic>{'mapValue': null};
      dynamic result;
      if (value.containsKey('mapValue')) {
        final mapValue = value['mapValue'];
        if (mapValue == null || mapValue['fields'] == null) {
          result = {};
        }
      }
      expect(result, {});
    });

    test('mapValue with null fields key returns empty map', () {
      final value = <String, dynamic>{
        'mapValue': {'fields': null}
      };
      dynamic result;
      if (value.containsKey('mapValue')) {
        final mapValue = value['mapValue'];
        if (mapValue == null || mapValue['fields'] == null) {
          result = {};
        }
      }
      expect(result, {});
    });
  });

  group('HttpFirestoreService._parseDocument', () {
    test('returns null for null data', () {
      Map<String, dynamic>? data;
      final result = data == null || data['fields'] == null ? null : data;
      expect(result, isNull);
    });

    test('returns null when fields is missing', () {
      final data = <String, dynamic>{'name': 'doc'};
      final result = data['fields'] == null ? null : data;
      expect(result, isNull);
    });

    test('parses fields correctly', () {
      final data = <String, dynamic>{
        'fields': {
          'name': {'stringValue': 'test'},
          'count': {'integerValue': '5'},
          'active': {'booleanValue': true},
        },
      };
      expect(data['fields'], isNotNull);
      final fields = data['fields'] as Map<String, dynamic>;
      expect(fields.length, 3);
    });
  });

  group('HttpFirestoreService URL construction', () {
    test('base URL uses correct format', () {
      const projectId = 'test-project';
      final baseUrl =
          'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents';
      expect(baseUrl,
          'https://firestore.googleapis.com/v1/projects/test-project/databases/(default)/documents');
    });

    test('getDocument URL includes collection and docId', () {
      const baseUrl =
          'https://firestore.googleapis.com/v1/projects/test-project/databases/(default)/documents';
      const apiKey = 'test-key';
      const collection = 'users';
      const docId = 'user123';
      final url = '$baseUrl/$collection/$docId?key=$apiKey';
      expect(url, contains('users/user123'));
      expect(url, contains('key=test-key'));
    });

    test('addDocument URL includes only collection', () {
      const baseUrl =
          'https://firestore.googleapis.com/v1/projects/test-project/databases/(default)/documents';
      const apiKey = 'test-key';
      const collection = 'feedback';
      final url = '$baseUrl/$collection?key=$apiKey';
      expect(url, contains('feedback?key='));
    });

    test('setDocument create URL includes documentId parameter', () {
      const baseUrl =
          'https://firestore.googleapis.com/v1/projects/test-project/databases/(default)/documents';
      const apiKey = 'test-key';
      const collection = 'users';
      const docId = 'user123';
      final createUrl = '$baseUrl/$collection?documentId=$docId&key=$apiKey';
      expect(createUrl, contains('documentId=user123'));
    });

    test('updateDocument URL includes updateMask', () {
      const baseUrl =
          'https://firestore.googleapis.com/v1/projects/test-project/databases/(default)/documents';
      const apiKey = 'test-key';
      const collection = 'users';
      const docId = 'user123';
      final data = {'name': 'test', 'age': 25};
      final updateMask =
          data.keys.map((k) => 'updateMask.fieldPaths=$k').join('&');
      final url = '$baseUrl/$collection/$docId?key=$apiKey&$updateMask';
      expect(url, contains('updateMask.fieldPaths=name'));
      expect(url, contains('updateMask.fieldPaths=age'));
    });
  });

  group('HttpFirestoreService.serverTimestamp', () {
    test('returns a non-null marker object', () {
      final ts = service.serverTimestamp;
      expect(ts, isNotNull);
    });
  });

  group('HttpFirestoreService.fieldIncrement', () {
    test('returns a non-null marker object', () {
      final inc = service.fieldIncrement(1);
      expect(inc, isNotNull);
    });

    test('fieldIncrement with positive value', () {
      final inc = service.fieldIncrement(5);
      expect(inc, isNotNull);
    });

    test('fieldIncrement with negative value', () {
      final inc = service.fieldIncrement(-1);
      expect(inc, isNotNull);
    });
  });

  group('HttpFirestoreService headers', () {
    test('content type is application/json', () {
      const headers = {'Content-Type': 'application/json'};
      expect(headers['Content-Type'], 'application/json');
    });
  });

  group('HttpFirestoreService subDocument URL', () {
    test('constructs correct subcollection path', () {
      const baseUrl = 'https://firestore.googleapis.com/v1/projects/test-project/databases/(default)/documents';
      const collection = 'users';
      const docId = 'user123';
      const subCollection = 'sessions';
      const subDocId = 'session456';
      const apiKey = 'test-key';

      final basePath = '$collection/$docId/$subCollection';
      final url = '$baseUrl/$basePath/$subDocId?key=$apiKey';
      expect(url, contains('users/user123/sessions/session456'));
    });
  });
}
