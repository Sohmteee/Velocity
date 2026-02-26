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
  int _currentKeyIndex = 0;

  Future<String> generateCommitMessage(
    String apiKeysString,
    String diff, {
    int truncationLimit = 5000,
    CommitStyle style = CommitStyle.standard,
    String? customPrompt,
  }) async {
    if (apiKeysString.isEmpty) {
      throw Exception('API Key is empty');
    }

    // Parse keys by splitting on newlines or commas and cleaning up whitespace
    final availableKeys = apiKeysString
        .split(RegExp(r'[\n,]'))
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty)
        .toList();

    if (availableKeys.isEmpty) {
      throw Exception('No valid API keys found');
    }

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

    // Ensure the index is within bounds before looping
    if (_currentKeyIndex >= availableKeys.length) {
      _currentKeyIndex = 0;
    }

    int attempts = 0;
    final maxAttempts = availableKeys.length;

    while (attempts < maxAttempts) {
      final activeKey = availableKeys[_currentKeyIndex];
      final model = GenerativeModel(
        model: 'gemini-flash-lite-latest',
        apiKey: activeKey,
      );

      try {
        developer.log(
          'GeminiService: Sending request to Gemini API (Key Index: $_currentKeyIndex)...',
        );

        final response = await model
            .generateContent(content)
            .timeout(const Duration(seconds: 10));

        final text = response.text ?? 'Update files';
        // Strip markdown code block syntax if present
        return text.replaceAll(RegExp(r'^```.*$', multiLine: true), '').trim();
      } catch (e) {
        developer.log('GeminiService: Error generating content: $e');

        // Check for rate limit / quota errors
        final errorMessage = e.toString().toLowerCase();
        final isRateLimit =
            errorMessage.contains('quota') ||
            errorMessage.contains('rate limit') ||
            errorMessage.contains('resource exhausted') ||
            errorMessage.contains('429');

        if (isRateLimit) {
          developer.log(
            'GeminiService: Rate limit hit on key $_currentKeyIndex. Attempting failover...',
          );
          attempts++;

          if (attempts >= maxAttempts) {
            developer.log('GeminiService: All API keys have been exhausted.');
            throw QuotaExceededException(
              'All configured API keys have exceeded their quotas.',
            );
          }

          // Move to next key and loop
          _currentKeyIndex = (_currentKeyIndex + 1) % availableKeys.length;
          continue;
        }

        // If it's a different error, throw immediately (e.g., network error)
        throw Exception('Failed to generate commit message: $e');
      }
    }

    throw Exception(
      'Failed to generate commit message after multiple attempts.',
    );
  }
}
