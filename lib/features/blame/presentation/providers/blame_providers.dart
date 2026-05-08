import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/features/blame/domain/models/blame_line.dart';
import 'package:velocity/features/blame/domain/utils/blame_parser.dart';

/// Composite key for the family provider — Riverpod families need a single
/// argument with proper equality, so we wrap the three inputs in a value
/// type with `==` and `hashCode`.
class BlameKey {
  final String repoPath;
  final String filePath;

  /// Optional ref to blame at (commit SHA, branch, tag). Null = HEAD.
  final String? ref;

  const BlameKey({
    required this.repoPath,
    required this.filePath,
    this.ref,
  });

  @override
  bool operator ==(Object other) =>
      other is BlameKey &&
      other.repoPath == repoPath &&
      other.filePath == filePath &&
      other.ref == ref;

  @override
  int get hashCode => Object.hash(repoPath, filePath, ref);
}

/// Lazy `git blame` for [BlameKey]. Cached with `keepAlive` so flipping
/// between blame and diff for the same file is instant.
final blameProvider =
    FutureProvider.family<List<BlameLine>, BlameKey>((ref, key) async {
  ref.keepAlive();
  final git = ref.watch(gitServiceProvider);
  final raw = await git.blame(
    key.repoPath,
    key.filePath,
    ref: key.ref,
  );
  return parseBlamePorcelain(raw);
});
