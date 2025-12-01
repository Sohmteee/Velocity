import 'dart:developer' as developer;

import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  Future<String> generateCommitMessage(String apiKey, String diff) async {
    if (apiKey.isEmpty) {
      throw Exception('API Key is empty');
    }

    final model = GenerativeModel(
      model: 'gemini-flash-lite-latest',
      apiKey: apiKey,
    );

    // Truncate diff to avoid hitting token limits and speed up processing
    // Reduced to 5000 chars for faster processing
    String processedDiff = diff;
    developer.log('GeminiService: Original diff length: ${diff.length}');

    if (processedDiff.length > 5000) {
      processedDiff =
          '${processedDiff.substring(0, 5000)}\n... (diff truncated)';
      developer.log('GeminiService: Diff truncated to 5000 chars');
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
