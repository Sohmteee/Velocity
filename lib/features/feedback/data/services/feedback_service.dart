import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/features/feedback/domain/models/feedback_model.dart';

class FeedbackService {
  Future<void> submitFeedback(FeedbackModel feedback) async {
    // TODO: Implement actual backend submission (Firebase/Discord)
    log('Submitting Feedback:');
    log('Type: ${feedback.type}');
    log('Title: ${feedback.title}');
    log('Description: ${feedback.description}');
    log('User: ${feedback.userEmail}');
    log('Metadata: ${feedback.metadata}');

    // Simulate network delay
    await Future.delayed(const Duration(seconds: 1));
  }
}

final feedbackServiceProvider = Provider<FeedbackService>((ref) {
  return FeedbackService();
});
