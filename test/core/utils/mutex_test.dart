import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/utils/mutex.dart';

void main() {
  group('Mutex.protect', () {
    test('executes single task immediately', () async {
      final mutex = Mutex();
      final result = await mutex.protect(() async => 42);
      expect(result, 42);
    });

    test('executes tasks serially (not concurrently)', () async {
      final mutex = Mutex();
      final results = <int>[];
      final completer1 = Completer<void>();

      // Start first task that waits
      final future1 = mutex.protect(() async {
        await completer1.future;
        results.add(1);
        return 1;
      });

      // Start second task — should wait for first
      final future2 = mutex.protect(() async {
        results.add(2);
        return 2;
      });

      // Second should not have run yet
      await Future.delayed(Duration.zero);
      expect(results, isEmpty);

      // Complete first
      completer1.complete();
      await future1;
      await future2;
      expect(results, [1, 2]);
    });

    test('returns result from critical section', () async {
      final mutex = Mutex();
      final result = await mutex.protect(() async => 'hello');
      expect(result, 'hello');
    });

    test('propagates errors from critical section', () async {
      final mutex = Mutex();
      expect(
        () => mutex.protect(() async => throw Exception('oops')),
        throwsA(isA<Exception>()),
      );
    });

    test('continues processing after a failed task', () async {
      final mutex = Mutex();

      // First task throws
      try {
        await mutex.protect(() async => throw Exception('fail'));
      } catch (_) {}

      // Second task should still work
      final result = await mutex.protect(() async => 'ok');
      expect(result, 'ok');
    });

    test('preserves FIFO ordering', () async {
      final mutex = Mutex();
      final results = <int>[];
      final blocker = Completer<void>();

      mutex.protect(() async {
        await blocker.future;
        results.add(0);
      });

      for (var i = 1; i <= 5; i++) {
        final idx = i;
        mutex.protect(() async {
          results.add(idx);
        });
      }

      blocker.complete();
      // Wait for all to complete
      await Future.delayed(const Duration(milliseconds: 50));
      expect(results, [0, 1, 2, 3, 4, 5]);
    });

    test('handles many concurrent protect calls', () async {
      final mutex = Mutex();
      final results = <int>[];

      final futures = List.generate(100, (i) {
        return mutex.protect(() async {
          results.add(i);
          return i;
        });
      });

      await Future.wait(futures);
      expect(results.length, 100);
      // Should be in order since mutex serializes
      expect(results, List.generate(100, (i) => i));
    });
  });

  group('ReadWriteMutex.protectRead', () {
    test('allows concurrent reads', () async {
      final mutex = ReadWriteMutex();
      final completer1 = Completer<void>();
      final completer2 = Completer<void>();
      var read1Started = false;
      var read2Started = false;

      final f1 = mutex.protectRead(() async {
        read1Started = true;
        await completer1.future;
        return 1;
      });

      final f2 = mutex.protectRead(() async {
        read2Started = true;
        await completer2.future;
        return 2;
      });

      await Future.delayed(Duration.zero);
      // Both reads should have started concurrently
      expect(read1Started, true);
      expect(read2Started, true);

      completer1.complete();
      completer2.complete();
      expect(await f1, 1);
      expect(await f2, 2);
    });

    test('blocks reads while writer is active', () async {
      final mutex = ReadWriteMutex();
      final writeCompleter = Completer<void>();
      var readStarted = false;

      mutex.protectWrite(() async {
        await writeCompleter.future;
      });

      await Future.delayed(Duration.zero);

      final readFuture = mutex.protectRead(() async {
        readStarted = true;
        return 'read';
      });

      await Future.delayed(Duration.zero);
      expect(readStarted, false);

      writeCompleter.complete();
      final result = await readFuture;
      expect(readStarted, true);
      expect(result, 'read');
    });

    test('blocks reads while writer is queued (writer priority)', () async {
      final mutex = ReadWriteMutex();
      final readBlocker = Completer<void>();
      var laterReadStarted = false;

      // Start a read
      mutex.protectRead(() async {
        await readBlocker.future;
      });

      await Future.delayed(Duration.zero);

      // Queue a writer (waits for active reader)
      mutex.protectWrite(() async {});

      await Future.delayed(Duration.zero);

      // Queue a reader — should wait because a writer is queued
      final laterRead = mutex.protectRead(() async {
        laterReadStarted = true;
        return 'later';
      });

      await Future.delayed(Duration.zero);
      expect(laterReadStarted, false);

      readBlocker.complete();
      await laterRead;
      expect(laterReadStarted, true);
    });

    test('returns result from read function', () async {
      final mutex = ReadWriteMutex();
      final result = await mutex.protectRead(() async => 'data');
      expect(result, 'data');
    });
  });

  group('ReadWriteMutex.protectWrite', () {
    test('blocks write while readers are active', () async {
      final mutex = ReadWriteMutex();
      final readCompleter = Completer<void>();
      var writeStarted = false;

      mutex.protectRead(() async {
        await readCompleter.future;
      });

      await Future.delayed(Duration.zero);

      final writeFuture = mutex.protectWrite(() async {
        writeStarted = true;
      });

      await Future.delayed(Duration.zero);
      expect(writeStarted, false);

      readCompleter.complete();
      await writeFuture;
      expect(writeStarted, true);
    });

    test('blocks write while another writer is active', () async {
      final mutex = ReadWriteMutex();
      final writer1Completer = Completer<void>();
      var writer2Started = false;

      mutex.protectWrite(() async {
        await writer1Completer.future;
      });

      await Future.delayed(Duration.zero);

      final write2 = mutex.protectWrite(() async {
        writer2Started = true;
      });

      await Future.delayed(Duration.zero);
      expect(writer2Started, false);

      writer1Completer.complete();
      await write2;
      expect(writer2Started, true);
    });

    test('releases all queued readers after write completes', () async {
      final mutex = ReadWriteMutex();
      final writeCompleter = Completer<void>();
      final readResults = <int>[];

      mutex.protectWrite(() async {
        await writeCompleter.future;
      });

      await Future.delayed(Duration.zero);

      // Queue multiple readers
      final r1 = mutex.protectRead(() async {
        readResults.add(1);
        return 1;
      });
      final r2 = mutex.protectRead(() async {
        readResults.add(2);
        return 2;
      });
      final r3 = mutex.protectRead(() async {
        readResults.add(3);
        return 3;
      });

      await Future.delayed(Duration.zero);
      expect(readResults, isEmpty);

      writeCompleter.complete();
      await Future.wait([r1, r2, r3]);
      expect(readResults.length, 3);
    });

    test('returns result from write function', () async {
      final mutex = ReadWriteMutex();
      final result = await mutex.protectWrite(() async => 'written');
      expect(result, 'written');
    });
  });

  group('ReadWriteMutex writer priority', () {
    test('prioritizes queued writers over queued readers', () async {
      final mutex = ReadWriteMutex();
      final activeReadCompleter = Completer<void>();
      final results = <String>[];

      // Active read
      mutex.protectRead(() async {
        await activeReadCompleter.future;
        results.add('read1');
      });

      await Future.delayed(Duration.zero);

      // Queue a write (waits for reader)
      final w = mutex.protectWrite(() async {
        results.add('write');
      });

      // Queue another read (should wait for write due to writer priority)
      final r = mutex.protectRead(() async {
        results.add('read2');
      });

      activeReadCompleter.complete();
      await w;
      await r;
      // Write should execute before the queued read
      expect(results.indexOf('write'), lessThan(results.indexOf('read2')));
    });
  });

  group('ReadWriteMutex edge cases', () {
    test('handles error in read function', () async {
      final mutex = ReadWriteMutex();
      expect(
        () => mutex.protectRead(() async => throw Exception('read error')),
        throwsA(isA<Exception>()),
      );
      // Should still work after error
      final result = await mutex.protectRead(() async => 'ok');
      expect(result, 'ok');
    });

    test('handles error in write function', () async {
      final mutex = ReadWriteMutex();
      expect(
        () => mutex.protectWrite(() async => throw Exception('write error')),
        throwsA(isA<Exception>()),
      );
      // Should still work after error
      final result = await mutex.protectWrite(() async => 'ok');
      expect(result, 'ok');
    });

    test('concurrent reads complete independently', () async {
      final mutex = ReadWriteMutex();
      final c1 = Completer<void>();
      final c2 = Completer<void>();
      var r1Done = false;

      final f1 = mutex.protectRead(() async {
        await c1.future;
        r1Done = true;
        return 1;
      });

      final f2 = mutex.protectRead(() async {
        await c2.future;
        return 2;
      });

      // Complete f2 first
      c2.complete();
      expect(await f2, 2);
      expect(r1Done, false); // f1 still running

      c1.complete();
      expect(await f1, 1);
    });
  });
}
