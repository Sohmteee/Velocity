import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:velocity/core/services/firestore_service.dart';
import 'package:velocity/features/feedback/data/services/feedback_service.dart';
import 'package:velocity/features/feedback/domain/models/feedback_model.dart';

class MockFirestoreService extends Mock implements FirestoreService {}

void main() {
  late MockFirestoreService mockFirestore;
  late FeedbackService service;

  setUp(() {
    mockFirestore = MockFirestoreService();
    service = FeedbackService(mockFirestore);
  });

  group('FeedbackService construction', () {
    test('creates instance with FirestoreService', () {
      expect(service, isA<FeedbackService>());
    });
  });

  group('FeedbackService.submitFeedback', () {
    test('calls addDocument with correct collection', () async {
      when(() => mockFirestore.addDocument(any(), any()))
          .thenAnswer((_) async => 'doc123');

      final feedback = FeedbackModel(
        type: FeedbackType.bug,
        title: 'Crash on startup',
        description: 'App crashes when opening settings',
        userEmail: 'user@test.com',
      );

      await service.submitFeedback(feedback);

      verify(() => mockFirestore.addDocument('feedback', any())).called(1);
    });

    test('passes feedback.toJson() as document data', () async {
      when(() => mockFirestore.addDocument(any(), any()))
          .thenAnswer((_) async => 'doc456');

      final feedback = FeedbackModel(
        type: FeedbackType.featureRequest,
        title: 'Dark mode',
        description: 'Add dark mode support',
        userEmail: null,
      );

      await service.submitFeedback(feedback);

      final captured = verify(
        () => mockFirestore.addDocument('feedback', captureAny()),
      ).captured;

      final data = captured.last as Map<String, dynamic>;
      expect(data['type'], 'feature request');
      expect(data['title'], 'Dark mode');
      expect(data['description'], 'Add dark mode support');
    });

    test('rethrows errors from Firestore', () async {
      when(() => mockFirestore.addDocument(any(), any()))
          .thenThrow(Exception('Network error'));

      final feedback = FeedbackModel(
        type: FeedbackType.other,
        title: 'Test',
        description: 'test description',
      );

      expect(
        () => service.submitFeedback(feedback),
        throwsA(isA<Exception>()),
      );
    });

    test('rethrows with original error message', () async {
      when(() => mockFirestore.addDocument(any(), any()))
          .thenThrow(Exception('Connection timeout'));

      final feedback = FeedbackModel(
        type: FeedbackType.bug,
        title: 'Test',
        description: 'test description',
      );

      try {
        await service.submitFeedback(feedback);
        fail('Should have thrown');
      } catch (e) {
        expect(e.toString(), contains('Connection timeout'));
      }
    });

    test('completes successfully when Firestore succeeds', () async {
      when(() => mockFirestore.addDocument(any(), any()))
          .thenAnswer((_) async => 'new-doc-id');

      final feedback = FeedbackModel(
        type: FeedbackType.bug,
        title: 'Works fine',
        description: 'Everything works',
      );

      // Should not throw
      await expectLater(
        service.submitFeedback(feedback),
        completes,
      );
    });
  });
}
