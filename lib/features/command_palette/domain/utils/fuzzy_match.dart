class FuzzyMatchResult {
  final int score;
  final List<int> matchedIndices;

  const FuzzyMatchResult(this.score, this.matchedIndices);
}

/// Simple fuzzy matcher that checks if all characters in [pattern] appear
/// in [target] in order (case-insensitive). Returns a [FuzzyMatchResult]
/// with a score and matched character indices, or `null` if no match.
///
/// Scoring bonuses:
/// - +1 per matched character (base)
/// - +3 for consecutive matches
/// - +5 for matches at word boundaries (after space, _, -)
/// - +10 for match at the start of the target
FuzzyMatchResult? fuzzyMatch(String pattern, String target) {
  if (pattern.isEmpty) return const FuzzyMatchResult(0, []);

  final patternLower = pattern.toLowerCase();
  final targetLower = target.toLowerCase();
  final matchedIndices = <int>[];
  int score = 0;
  int patternIdx = 0;
  int lastMatchIdx = -2;

  for (int i = 0;
      i < targetLower.length && patternIdx < patternLower.length;
      i++) {
    if (targetLower[i] == patternLower[patternIdx]) {
      matchedIndices.add(i);

      // Consecutive match bonus
      if (i == lastMatchIdx + 1) score += 3;

      // Word boundary bonus
      if (i == 0 || ' _-:'.contains(target[i - 1])) score += 5;

      // Start of string bonus
      if (i == 0) score += 10;

      score += 1; // base point
      lastMatchIdx = i;
      patternIdx++;
    }
  }

  // All pattern characters must be found
  if (patternIdx < patternLower.length) return null;

  return FuzzyMatchResult(score, matchedIndices);
}
