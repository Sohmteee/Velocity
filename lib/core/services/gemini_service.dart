import 'dart:developer' as developer;

import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  Future<String> generateCommitMessage(
    String apiKey,
    String diff, {
    int truncationLimit = 5000,
  }) async {
    if (apiKey.isEmpty) {
      throw Exception('API Key is empty');
    }

    final model = GenerativeModel(
      model: 'gemini-flash-lite-latest',
      apiKey: apiKey,
    );

    // Truncate diff to avoid hitting token limits and speed up processing
    String processedDiff = diff;
    developer.log('GeminiService: Original diff length: ${diff.length}');
    developer.log('GeminiService: Truncation limit: $truncationLimit');

    if (processedDiff.length > truncationLimit) {
      processedDiff =
          '${processedDiff.substring(0, truncationLimit)}\n... (diff truncated)';
      developer.log('GeminiService: Diff truncated to $truncationLimit chars');
    }

    final prompt =
        '''
Generate a concise git commit message for this diff.
Format:
- First line: Summary (max 50 chars, no period)
- Blank line
- Bullet points (max 3) for details if needed

Diff:
$processedDiff
''';

    final content = [Content.text(prompt)];
    try {
      developer.log('GeminiService: Sending request to Gemini API...');

      final response = await model
          .generateContent(content)
          .timeout(const Duration(seconds: 10));

      final text = response.text ?? 'Update files';
      // Strip markdown code block syntax if present
      return text.replaceAll(RegExp(r'^```.*$', multiLine: true), '').trim();
    } catch (e) {
      developer.log('GeminiService: Error generating content: $e');
      throw Exception('Failed to generate commit message: $e');
    }
  }
}
