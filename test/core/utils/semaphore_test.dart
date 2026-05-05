import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/utils/semaphore.dart';

void main() {
  group('Semaphore.run', () {
    test('allows up to maxCount concurrent tasks', () async {
      final semaphore = Semaphore(3);
      var running = 0;
      var maxRunning = 0;
      final completers = List.generate(5, (_) => Completer<void>());

      final futures = List.generate(5, (i) {
        return semaphore.run(() async {
          running++;
          if (running > maxRunning) maxRunning = running;
          await completers[i].future;
          running--;
          return i;
        });
      });

      await Future.delayed(Duration.zero);
      expect(maxRunning, 3); // Only 3 should start

      // Complete all
      for (final c in completers) {
        c.complete();
      }
      await Future.wait(futures);
    });

    test('queues tasks beyond maxCount', () async {
      final semaphore = Semaphore(2);
      final completers = List.generate(4, (_) => Completer<void>());
      var task3Started = false;
      var task4Started = false;

      semaphore.run(() async {
        await completers[0].future;
      });
      semaphore.run(() async {
        await completers[1].future;
      });
      semaphore.run(() async {
        task3Started = true;
        await completers[2].future;
      });
      semaphore.run(() async {
        task4Started = true;
        await completers[3].future;
      });

      await Future.delayed(Duration.zero);
      expect(task3Started, false);
      expect(task4Started, false);

      // Free one slot
      completers[0].complete();
      await Future.delayed(Duration.zero);
      expect(task3Started, true);
      expect(task4Started, false);

      // Free another slot
      completers[1].complete();
      await Future.delayed(Duration.zero);
      expect(task4Started, true);

      completers[2].complete();
      completers[3].complete();
    });

    test('releases next queued task when one completes', () async {
      final semaphore = Semaphore(1);
      final results = <int>[];
      final blocker = Completer<void>();

      final f1 = semaphore.run(() async {
        await blocker.future;
        results.add(1);
        return 1;
      });

      final f2 = semaphore.run(() async {
        results.add(2);
        return 2;
      });

      await Future.delayed(Duration.zero);
      expect(results, isEmpty);

      blocker.complete();
      await f1;
      await f2;
      expect(results, [1, 2]);
    });

    test('returns result from function', () async {
      final semaphore = Semaphore(5);
      final result = await semaphore.run(() async => 'hello');
      expect(result, 'hello');
    });

    test('propagates errors and releases slot', () async {
      final semaphore = Semaphore(1);

      // First task throws
      expect(
        () => semaphore.run(() async => throw Exception('fail')),
        throwsA(isA<Exception>()),
      );

      // Slot should be released, next task should work
      final result = await semaphore.run(() async => 'ok');
      expect(result, 'ok');
    });

    test('handles maxCount=1 (acts like mutex)', () async {
      final semaphore = Semaphore(1);
      final results = <int>[];

      final futures = List.generate(5, (i) {
        return semaphore.run(() async {
          results.add(i);
          return i;
        });
      });

      await Future.wait(futures);
      expect(results, [0, 1, 2, 3, 4]);
    });

    test('handles maxCount=5 with 10 tasks', () async {
      final semaphore = Semaphore(5);
      var peakConcurrency = 0;
      var current = 0;
      final completers = List.generate(10, (_) => Completer<void>());

      final futures = List.generate(10, (i) {
        return semaphore.run(() async {
          current++;
          if (current > peakConcurrency) peakConcurrency = current;
          await completers[i].future;
          current--;
          return i;
        });
      });

      await Future.delayed(Duration.zero);
      expect(peakConcurrency, 5);

      for (final c in completers) {
        c.complete();
      }
      await Future.wait(futures);
    });

    test('preserves FIFO ordering for queued tasks', () async {
      final semaphore = Semaphore(1);
      final results = <int>[];
      final blocker = Completer<void>();

      semaphore.run(() async {
        await blocker.future;
        results.add(0);
      });

      for (var i = 1; i <= 5; i++) {
        final idx = i;
        semaphore.run(() async {
          results.add(idx);
        });
      }

      blocker.complete();
      await Future.delayed(const Duration(milliseconds: 50));
      expect(results, [0, 1, 2, 3, 4, 5]);
    });

    test('error in one task does not block others', () async {
      final semaphore = Semaphore(1);
      final results = <String>[];

      try {
        await semaphore.run(() async => throw Exception('error'));
      } catch (_) {}

      await semaphore.run(() async {
        results.add('after_error');
      });

      expect(results, ['after_error']);
    });
  });
}
