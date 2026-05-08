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

  @override
  Future<String> resolveConflict(
    String apiKey,
    String filePath,
    String conflictedContent,
  ) async {
    if (apiKey.isEmpty) {
      throw Exception('OpenAI API Key is empty');
    }

    final prompt = _conflictResolverPrompt(filePath, conflictedContent);
    OpenAI.apiKey = apiKey;

    try {
      developer.log('OpenAIService: Resolving conflict for $filePath');
      final completion = await OpenAI.instance.chat
          .create(
            model: 'gpt-5-nano',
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
          .timeout(const Duration(seconds: 30));

      final text = completion.choices.first.message.content?.first.text ?? '';
      return _stripFences(text);
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('quota') ||
          msg.contains('rate limit') ||
          msg.contains('429') ||
          msg.contains('insufficient_quota')) {
        throw QuotaExceededException();
      }
      if (e is TimeoutException || msg.contains('timeout')) {
        throw AiNetworkTimeoutException();
      }
      throw Exception('Failed to resolve conflict (OpenAI): $e');
    }
  }
}

String _conflictResolverPrompt(String filePath, String conflictedContent) =>
    '''
You are an expert programmer. Resolve the merge conflicts in the file below
and return ONLY the resolved file content. Do NOT include explanations,
commentary, markdown fences, or any text before/after the file content.

Rules:
- Preserve all unrelated content exactly as-is.
- For each conflict, choose the most likely correct merge — usually keeping
  both sides' intent rather than discarding one. If the two sides truly
  cannot be merged (e.g., contradictory logic), prefer the one that looks
  more recent / complete.
- Keep the original line endings, indentation, and trailing newlines.

File path: $filePath

File content (with conflict markers):
$conflictedContent
''';

/// Strip the leading/trailing markdown fence wrapper an LLM sometimes adds
/// despite being told not to.
String _stripFences(String s) {
  final trimmed = s.trim();
  final openFence = RegExp(r'^```[\w-]*\n');
  final closeFence = RegExp(r'\n```\s*$');
  return trimmed.replaceFirst(openFence, '').replaceFirst(closeFence, '');
}
