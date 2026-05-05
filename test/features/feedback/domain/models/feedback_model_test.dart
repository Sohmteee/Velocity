import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/features/feedback/domain/models/feedback_model.dart';

void main() {
  group('FeedbackType enum', () {
    test('has 3 values', () {
      expect(FeedbackType.values.length, 3);
    });

    test('bug has name "bug"', () {
      expect(FeedbackType.bug.name, 'bug');
    });

    test('featureRequest has name "feature request"', () {
      expect(FeedbackType.featureRequest.name, 'feature request');
    });

    test('other has name "other"', () {
      expect(FeedbackType.other.name, 'other');
    });
  });

  group('FeedbackModel.toJson', () {
    test('serializes all fields', () {
      final model = FeedbackModel(
        type: FeedbackType.bug,
        title: 'App crashes',
        description: 'When I click the button',
        userEmail: 'user@example.com',
        metadata: {'version': '1.0.0', 'os': 'windows'},
      );
      final json = model.toJson();
      expect(json['type'], 'bug');
      expect(json['title'], 'App crashes');
      expect(json['description'], 'When I click the button');
      expect(json['userEmail'], 'user@example.com');
      expect(json['metadata'], {'version': '1.0.0', 'os': 'windows'});
    });

    test('handles null userEmail', () {
      final model = FeedbackModel(
        type: FeedbackType.featureRequest,
        title: 'Dark mode',
        description: 'Please add dark mode',
      );
      final json = model.toJson();
      expect(json['userEmail'], isNull);
    });

    test('handles null metadata', () {
      final model = FeedbackModel(
        type: FeedbackType.other,
        title: 'Feedback',
        description: 'General feedback',
      );
      final json = model.toJson();
      expect(json['metadata'], isNull);
    });

    test('includes type as FeedbackType.name string', () {
      final model = FeedbackModel(
        type: FeedbackType.featureRequest,
        title: 't',
        description: 'd',
      );
      final json = model.toJson();
      expect(json['type'], 'feature request');
    });

    test('serializes empty strings correctly', () {
      final model = FeedbackModel(
        type: FeedbackType.bug,
        title: '',
        description: '',
        userEmail: '',
      );
      final json = model.toJson();
      expect(json['title'], '');
      expect(json['description'], '');
      expect(json['userEmail'], '');
    });
  });
}
