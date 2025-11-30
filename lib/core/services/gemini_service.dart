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
    // 4000 chars is usually enough context for a good summary
    String processedDiff = diff;
    if (processedDiff.length > 4000) {
      processedDiff =
          '${processedDiff.substring(0, 4000)}\n... (diff truncated)';
    }

    final prompt =
        '''
You are an expert developer. Generate a concise, past-tense git commit message based on the following diff.

Format rules:
1. **PRIORITY**: Try to summarize the changes in a SINGLE line if possible.
2. Only use a multi-line format (summary + bullet points) if the changes are complex or cover multiple distinct areas that cannot be captured in one line.
3. If using multi-line:
   - First line: Summary/heading (NO hyphen/bullet).
   - Blank line.
   - Details: Bulleted list (using -).
4. Do not include any other text, just the commit message.

Diff:
$processedDiff
''';

    final content = [Content.text(prompt)];
    try {
      final response = await model
          .generateContent(content)
          .timeout(const Duration(seconds: 10));
      final text = response.text ?? 'Update files';
      // Strip markdown code block syntax if present
      return text.replaceAll(RegExp(r'^```.*$', multiLine: true), '').trim();
    } catch (e) {
      throw Exception('Failed to generate commit message: $e');
    }
  }
}
