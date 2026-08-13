import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/services/rust_git_service.dart';

void main() {
  test('unavailable Rust service reports no values', () async {
    final service = RustGitService.unavailableForTests();

    expect(service.isAvailable, isFalse);
    expect(await service.isGitRepo('unused'), isNull);
    expect(await service.getCurrentBranch('unused'), isNull);
    expect(await service.getStatus('unused'), isNull);
    expect(await service.getRecentCommits('unused'), isNull);
    expect(await service.getDiffStats('unused'), isNull);
    expect(await service.stageFile('unused', 'file.txt'), isFalse);
    expect(await service.unstageFile('unused', 'file.txt'), isFalse);
    expect(await service.discardFile('unused', 'file.txt'), isFalse);
  });
}
