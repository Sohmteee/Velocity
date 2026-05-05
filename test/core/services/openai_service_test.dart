import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/services/ai_service.dart';
import 'package:velocity/core/services/openai_service.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

void main() {
  group('OpenAIService construction', () {
    test('creates instance', () {
      final service = OpenAIService();
      expect(service, isA<AiService>());
    });
  });

  group('OpenAIService.generateCommitMessage', () {
    test('throws when apiKey is empty', () async {
      final service = OpenAIService();
      expect(
        () => service.generateCommitMessage(
          '',
          'some diff',
          style: CommitStyle.standard,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('implements AiService interface', () {
      final service = OpenAIService();
      expect(service, isA<AiService>());
    });
  });
}
