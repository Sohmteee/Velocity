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
If there are multiple changes, use a bulleted list with a summary line.
If the changes are simple, just use a single line.
Do not include any other text, just the commit message.

Diff:
$diff
''';

    final content = [Content.text(prompt)];
    try {
      final response = await model
          .generateContent(content)
          .timeout(const Duration(seconds: 10));
      return response.text ?? 'Update files';
    } catch (e) {
      throw Exception('Failed to generate commit message: $e');
    }
  }
}
