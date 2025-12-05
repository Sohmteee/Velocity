import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/services/firestore_service.dart';
import 'package:velocity/features/feedback/domain/models/feedback_model.dart';

class FeedbackService {
  final FirestoreService _firestore;

  FeedbackService(this._firestore);

  Future<void> submitFeedback(FeedbackModel feedback) async {
    try {
      await _firestore.addDocument('feedback', feedback.toJson());
      log('Feedback submitted successfully');
    } catch (e) {
      log('Error submitting feedback: $e');
      rethrow;
    }
  }
}

final feedbackServiceProvider = Provider<FeedbackService>((ref) {
  final firestoreService = ref.watch(firestoreServiceProvider);
  return FeedbackService(firestoreService);
});
