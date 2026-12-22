import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:velocity/core/services/firestore_service.dart';

/// HTTP-based Firestore implementation using REST API.
/// Used on Windows to avoid the native SDK threading crash.
class HttpFirestoreService implements FirestoreService {
  final String projectId;
  final String apiKey;

  /// Supplies a Firebase ID token for authenticated requests. Optional so the
  /// service can still be used unauthenticated (e.g. public pricing reads).
  final Future<String?> Function()? getIdToken;

  HttpFirestoreService({
    required this.projectId,
    required this.apiKey,
    this.getIdToken,
  });

  String get _baseUrl =>
      'https://firestore.googleapis.com/v1/projects/$projectId/databases/(default)/documents';

  Future<Map<String, String>> _headers() async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = await getIdToken?.call();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// Convert Dart map to Firestore REST API format
  Map<String, dynamic> _toFirestoreValue(dynamic value) {
    if (value == null) {
      return {'nullValue': null};
    } else if (value is bool) {
      return {'booleanValue': value};
    } else if (value is int) {
      return {'integerValue': value.toString()};
    } else if (value is double) {
      return {'doubleValue': value};
    } else if (value is String) {
      return {'stringValue': value};
    } else if (value is DateTime) {
      return {'timestampValue': value.toUtc().toIso8601String()};
    } else if (value is List) {
      return {
        'arrayValue': {
          'values': value.map((e) => _toFirestoreValue(e)).toList(),
        },
      };
    } else if (value is Map) {
      return {
        'mapValue': {
          'fields': value.map(
            (k, v) => MapEntry(k.toString(), _toFirestoreValue(v)),
          ),
        },
      };
    } else if (value is _ServerTimestamp) {
      // Server timestamp - use current time as approximation
      return {'timestampValue': DateTime.now().toUtc().toIso8601String()};
    } else if (value is _FieldIncrement) {
      // Field increment is handled separately in update operations
      return {'integerValue': value.value.toString()};
    }
    return {'stringValue': value.toString()};
  }

  /// Convert Firestore REST API format to Dart map
  dynamic _fromFirestoreValue(Map<String, dynamic> value) {
    if (value.containsKey('nullValue')) {
      return null;
    } else if (value.containsKey('booleanValue')) {
      return value['booleanValue'];
    } else if (value.containsKey('integerValue')) {
      return int.parse(value['integerValue']);
    } else if (value.containsKey('doubleValue')) {
      return value['doubleValue'];
    } else if (value.containsKey('stringValue')) {
      return value['stringValue'];
    } else if (value.containsKey('timestampValue')) {
      return DateTime.parse(value['timestampValue']);
    } else if (value.containsKey('arrayValue')) {
      final arrayValue = value['arrayValue'];
      if (arrayValue == null || arrayValue['values'] == null) return [];
      return (arrayValue['values'] as List)
          .map((e) => _fromFirestoreValue(e))
          .toList();
    } else if (value.containsKey('mapValue')) {
      final mapValue = value['mapValue'];
      if (mapValue == null || mapValue['fields'] == null) return {};
      return (mapValue['fields'] as Map).map(
        (k, v) => MapEntry(k, _fromFirestoreValue(v)),
      );
    }
    return null;
  }

  /// Convert document fields from REST API format
  Map<String, dynamic>? _parseDocument(Map<String, dynamic>? data) {
    if (data == null || data['fields'] == null) return null;
    final fields = data['fields'] as Map<String, dynamic>;
    return fields.map((k, v) => MapEntry(k, _fromFirestoreValue(v)));
  }

  /// Convert Dart map to REST API document format
  Map<String, dynamic> _toDocument(Map<String, dynamic> data) {
    return {'fields': data.map((k, v) => MapEntry(k, _toFirestoreValue(v)))};
  }

  @override
  Future<Map<String, dynamic>?> getDocument(
    String collection,
    String docId,
  ) async {
    try {
      final url = '$_baseUrl/$collection/$docId?key=$apiKey';
      final response = await http
          .get(Uri.parse(url), headers: await _headers())
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        return _parseDocument(jsonDecode(response.body));
      } else if (response.statusCode == 404) {
        return null;
      }
      debugPrint('HttpFirestore getDocument error: ${response.statusCode}');
      return null;
    } catch (e) {
      debugPrint('HttpFirestore getDocument error: $e');
      return null;
    }
  }

  @override
  Future<void> setDocument(
    String collection,
    String docId,
    Map<String, dynamic> data, {
    bool merge = false,
  }) async {
    try {
      // First check if document exists
      final checkUrl = '$_baseUrl/$collection/$docId?key=$apiKey';
      final checkResponse = await http
          .get(Uri.parse(checkUrl), headers: await _headers())
          .timeout(const Duration(seconds: 20));
      final docExists = checkResponse.statusCode == 200;

      if (merge && docExists) {
        // For merge on existing doc, use PATCH with updateMask
        final updateMask = data.keys
            .map((k) => 'updateMask.fieldPaths=$k')
            .join('&');
        final patchUrl = '$_baseUrl/$collection/$docId?key=$apiKey&$updateMask';
        final response = await http
            .patch(
              Uri.parse(patchUrl),
              headers: await _headers(),
              body: jsonEncode(_toDocument(data)),
            )
            .timeout(const Duration(seconds: 20));
        if (response.statusCode != 200) {
          debugPrint(
            'HttpFirestore merge PATCH error: ${response.statusCode} - ${response.body}',
          );
        }
      } else if (docExists) {
        // Full overwrite of existing doc
        final url = '$_baseUrl/$collection/$docId?key=$apiKey';
        final response = await http
            .patch(
              Uri.parse(url),
              headers: await _headers(),
              body: jsonEncode(_toDocument(data)),
            )
            .timeout(const Duration(seconds: 20));
        if (response.statusCode != 200) {
          debugPrint(
            'HttpFirestore overwrite PATCH error: ${response.statusCode} - ${response.body}',
          );
        }
      } else {
        // Document doesn't exist - create it
        // Use POST to collection with documentId parameter
        final createUrl = '$_baseUrl/$collection?documentId=$docId&key=$apiKey';
        final response = await http
            .post(
              Uri.parse(createUrl),
              headers: await _headers(),
              body: jsonEncode(_toDocument(data)),
            )
            .timeout(const Duration(seconds: 20));
        if (response.statusCode != 200) {
          debugPrint(
            'HttpFirestore create POST error: ${response.statusCode} - ${response.body}',
          );
        } else {
          debugPrint('HttpFirestore: Created document $collection/$docId');
        }
      }
    } catch (e) {
      debugPrint('HttpFirestore setDocument error: $e');
    }
  }

  @override
  Future<void> updateDocument(
    String collection,
    String docId,
    Map<String, dynamic> data,
  ) async {
    try {
      final updateMask = data.keys
          .map((k) => 'updateMask.fieldPaths=$k')
          .join('&');
      final url = '$_baseUrl/$collection/$docId?key=$apiKey&$updateMask';
      await http
          .patch(
            Uri.parse(url),
            headers: await _headers(),
            body: jsonEncode(_toDocument(data)),
          )
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      debugPrint('HttpFirestore updateDocument error: $e');
    }
  }

  @override
  Future<String> addDocument(
    String collection,
    Map<String, dynamic> data,
  ) async {
    try {
      final url = '$_baseUrl/$collection?key=$apiKey';
      final response = await http
          .post(
            Uri.parse(url),
            headers: await _headers(),
            body: jsonEncode(_toDocument(data)),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        // Extract document ID from name field
        final name = responseData['name'] as String;
        return name.split('/').last;
      }
      throw Exception('Failed to add document: ${response.statusCode}');
    } catch (e) {
      debugPrint('HttpFirestore addDocument error: $e');
      rethrow;
    }
  }

  @override
  Future<void> setSubDocument(
    String collection,
    String docId,
    String subCollection,
    String subDocId,
    Map<String, dynamic> data, {
    bool merge = false,
  }) async {
    try {
      final basePath = '$collection/$docId/$subCollection';
      final checkUrl = '$_baseUrl/$basePath/$subDocId?key=$apiKey';
      final checkResponse = await http
          .get(Uri.parse(checkUrl), headers: await _headers())
          .timeout(const Duration(seconds: 20));
      final docExists = checkResponse.statusCode == 200;

      if (merge && docExists) {
        final updateMask = data.keys
            .map((k) => 'updateMask.fieldPaths=$k')
            .join('&');
        final patchUrl = '$_baseUrl/$basePath/$subDocId?key=$apiKey&$updateMask';
        await http
            .patch(
              Uri.parse(patchUrl),
              headers: await _headers(),
              body: jsonEncode(_toDocument(data)),
            )
            .timeout(const Duration(seconds: 20));
      } else if (docExists) {
        final url = '$_baseUrl/$basePath/$subDocId?key=$apiKey';
        await http
            .patch(
              Uri.parse(url),
              headers: await _headers(),
              body: jsonEncode(_toDocument(data)),
            )
            .timeout(const Duration(seconds: 20));
      } else {
        // Document doesn't exist - create it
        final createUrl = '$_baseUrl/$basePath?documentId=$subDocId&key=$apiKey';
        final response = await http
            .post(
              Uri.parse(createUrl),
              headers: await _headers(),
              body: jsonEncode(_toDocument(data)),
            )
            .timeout(const Duration(seconds: 20));
        if (response.statusCode != 200) {
          debugPrint('HttpFirestore setSubDocument create error: ${response.statusCode}');
        }
      }
    } catch (e) {
      debugPrint('HttpFirestore setSubDocument error: $e');
    }
  }

  @override
  dynamic get serverTimestamp => _ServerTimestamp();

  @override
  dynamic fieldIncrement(int value) => _FieldIncrement(value);
}

/// Marker class for server timestamp
class _ServerTimestamp {}

/// Marker class for field increment
class _FieldIncrement {
  final int value;
  _FieldIncrement(this.value);
}
