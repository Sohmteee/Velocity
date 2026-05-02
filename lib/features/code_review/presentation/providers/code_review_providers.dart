import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:dart_openai/dart_openai.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/ai_service.dart';
import 'package:velocity/features/code_review/domain/models/review_models.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------

/// Holds the latest review result (or null) per project path.
final codeReviewResultProvider =
    StateProvider.family<CodeReviewResult?, String>((ref, path) => null);

/// Whether a review is currently in progress for a given path.
final codeReviewLoadingProvider =
    StateProvider.family<bool, String>((ref, path) => false);

/// Status text shown during review generation.
final codeReviewStatusProvider =
    StateProvider.family<String, String>((ref, path) => '');

// ---------------------------------------------------------------------------
// Review logic
// ---------------------------------------------------------------------------

const _reviewPrompt = '''
You are an expert code reviewer. Analyze the following git diff and provide a structured code review.

For each finding, output a JSON object with these fields:
- "severity": one of "critical", "warning", "suggestion", or "praise"
- "file": the file path the finding relates to
- "line_start": the approximate line number (from the diff) where the issue is, or null
- "title": a short title (under 60 chars)
- "message": a clear explanation of the issue and how to fix it

Respond with ONLY a JSON object in this exact format (no markdown, no code fences):
{
  "summary": "A 1-2 sentence overall assessment of the changes",
  "items": [ ...array of finding objects... ]
}

Rules:
- Focus on bugs, security issues, performance problems, and code quality
- "critical" = bugs, crashes, security vulnerabilities, data loss risks
- "warning" = performance issues, error handling gaps, potential edge cases
- "suggestion" = style improvements, better naming, refactoring ideas
- "praise" = well-written code, good patterns, nice improvements
- Be concise and actionable — no filler text
- If the code looks good, say so in the summary and include a "praise" item
- Limit to the 15 most important findings
- Do NOT wrap the response in markdown code fences

Diff:
''';

/// Runs an AI code review on the current uncommitted changes.
Future<void> performCodeReview(WidgetRef ref, String projectPath) async {
  final settings = ref.read(settingsProvider);

  if (settings.apiConfigs.isEmpty) {
    throw Exception('No AI API keys configured.');
  }

  ref.read(codeReviewLoadingProvider(projectPath).notifier).state = true;
  ref.read(codeReviewStatusProvider(projectPath).notifier).state =
      'Calculating diff...';

  try {
    // Get the full diff of uncommitted changes
    final gitService = ref.read(gitServiceProvider);
    final diff = await gitService.runGitCommand(['diff', 'HEAD'], projectPath);

    if (diff.trim().isEmpty) {
      ref.read(codeReviewStatusProvider(projectPath).notifier).state = '';
      ref.read(codeReviewLoadingProvider(projectPath).notifier).state = false;
      throw Exception('No changes to review.');
    }

    // Truncate if needed
    final truncLimit = _getTruncationLimit(settings.diffTruncationLevel);
    String processedDiff = diff;
    if (processedDiff.length > truncLimit) {
      processedDiff =
          '${processedDiff.substring(0, truncLimit)}\n... (diff truncated)';
    }

    final prompt = '$_reviewPrompt$processedDiff';

    // Try each configured AI key with failover
    String? rawResponse;
    Object? lastError;

    for (int i = 0; i < settings.apiConfigs.length; i++) {
      final config = settings.apiConfigs[i];
      final statusPrefix = settings.apiConfigs.length > 1
          ? 'Key ${i + 1}/${settings.apiConfigs.length}: '
          : '';

      ref.read(codeReviewStatusProvider(projectPath).notifier).state =
          '${statusPrefix}Reviewing code...';

      try {
        rawResponse = await _callAi(config, prompt);
        break; // success
      } catch (e) {
        developer.log('CodeReview: Error with ${config.provider} key $i: $e');
        lastError = e;

        if (e is QuotaExceededException || e is AiNetworkTimeoutException) {
          continue; // try next key
        }
        // For other errors, also try next key
        continue;
      }
    }

    if (rawResponse == null) {
      throw lastError ?? Exception('All AI keys failed.');
    }

    // Parse the response
    final result = _parseReviewResponse(rawResponse);

    ref.read(codeReviewResultProvider(projectPath).notifier).state = result;
    ref.read(codeReviewStatusProvider(projectPath).notifier).state = '';
  } finally {
    ref.read(codeReviewLoadingProvider(projectPath).notifier).state = false;
  }
}

// ---------------------------------------------------------------------------
// AI call helpers
// ---------------------------------------------------------------------------

Future<String> _callAi(ApiKeyConfig config, String prompt) async {
  if (config.provider == AIProvider.google) {
    return _callGemini(config.key, prompt);
  } else {
    return _callOpenAI(config.key, prompt);
  }
}

Future<String> _callGemini(String apiKey, String prompt) async {
  const models = ['gemini-2.5-flash', 'gemini-flash-latest', 'gemini-2.5-flash-lite'];

  Object? lastError;
  for (final modelName in models) {
    try {
      final model = GenerativeModel(model: modelName, apiKey: apiKey);
      final response = await model
          .generateContent([Content.text(prompt)])
          .timeout(const Duration(seconds: 45));

      return response.text ?? '';
    } catch (e) {
      lastError = e;
      final msg = e.toString().toLowerCase();
      // Only retry with next model if this model is unavailable
      if (!msg.contains('404') &&
          !msg.contains('not found') &&
          !msg.contains('not supported')) {
        rethrow;
      }
    }
  }
  throw lastError ?? Exception('All Gemini models failed.');
}

Future<String> _callOpenAI(String apiKey, String prompt) async {
  OpenAI.apiKey = apiKey;

  try {
    final response = await OpenAI.instance.chat
        .create(
          model: 'gpt-5-nano',
          messages: [
            OpenAIChatCompletionChoiceMessageModel(
              content: [
                OpenAIChatCompletionChoiceMessageContentItemModel.text(prompt),
              ],
              role: OpenAIChatMessageRole.user,
            ),
          ],
        )
        .timeout(const Duration(seconds: 45));

    return response.choices.first.message.content?.first.text ?? '';
  } catch (e) {
    final msg = e.toString().toLowerCase();
    if (msg.contains('404') || msg.contains('model_not_found')) {
      // Fallback model
      final response = await OpenAI.instance.chat
          .create(
            model: 'gpt-4o-mini',
            messages: [
              OpenAIChatCompletionChoiceMessageModel(
                content: [
                  OpenAIChatCompletionChoiceMessageContentItemModel.text(prompt),
                ],
                role: OpenAIChatMessageRole.user,
              ),
            ],
          )
          .timeout(const Duration(seconds: 45));
      return response.choices.first.message.content?.first.text ?? '';
    }
    rethrow;
  }
}

// ---------------------------------------------------------------------------
// Response parsing
// ---------------------------------------------------------------------------

CodeReviewResult _parseReviewResponse(String raw) {
  // Strip markdown code fences if present
  var cleaned = raw
      .replaceAll(RegExp(r'^```json\s*', multiLine: true), '')
      .replaceAll(RegExp(r'^```\s*$', multiLine: true), '')
      .trim();

  try {
    final json = jsonDecode(cleaned) as Map<String, dynamic>;
    final summary = json['summary'] as String? ?? 'Review complete.';
    final rawItems = json['items'] as List<dynamic>? ?? [];

    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map((m) => ReviewItem.fromMap(m))
        .toList();

    // Sort: critical first, then warning, suggestion, praise
    items.sort((a, b) => a.severity.index.compareTo(b.severity.index));

    return CodeReviewResult(
      summary: summary,
      items: items,
      timestamp: DateTime.now(),
    );
  } catch (e) {
    developer.log('CodeReview: Failed to parse response: $e');
    developer.log('CodeReview: Raw response: $cleaned');

    // If parsing fails, treat the entire response as a summary with no items
    return CodeReviewResult(
      summary: cleaned.isNotEmpty
          ? cleaned.substring(0, cleaned.length.clamp(0, 500))
          : 'Review completed but response could not be parsed.',
      items: [],
      timestamp: DateTime.now(),
    );
  }
}

int _getTruncationLimit(String level) {
  return switch (level) {
    'Low' => 3000,
    'Medium' => 5000,
    'High' => 10000,
    'Very High' => 20000,
    _ => 5000,
  };
}
