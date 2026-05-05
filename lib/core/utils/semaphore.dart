import 'dart:async';

/// A counting semaphore that limits concurrent execution to [maxCount] tasks.
///
/// IMPORTANT: Like [ReadWriteMutex], state (the count) is claimed BEFORE
/// completing any completer, so no other task can sneak in between the
/// completer resolving and the continuation running.
class Semaphore {
  final int maxCount;
  int _currentCount = 0;
  final _queue = <Completer<void>>[];

  Semaphore(this.maxCount);

  /// Run [fn] with concurrency limiting. If [maxCount] tasks are already
  /// running, this waits until a slot becomes available.
  Future<T> run<T>(Future<T> Function() fn) async {
    if (_currentCount >= maxCount) {
      final completer = Completer<void>();
      _queue.add(completer);
      await completer.future;
      // _currentCount was already incremented by the releasing task
    } else {
      _currentCount++;
    }
    try {
      return await fn();
    } finally {
      _currentCount--;
      _releaseNext();
    }
  }

  void _releaseNext() {
    if (_queue.isNotEmpty && _currentCount < maxCount) {
      _currentCount++; // Claim slot BEFORE completing
      final next = _queue.removeAt(0);
      next.complete();
    }
  }
}
