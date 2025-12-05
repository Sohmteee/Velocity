import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/http_firestore_service.dart';
import 'package:velocity/firebase_options.dart';

/// Abstract interface for Firestore operations.
/// Uses native SDK on macOS/Linux and HTTP REST API on Windows.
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

/// Native Firestore implementation using cloud_firestore package.
/// Used on macOS and Linux where the SDK works correctly.
class NativeFirestoreService implements FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Future<Map<String, dynamic>?> getDocument(
    String collection,
    String docId,
  ) async {
    try {
      final doc = await _firestore.collection(collection).doc(docId).get();
      return doc.exists ? doc.data() : null;
    } catch (e) {
      debugPrint('NativeFirestore getDocument error: $e');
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
      await _firestore
          .collection(collection)
          .doc(docId)
          .set(data, SetOptions(merge: merge));
    } catch (e) {
      debugPrint('NativeFirestore setDocument error: $e');
    }
  }

  @override
  Future<void> updateDocument(
    String collection,
    String docId,
    Map<String, dynamic> data,
  ) async {
    try {
      await _firestore.collection(collection).doc(docId).update(data);
    } catch (e) {
      debugPrint('NativeFirestore updateDocument error: $e');
    }
  }

  @override
  Future<String> addDocument(
    String collection,
    Map<String, dynamic> data,
  ) async {
    try {
      final docRef = await _firestore.collection(collection).add(data);
      return docRef.id;
    } catch (e) {
      debugPrint('NativeFirestore addDocument error: $e');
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
      await _firestore
          .collection(collection)
          .doc(docId)
          .collection(subCollection)
          .doc(subDocId)
          .set(data, SetOptions(merge: merge));
    } catch (e) {
      debugPrint('NativeFirestore setSubDocument error: $e');
    }
  }

  @override
  dynamic get serverTimestamp => FieldValue.serverTimestamp();

  @override
  dynamic fieldIncrement(int value) => FieldValue.increment(value);
}

/// Provider for FirestoreService that returns the appropriate implementation
/// based on the current platform.
final firestoreServiceProvider = Provider<FirestoreService>((ref) {
  if (Platform.isWindows) {
    debugPrint('FirestoreService: Using HTTP implementation for Windows');
    return HttpFirestoreService(
      projectId: DefaultFirebaseOptions.windows.projectId,
      apiKey: DefaultFirebaseOptions.windows.apiKey,
    );
  } else {
    debugPrint('FirestoreService: Using native implementation');
    return NativeFirestoreService();
  }
});
