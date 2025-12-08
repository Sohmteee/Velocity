import 'dart:developer' as developer;

import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

/// Exception thrown when API quota is exceeded
class QuotaExceededException implements Exception {
  final String message;
  QuotaExceededException([
    this.message =
        'API quota exceeded. Wait 1 minute for rate limits, or until midnight PT for daily limits.',
  ]);

  @override
  String toString() => message;
}

class GeminiService {
  Future<String> generateCommitMessage(
    String apiKey,
    String diff, {
    int truncationLimit = 5000,
    CommitStyle style = CommitStyle.standard,
    String? customPrompt,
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

    String styleInstruction;
    switch (style) {
      case CommitStyle.emoji:
        styleInstruction = '''
Format:
- First line: Gitmoji + Summary (e.g., ✨ Add feature, 🐛 Fix bug)
- Do NOT use conventional commit prefixes (e.g. do NOT use "feat:", "fix:")
- Bullet points for details
''';
        break;
      case CommitStyle.conventional:
        styleInstruction = '''
Format:
- First line: Conventional Commit (e.g., feat: add feature, fix: resolve issue)
- Bullet points for details
''';
        break;
      case CommitStyle.detailed:
        styleInstruction = '''
Format:
- First line: Summary
- Do NOT use conventional commit prefixes (e.g. do NOT use "feat:", "fix:")
- Detailed paragraph explaining the "why" and "how"
''';
        break;
      case CommitStyle.custom:
        if (customPrompt != null && customPrompt.isNotEmpty) {
          styleInstruction = 'Instruction:\n$customPrompt';
        } else {
          styleInstruction = '''
Format:
- First line: Summary (max 50 chars, no period)
- Do NOT use conventional commit prefixes (e.g. do NOT use "feat:", "fix:")
- Bullet points (max 3) for details if needed
''';
        }
        break;
      case CommitStyle.standard:
        styleInstruction = '''
Format:
- First line: Summary (max 50 chars, no period)
- Do NOT use conventional commit prefixes (e.g. do NOT use "feat:", "fix:")
- Bullet points (max 3) for details if needed
''';
        break;
    }

    final prompt =
        '''
Generate a git commit message for this diff.
Write the message in STRICT PAST TENSE (e.g., "Fixed bug", "Added feature", "feat: Added feature").
$styleInstruction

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

      // Check for quota exceeded errors
      final errorMessage = e.toString().toLowerCase();
      if (errorMessage.contains('quota') ||
          errorMessage.contains('rate limit') ||
          errorMessage.contains('resource exhausted') ||
          errorMessage.contains('429')) {
        throw QuotaExceededException();
      }

      throw Exception('Failed to generate commit message: $e');
    }
  }
}
