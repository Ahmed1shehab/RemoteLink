import 'package:rl_core/rl_core.dart';
import 'package:test/test.dart';

void main() {
  group('LatencyStats', () {
    test('rejects non-positive capacity', () {
      expect(() => LatencyStats(capacity: 0), throwsArgumentError);
      expect(() => LatencyStats(capacity: -4), throwsArgumentError);
    });

    test('empty tracker reports null percentiles and empty snapshot', () {
      final stats = LatencyStats();

      expect(stats.isEmpty, isTrue);
      expect(stats.isNotEmpty, isFalse);
      expect(stats.count, 0);
      expect(stats.totalCount, 0);
      expect(stats.p50, isNull);
      expect(stats.p95, isNull);
      expect(stats.min, isNull);
      expect(stats.max, isNull);
      expect(stats.latest, isNull);
      expect(stats.percentile(0), isNull);
      expect(stats.percentile(100), isNull);
      expect(stats.snapshot, equals(LatencySnapshot.empty));
    });

    test('rejects invalid percentile ranks even when empty', () {
      final stats = LatencyStats();

      expect(() => stats.percentile(-0.1), throwsArgumentError);
      expect(() => stats.percentile(100.1), throwsArgumentError);
      expect(() => stats.percentile(double.nan), throwsArgumentError);
      expect(() => stats.percentile(double.infinity), throwsArgumentError);
      expect(
        () => stats.percentile(double.negativeInfinity),
        throwsArgumentError,
      );
    });

    test('returns the sole sample for every percentile when count is 1', () {
      final stats = LatencyStats()..record(42.5);

      expect(stats.isEmpty, isFalse);
      expect(stats.isNotEmpty, isTrue);
      expect(stats.count, 1);
      expect(stats.totalCount, 1);
      expect(stats.p50, 42.5);
      expect(stats.p95, 42.5);
      expect(stats.min, 42.5);
      expect(stats.max, 42.5);
      expect(stats.latest, 42.5);
      expect(stats.percentile(0), 42.5);
      expect(stats.percentile(100), 42.5);
      expect(
        stats.snapshot,
        equals(
          const LatencySnapshot(
            count: 1,
            p50: 42.5,
            p95: 42.5,
            min: 42.5,
            max: 42.5,
            latest: 42.5,
          ),
        ),
      );
    });

    test('computes exact interpolated p50 and p95 on 0..100', () {
      final stats = LatencyStats(capacity: 128);
      for (var i = 0; i <= 100; i++) {
        stats.record(i.toDouble());
      }

      expect(stats.count, 101);
      expect(stats.totalCount, 101);
      expect(stats.percentile(0), closeTo(0.0, 1e-9));
      expect(stats.p50, closeTo(50.0, 1e-9));
      expect(stats.p95, closeTo(95.0, 1e-9));
      expect(stats.percentile(99), closeTo(99.0, 1e-9));
      expect(stats.percentile(100), closeTo(100.0, 1e-9));
      expect(stats.min, 0.0);
      expect(stats.max, 100.0);
      expect(stats.latest, 100.0);
    });

    test('linearly interpolates between ranks on unsorted inputs', () {
      final stats = LatencyStats(capacity: 16);
      // Unsorted version of [10, 20, 30, 40, 50]:
      // p50 rank = 0.5 * 4 = 2.0 -> 30.0
      // p95 rank = 0.95 * 4 = 3.8 -> 40 + 0.8 * (50 - 40) = 48.0
      for (final value in <double>[40, 10, 50, 20, 30]) {
        stats.record(value);
      }

      expect(stats.p50, closeTo(30.0, 1e-9));
      expect(stats.p95, closeTo(48.0, 1e-9));
      expect(stats.min, 10.0);
      expect(stats.max, 50.0);
      expect(stats.latest, 30.0);

      final snap = stats.snapshot;
      expect(snap.count, 5);
      expect(snap.p50, closeTo(30.0, 1e-9));
      expect(snap.p95, closeTo(48.0, 1e-9));
      expect(snap.min, 10.0);
      expect(snap.max, 50.0);
      expect(snap.latest, 30.0);
    });

    test('computes exact interpolated percentiles on 1..100', () {
      final stats = LatencyStats(capacity: 100);
      for (var i = 1; i <= 100; i++) {
        stats.record(i.toDouble());
      }

      // p50 rank = 0.5 * 99 = 49.5 -> 50.5
      // p95 rank = 0.95 * 99 = 94.05 -> 95.05
      expect(stats.p50, closeTo(50.5, 1e-9));
      expect(stats.p95, closeTo(95.05, 1e-9));
    });

    test('evicts oldest samples past capacity so old spikes roll off', () {
      final stats = LatencyStats(capacity: 5);

      // Initial burst of slow outliers.
      for (final spike in <double>[900, 800, 700]) {
        stats.record(spike);
      }
      expect(stats.p95, greaterThan(800));

      // Five fast samples completely replace the rolling window.
      for (final fast in <double>[10, 20, 30, 40, 50]) {
        stats.record(fast);
      }

      expect(stats.count, 5);
      expect(stats.totalCount, 8);
      expect(stats.min, 10.0);
      expect(stats.max, 50.0);
      expect(stats.p50, closeTo(30.0, 1e-9));
      expect(stats.p95, closeTo(48.0, 1e-9));
      expect(stats.latest, 50.0);
    });

    test('accepts zero and ignores negative or non-finite values', () {
      final stats = LatencyStats(capacity: 8)
        ..record(0)
        ..record(-1)
        ..record(double.nan)
        ..record(double.infinity)
        ..record(double.negativeInfinity)
        ..record(20);

      expect(stats.count, 2);
      expect(stats.totalCount, 2);
      expect(stats.min, 0.0);
      expect(stats.max, 20.0);
      expect(stats.p50, closeTo(10.0, 1e-9));
      expect(stats.p95, closeTo(19.0, 1e-9));
      expect(stats.latest, 20.0);
    });

    test('reset clears the window and allows reuse', () {
      final stats = LatencyStats(capacity: 4)
        ..record(100)
        ..record(200)
        ..record(300)
        ..record(400)
        ..record(500);

      stats.reset();

      expect(stats.isEmpty, isTrue);
      expect(stats.count, 0);
      expect(stats.totalCount, 0);
      expect(stats.p50, isNull);
      expect(stats.p95, isNull);
      expect(stats.latest, isNull);

      stats.record(12);
      expect(stats.count, 1);
      expect(stats.totalCount, 1);
      expect(stats.p50, 12.0);
      expect(stats.p95, 12.0);
      expect(stats.latest, 12.0);
    });

    test('LatencySnapshot value equality and hashCode hold', () {
      const a = LatencySnapshot(
        count: 10,
        p50: 15.0,
        p95: 42.0,
        min: 5.0,
        max: 50.0,
        latest: 20.0,
      );
      const b = LatencySnapshot(
        count: 10,
        p50: 15.0,
        p95: 42.0,
        min: 5.0,
        max: 50.0,
        latest: 20.0,
      );
      const c = LatencySnapshot(
        count: 10,
        p50: 16.0,
        p95: 42.0,
        min: 5.0,
        max: 50.0,
        latest: 20.0,
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });
  });
}
