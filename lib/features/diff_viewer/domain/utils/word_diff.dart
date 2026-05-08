/// One token of a word-level diff.
class DiffToken {
  final String text;

  /// True when the token differs from the paired line (additions on the new
  /// side, deletions on the old side). False for unchanged context tokens
  /// shared between the two lines.
  final bool changed;

  const DiffToken(this.text, {this.changed = false});
}

/// A pair of token streams produced by [wordDiff] — one per side.
class WordDiffResult {
  final List<DiffToken> left;
  final List<DiffToken> right;

  const WordDiffResult({required this.left, required this.right});
}

/// Token regex: any whitespace run, any word run, or any single
/// non-whitespace/non-word character. Preserves the exact byte content of
/// the line so re-joined tokens equal the input.
final _tokenPattern = RegExp(r'\s+|\w+|[^\s\w]');

List<String> _tokenize(String s) =>
    _tokenPattern.allMatches(s).map((m) => m.group(0)!).toList();

/// Token-level diff between two lines. Used by the side-by-side and unified
/// diff views to highlight only the bytes that changed within paired
/// `-` / `+` lines, instead of coloring the whole line.
///
/// Implementation is the textbook LCS-on-tokens DP — O(m*n) time and space.
/// At single-line scale (typically <300 tokens) that's fine.
WordDiffResult wordDiff(String oldText, String newText) {
  final a = _tokenize(oldText);
  final b = _tokenize(newText);
  final m = a.length;
  final n = b.length;

  if (m == 0 && n == 0) {
    return const WordDiffResult(left: [], right: []);
  }

  // dp[i][j] = LCS length of a[i..] and b[j..]
  final dp = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
  for (var i = m - 1; i >= 0; i--) {
    for (var j = n - 1; j >= 0; j--) {
      if (a[i] == b[j]) {
        dp[i][j] = dp[i + 1][j + 1] + 1;
      } else {
        dp[i][j] = dp[i + 1][j] >= dp[i][j + 1]
            ? dp[i + 1][j]
            : dp[i][j + 1];
      }
    }
  }

  // Walk back to mark matched indices.
  final matchedA = <int>{};
  final matchedB = <int>{};
  var i = 0;
  var j = 0;
  while (i < m && j < n) {
    if (a[i] == b[j]) {
      matchedA.add(i);
      matchedB.add(j);
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }

  return WordDiffResult(
    left: _collapse([
      for (var k = 0; k < a.length; k++)
        DiffToken(a[k], changed: !matchedA.contains(k)),
    ]),
    right: _collapse([
      for (var k = 0; k < b.length; k++)
        DiffToken(b[k], changed: !matchedB.contains(k)),
    ]),
  );
}

/// Merge consecutive tokens with the same [changed] flag — fewer TextSpans,
/// less work for the text painter.
List<DiffToken> _collapse(List<DiffToken> tokens) {
  if (tokens.isEmpty) return tokens;
  final out = <DiffToken>[];
  var run = StringBuffer(tokens.first.text);
  var changed = tokens.first.changed;
  for (var k = 1; k < tokens.length; k++) {
    final t = tokens[k];
    if (t.changed == changed) {
      run.write(t.text);
    } else {
      out.add(DiffToken(run.toString(), changed: changed));
      run = StringBuffer(t.text);
      changed = t.changed;
    }
  }
  out.add(DiffToken(run.toString(), changed: changed));
  return out;
}
