import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AIService {
  static const String _apiKeyKey = 'ai_api_key';

  Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_apiKeyKey);
  }

  Future<void> setApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiKeyKey, key);
  }

  Future<String> generateCommitMessage(String diff) async {
    final apiKey = await getApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      return 'Error: API Key not set.';
    }

    final model = GenerativeModel(model: 'gemini-flash-lite-latest', apiKey: apiKey);

    final prompt =
        '''
You are a Git Assistant. Read the changes. Write a commit message in STRICT PAST TENSE (e.g., 'Fixed bug', not 'Fix bug'). Do not use imperative mood. Return only the message.

Changes:
$diff
''';

    try {
      final content = [Content.text(prompt)];
      final response = await model.generateContent(content);
      return response.text ?? 'Error: No response from AI.';
    } catch (e) {
      return 'Error: $e';
    }
  }
}
