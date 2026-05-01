import 'dart:async';
import 'dart:developer' as developer;

import 'package:dart_openai/dart_openai.dart';
import 'package:velocity/core/services/ai_service.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

class OpenAIService implements AiService {
  @override
  Future<String> generateCommitMessage(
    String apiKey,
    String diff, {
    int truncationLimit = 5000,
    CommitStyle style = CommitStyle.standard,
    String? customPrompt,
  }) async {
    if (apiKey.isEmpty) {
      throw Exception('OpenAI API Key is empty');
    }

    String processedDiff = diff;
    if (processedDiff.length > truncationLimit) {
      processedDiff =
          '${processedDiff.substring(0, truncationLimit)}\n... (diff truncated)';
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

    OpenAI.apiKey = apiKey;

    try {
      developer.log('OpenAIService: Sending request to OpenAI API...');

      final chatCompletion = await OpenAI.instance.chat
          .create(
            model: "gpt-5-nano",
            messages: [
              OpenAIChatCompletionChoiceMessageModel(
                content: [
                  OpenAIChatCompletionChoiceMessageContentItemModel.text(
                    prompt,
                  ),
                ],
                role: OpenAIChatMessageRole.user,
              ),
            ],
          )
          .timeout(const Duration(seconds: 20));

      final text =
          chatCompletion.choices.first.message.content?.first.text ??
          'Update files';
      return text.replaceAll(RegExp(r'^```.*$', multiLine: true), '').trim();
    } catch (e) {
      developer.log('OpenAIService: Error: $e');

      final errorMessage = e.toString().toLowerCase();

      if (errorMessage.contains('quota') ||
          errorMessage.contains('rate limit') ||
          errorMessage.contains('429') ||
          errorMessage.contains('insufficient_quota')) {
        throw QuotaExceededException();
      }
      
      if (e is TimeoutException || errorMessage.contains('timeout')) {
        throw AiNetworkTimeoutException();
      }

      // Fallback logic for model not found
      if (errorMessage.contains('404') ||
          errorMessage.contains('model_not_found')) {
        developer.log(
          'OpenAIService: gpt-5-nano not found, falling back to gpt-4o-mini',
        );
        try {
          final fallbackCompletion = await OpenAI.instance.chat
              .create(
                model: "gpt-4o-mini",
                messages: [
                  OpenAIChatCompletionChoiceMessageModel(
                    content: [
                      OpenAIChatCompletionChoiceMessageContentItemModel.text(
                        prompt,
                      ),
                    ],
                    role: OpenAIChatMessageRole.user,
                  ),
                ],
              )
              .timeout(const Duration(seconds: 20));
          final text =
              fallbackCompletion.choices.first.message.content?.first.text ??
              'Update files';
          return text
              .replaceAll(RegExp(r'^```.*$', multiLine: true), '')
              .trim();
        } catch (fallbackError) {
          final fallbackErrorMessage = fallbackError.toString().toLowerCase();
          if (fallbackErrorMessage.contains('quota') ||
              fallbackErrorMessage.contains('rate limit') ||
              fallbackErrorMessage.contains('429') ||
              fallbackErrorMessage.contains('insufficient_quota')) {
            throw QuotaExceededException();
          }
          if (fallbackError is TimeoutException || fallbackErrorMessage.contains('timeout')) {
            throw AiNetworkTimeoutException();
          }
          throw Exception(
            'Failed to generate commit message (OpenAI Fallback): $fallbackError',
          );
        }
      }

      throw Exception('Failed to generate commit message (OpenAI): $e');
    }
  }
}
