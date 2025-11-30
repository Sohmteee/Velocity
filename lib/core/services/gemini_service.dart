import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  Future<String> generateCommitMessage(String apiKey, String diff) async {
    if (apiKey.isEmpty) {
      throw Exception('API Key is empty');
    }

    final model = GenerativeModel(
      model: 'gemini-2.0-flash-lite',
      apiKey: apiKey,
    );

    final prompt =
        '''
You are an expert developer. Generate a concise, past-tense git commit message based on the following diff.
Format rules:
1. The first line MUST be a summary/heading of what was implemented. DO NOT use a hyphen (-) or bullet point for this first line.
2. If there are multiple changes that cannot be summarized in a single line, add a blank line after the summary, followed by a bulleted list (using -) for the details.
3. If the changes are simple, just use a single line (the summary).
4. Do not include any other text, just the commit message.

Diff:
$diff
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
