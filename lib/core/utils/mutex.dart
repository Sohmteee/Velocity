import 'dart:async';

/// A simple serial-queue mutex (kept for backward compatibility).
class Mutex {
  Future<void> _last = Future.value();

  Future<T> protect<T>(Future<T> Function() criticalSection) async {
    final previous = _last;
    final completer = Completer<void>();
    _last = completer.future;

    try {
      await previous;
    } catch (_) {
      // Ignore errors from previous tasks
    }

    try {
      return await criticalSection();
    } finally {
      completer.complete();
    }
  }
}

/// A read-write mutex that allows concurrent reads but exclusive writes.
///
/// - Multiple readers can run simultaneously.
/// - A writer waits for all active readers to finish, then runs exclusively.
/// - New readers wait while a writer is active or queued (writer-priority to
///   prevent starvation).
///
/// IMPORTANT: State (counters/flags) is claimed by [_releaseQueued] BEFORE
/// completing any completer, so no other task can sneak in between the
/// completer resolving and the continuation running.
class ReadWriteMutex {
  int _activeReaders = 0;
  bool _writerActive = false;
  final _readQueue = <Completer<void>>[];
  final _writeQueue = <Completer<void>>[];

  /// Run [fn] as a read operation (concurrent with other reads).
  Future<T> protectRead<T>(Future<T> Function() fn) async {
    if (_writerActive || _writeQueue.isNotEmpty) {
      final completer = Completer<void>();
      _readQueue.add(completer);
      await completer.future;
      // _activeReaders was already incremented by _releaseQueued
    } else {
      _activeReaders++;
    }

    try {
      return await fn();
    } finally {
      _activeReaders--;
      _releaseQueued();
    }
  }

  /// Run [fn] as a write operation (exclusive — no other reads or writes).
  Future<T> protectWrite<T>(Future<T> Function() fn) async {
    if (_writerActive || _activeReaders > 0) {
      final completer = Completer<void>();
      _writeQueue.add(completer);
      await completer.future;
      // _writerActive was already set by _releaseQueued
    } else {
      _writerActive = true;
    }

    try {
      return await fn();
    } finally {
      _writerActive = false;
      _releaseQueued();
    }
  }

  void _releaseQueued() {
    // Writer priority: if a writer is waiting, release it (only if no readers)
    if (_writeQueue.isNotEmpty && _activeReaders == 0 && !_writerActive) {
      _writerActive = true; // Claim lock before releasing
      final writer = _writeQueue.removeAt(0);
      writer.complete();
      return;
    }

    // Otherwise release all queued readers (they can run concurrently)
    if (!_writerActive && _writeQueue.isEmpty && _readQueue.isNotEmpty) {
      final readers = List<Completer<void>>.from(_readQueue);
      _readQueue.clear();
      _activeReaders += readers.length; // Claim all read slots before releasing
      for (final reader in readers) {
        reader.complete();
      }
    }
  }
}
