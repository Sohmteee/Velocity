import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/firebase_auth_service.dart';
import 'package:velocity/core/services/http_firestore_service.dart';
import 'package:velocity/firebase_options.dart';

/// Abstract interface for Firestore operations.
/// Uses HTTP REST API on all desktop platforms (Windows, macOS, Linux).
abstract class FirestoreService {
  /// Get a document from a collection
  Future<Map<String, dynamic>?> getDocument(String collection, String docId);

  /// Set a document (create or overwrite)
  Future<void> setDocument(
    String collection,
    String docId,
    Map<String, dynamic> data, {
    bool merge = false,
  });

  /// Update specific fields in a document
  Future<void> updateDocument(
    String collection,
    String docId,
    Map<String, dynamic> data,
  );

  /// Add a document with auto-generated ID
  Future<String> addDocument(String collection, Map<String, dynamic> data);

  /// Set a document in a subcollection
  Future<void> setSubDocument(
    String collection,
    String docId,
    String subCollection,
    String subDocId,
    Map<String, dynamic> data, {
    bool merge = false,
  });

  /// Get server timestamp value for use in documents
  dynamic get serverTimestamp;

  /// Get increment value for use in documents
  dynamic fieldIncrement(int value);
}

/// Provider for FirestoreService that returns HTTP implementation
/// for all desktop platforms (Windows, macOS, Linux).
final firestoreServiceProvider = Provider<FirestoreService>((ref) {
  final config = DefaultFirebaseOptions.currentPlatform;
  final auth = ref.watch(firebaseAuthServiceProvider);
  debugPrint('FirestoreService: Using HTTP implementation for all platforms');
  return HttpFirestoreService(
    projectId: config.projectId,
    apiKey: config.apiKey,
    getIdToken: auth.getIdToken,
  );
});
