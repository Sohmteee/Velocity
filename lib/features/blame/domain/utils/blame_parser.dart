import 'package:velocity/features/blame/domain/models/blame_line.dart';

/// Parses `git blame --porcelain` output into a list of [BlameLine]s.
///
/// Porcelain format groups output by commit. The first line for each commit
/// is the header `[sha] [orig-line] [final-line] [num-lines-in-group]`,
/// followed by one or more metadata lines (`author Foo`, `author-mail
/// [a@b]`, `author-time [unix-ts]`, `summary [subject]`, etc.), then a
/// content line beginning with TAB. Subsequent lines from the same commit
/// repeat just the header (no metadata) and a TAB-prefixed content line —
/// our parser folds those back to the metadata captured the first time we
/// saw that SHA.
List<BlameLine> parseBlamePorcelain(String raw) {
  if (raw.isEmpty) return const [];

  // Cache of metadata we've seen for each SHA — porcelain only emits it once
  // per commit, but we need it for every line that commit produced.
  final commits = <String, _CommitMeta>{};
  final out = <BlameLine>[];

  final lines = raw.split('\n');
  int i = 0;
  while (i < lines.length) {
    final header = lines[i];
    if (header.isEmpty) {
      i++;
      continue;
    }

    // Header: "<sha> <origLine> <finalLine> [<numLines>]"
    final parts = header.split(' ');
    if (parts.length < 3) {
      i++;
      continue;
    }
    final sha = parts[0];
    final finalLine = int.tryParse(parts[2]) ?? 0;
    i++;

    // Walk metadata lines until we hit the TAB-prefixed content line.
    final meta = commits[sha] ?? _CommitMeta.empty();
    while (i < lines.length && !lines[i].startsWith('\t')) {
      final ml = lines[i];
      if (ml.startsWith('author ')) {
        meta.author = ml.substring('author '.length);
      } else if (ml.startsWith('author-mail ')) {
        meta.email = ml
            .substring('author-mail '.length)
            .replaceAll('<', '')
            .replaceAll('>', '');
      } else if (ml.startsWith('author-time ')) {
        final ts = int.tryParse(ml.substring('author-time '.length)) ?? 0;
        meta.time = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
      } else if (ml.startsWith('summary ')) {
        meta.summary = ml.substring('summary '.length);
      }
      // Other fields (committer, previous, filename, boundary) are ignored.
      i++;
    }
    commits[sha] = meta;

    // Content line — the actual file text for this line.
    String content = '';
    if (i < lines.length && lines[i].startsWith('\t')) {
      content = lines[i].substring(1);
      i++;
    }

    out.add(BlameLine(
      lineNumber: finalLine,
      sha: sha,
      author: meta.author,
      email: meta.email,
      authorTime: meta.time,
      summary: meta.summary,
      content: content,
    ));
  }

  return out;
}

class _CommitMeta {
  String author;
  String email;
  DateTime time;
  String summary;

  _CommitMeta({
    required this.author,
    required this.email,
    required this.time,
    required this.summary,
  });

  factory _CommitMeta.empty() => _CommitMeta(
        author: '',
        email: '',
        time: DateTime.fromMillisecondsSinceEpoch(0),
        summary: '',
      );
}
