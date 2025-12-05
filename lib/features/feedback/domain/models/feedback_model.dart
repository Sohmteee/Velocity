enum FeedbackType {
  bug('bug'),
  featureRequest('feature request'),
  other('other');

  final String name;
  const FeedbackType(this.name);
}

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
      'type': type.name,
      'title': title,
      'description': description,
      'userEmail': userEmail,
      'metadata': metadata,
    };
  }
}
