import 'dart:async';
import 'dart:developer' as developer;
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

import 'package:velocity/core/services/ai_service.dart';

class GeminiService implements AiService {
  static const List<String> _modelFallbacks = [
    'gemini-2.5-flash',
    'gemini-flash-latest',
    'gemini-2.5-flash-lite',
  ];

  @override
  Future<String> generateCommitMessage(
    String apiKey,
    String diff, {
    int truncationLimit = 5000,
    CommitStyle style = CommitStyle.standard,
    String? customPrompt,
  }) async {
    if (apiKey.isEmpty) {
      throw Exception('Gemini API Key is empty');
    }

    // Truncate diff to avoid hitting token limits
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

    final content = [Content.text(prompt)];

    Object? lastError;
    for (final modelName in _modelFallbacks) {
      try {
        developer.log(
          'GeminiService: Sending request to Gemini API with $modelName...',
        );
        final model = GenerativeModel(model: modelName, apiKey: apiKey);
        final response = await model
            .generateContent(content)
            .timeout(const Duration(seconds: 20));

        final text = response.text ?? 'Update files';
        return text.replaceAll(RegExp(r'^```.*$', multiLine: true), '').trim();
      } catch (e) {
        developer.log('GeminiService: Error with $modelName: $e');
        lastError = e;

        final errorMessage = e.toString().toLowerCase();
        if (!_isModelUnavailableError(errorMessage)) {
          break;
        }
      }
    }

    final error = lastError ?? Exception('No Gemini models were attempted.');
    final errorMessage = error.toString().toLowerCase();
    if (errorMessage.contains('quota') ||
        errorMessage.contains('rate limit') ||
        errorMessage.contains('resource exhausted') ||
        errorMessage.contains('429')) {
      throw QuotaExceededException();
    }
    if (error is TimeoutException || errorMessage.contains('timeout')) {
      throw AiNetworkTimeoutException();
    }
    throw Exception('Failed to generate commit message: $error');
  }

  bool _isModelUnavailableError(String errorMessage) {
    return errorMessage.contains('404') ||
        errorMessage.contains('not found') ||
        errorMessage.contains('not supported for generatecontent') ||
        errorMessage.contains('model_not_found');
  }

  @override
  Future<String> resolveConflict(
    String apiKey,
    String filePath,
    String conflictedContent,
  ) async {
    if (apiKey.isEmpty) {
      throw Exception('Gemini API Key is empty');
    }

    final prompt = '''
You are an expert programmer. Resolve the merge conflicts in the file below
and return ONLY the resolved file content. Do NOT include explanations,
commentary, markdown fences, or any text before/after the file content.

Rules:
- Preserve all unrelated content exactly as-is.
- For each conflict, choose the most likely correct merge — usually keeping
  both sides' intent rather than discarding one.
- Keep the original line endings, indentation, and trailing newlines.

File path: $filePath

File content (with conflict markers):
$conflictedContent
''';

    final content = [Content.text(prompt)];

    Object? lastError;
    for (final modelName in _modelFallbacks) {
      try {
        developer.log(
          'GeminiService: Resolving conflict with $modelName for $filePath',
        );
        final model = GenerativeModel(model: modelName, apiKey: apiKey);
        final response = await model
            .generateContent(content)
            .timeout(const Duration(seconds: 30));

        final text = response.text ?? '';
        return _stripFences(text);
      } catch (e) {
        lastError = e;
        if (!_isModelUnavailableError(e.toString().toLowerCase())) {
          break;
        }
      }
    }

    final error = lastError ?? Exception('No Gemini models were attempted.');
    final errorMessage = error.toString().toLowerCase();
    if (errorMessage.contains('quota') ||
        errorMessage.contains('rate limit') ||
        errorMessage.contains('resource exhausted') ||
        errorMessage.contains('429')) {
      throw QuotaExceededException();
    }
    if (error is TimeoutException || errorMessage.contains('timeout')) {
      throw AiNetworkTimeoutException();
    }
    throw Exception('Failed to resolve conflict (Gemini): $error');
  }
}

/// Strips markdown fence wrappers an LLM sometimes adds despite the prompt
/// telling it not to. Keeps everything between the fences.
String _stripFences(String s) {
  final trimmed = s.trim();
  final openFence = RegExp(r'^```[\w-]*\n');
  final closeFence = RegExp(r'\n```\s*$');
  return trimmed.replaceFirst(openFence, '').replaceFirst(closeFence, '');
}
