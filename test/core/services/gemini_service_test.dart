import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/services/ai_service.dart';
import 'package:velocity/core/services/gemini_service.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

void main() {
  group('GeminiService construction', () {
    test('creates instance', () {
      final service = GeminiService();
      expect(service, isA<AiService>());
    });
  });

  group('GeminiService.generateCommitMessage', () {
    test('throws when apiKey is empty', () async {
      final service = GeminiService();
      expect(
        () => service.generateCommitMessage(
          '',
          'some diff',
          style: CommitStyle.standard,
        ),
        throwsA(isA<Exception>()),
      );
    });

    // NOTE: Full integration tests for actual API calls cannot be done in
    // unit tests without mocking the GenerativeModel. The following tests
    // verify the service's configuration and error handling logic.

    test('implements AiService interface', () {
      final service = GeminiService();
      expect(service, isA<AiService>());
    });
  });

  group('QuotaExceededException', () {
    test('creates with message', () {
      final e = QuotaExceededException('Rate limit hit');
      expect(e.message, 'Rate limit hit');
    });

    test('toString includes message', () {
      final e = QuotaExceededException('quota exceeded');
      expect(e.toString(), contains('quota exceeded'));
    });
  });

  group('AiNetworkTimeoutException', () {
    test('creates with message', () {
      final e = AiNetworkTimeoutException('Timed out');
      expect(e.message, 'Timed out');
    });

    test('toString includes message', () {
      final e = AiNetworkTimeoutException('timeout');
      expect(e.toString(), contains('timeout'));
    });
  });
}
