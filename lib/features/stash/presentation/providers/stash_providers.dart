import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/features/stash/domain/models/stash_entry.dart';

/// Typed view over the existing [stashListProvider] in `git_providers.dart`
/// (which returns `List<Map<String, String>>` because it predates this
/// feature's typed model). Re-watches the raw provider so any invalidation
/// upstream propagates here.
final stashEntriesProvider =
    FutureProvider.family<List<StashEntry>, String>((ref, path) async {
  ref.keepAlive();
  final raw = await ref.watch(stashListProvider(path).future);
  return raw.map(StashEntry.fromMap).toList(growable: false);
});
