import 'package:cloud_firestore/cloud_firestore.dart';

enum FeedbackType { bug, featureRequest, other }

class FeedbackModel {
  final FeedbackType type;
  final String title;
  final String description;
  final String? userEmail;
  final Map<String, dynamic>? metadata;

  FeedbackModel({
    required this.type,
    required this.title,
    required this.description,
    this.userEmail,
    this.metadata,
  });

  Map<String, dynamic> toJson() {
    return {
      'type': type.toString().split('.').last,
      'title': title,
      'description': description,
      'userEmail': userEmail,
      'metadata': metadata,
    };
  }
}
