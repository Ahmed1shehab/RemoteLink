import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:rl_core/rl_core.dart';

import '../../app/providers.dart';

/// Whether the debug-only latency overlay is enabled.
///
/// Always `false` in release and profile builds (`kDebugMode`). Exposed as a
/// provider so widget tests can verify that the overlay stays hidden in release
/// builds.
final latencyOverlayEnabledProvider = Provider<bool>((ref) => kDebugMode);

/// Immutable snapshot of phone-side watch and touchpad latency metrics.
@immutable
final class LatencyTelemetrySnapshot {
  const LatencyTelemetrySnapshot({
    this.watchBatchGap = LatencySnapshot.empty,
    this.watchQueueDepth = LatencySnapshot.empty,
    this.watchQueueSlices = 0,
    this.touchpadGap = LatencySnapshot.empty,
  });

  static const LatencyTelemetrySnapshot empty = LatencyTelemetrySnapshot();

  /// Rolling p50/p95 of watch batch arrival gaps, in milliseconds.
  final LatencySnapshot watchBatchGap;

  /// Rolling p50/p95 of buffered motion in `WatchMotionSmoother`, in
  /// milliseconds.
  final LatencySnapshot watchQueueDepth;

  /// Current number of motion slices queued in `WatchMotionSmoother`.
  final int watchQueueSlices;

  /// Rolling p50/p95 of phone touchpad pointer-move intervals, in milliseconds.
  final LatencySnapshot touchpadGap;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LatencyTelemetrySnapshot &&
          other.watchBatchGap == watchBatchGap &&
          other.watchQueueDepth == watchQueueDepth &&
          other.watchQueueSlices == watchQueueSlices &&
          other.touchpadGap == touchpadGap;

  @override
  int get hashCode => Object.hash(
        watchBatchGap,
        watchQueueDepth,
        watchQueueSlices,
        touchpadGap,
      );
}

/// Collects rolling watch and touchpad latency metrics for the debug overlay.
///
/// Recording is synchronous and allocation-free inside [LatencyStats]. UI
/// snapshots are throttled with a monotonic clock (no timers) so high-rate
/// pointer and smoother ticks never trigger per-frame widget rebuilds or leave
/// pending timers behind in tests.
final class LatencyTelemetryNotifier
    extends StateNotifier<LatencyTelemetrySnapshot> {
  LatencyTelemetryNotifier({
    required Clock clock,
    Duration minEmitInterval = const Duration(milliseconds: 200),
    int watchBatchCapacity = 64,
    int watchQueueCapacity = LatencyStats.defaultCapacity,
    int touchpadGapCapacity = LatencyStats.defaultCapacity,
  })  : _clock = clock,
        _minEmitInterval = minEmitInterval,
        watchBatchGap = LatencyStats(capacity: watchBatchCapacity),
        watchQueueDepth = LatencyStats(capacity: watchQueueCapacity),
        touchpadGap = LatencyStats(capacity: touchpadGapCapacity),
        super(LatencyTelemetrySnapshot.empty);

  final Clock _clock;
  final Duration _minEmitInterval;

  /// Rolling inter-batch arrival gaps from the watch (ms).
  final LatencyStats watchBatchGap;

  /// Rolling buffered queue depth in `WatchMotionSmoother` (ms).
  final LatencyStats watchQueueDepth;

  /// Rolling pointer-move intervals on the phone touchpad (ms).
  final LatencyStats touchpadGap;

  int _watchQueueSlices = 0;
  int? _lastEmitMicros;
  bool _dirty = false;

  /// Publishes after a watch batch arrives (already low-rate, ~5 Hz).
  void notifyWatchBatch({required int queueSlices}) {
    _watchQueueSlices = queueSlices;
    _dirty = true;
    _emitNow();
  }

  /// Notes a smoother payout tick and publishes if the throttle window elapsed.
  void notifyWatchTick({required int queueSlices}) {
    _watchQueueSlices = queueSlices;
    _dirty = true;
    _emitIfDue();
  }

  /// Records one touchpad move arrival gap (in ms) and publishes when due.
  void recordTouchpadGap(double millis) {
    touchpadGap.record(millis);
    _dirty = true;
    _emitIfDue();
  }

  /// Publishes any unemitted samples immediately (for example on gesture end).
  void flush({int? watchQueueSlices}) {
    if (watchQueueSlices != null && _watchQueueSlices != watchQueueSlices) {
      _watchQueueSlices = watchQueueSlices;
      _dirty = true;
    }
    if (!_dirty) return;
    _emitNow();
  }

  /// Clears all rolling windows and resets the snapshot.
  void reset() {
    watchBatchGap.reset();
    watchQueueDepth.reset();
    touchpadGap.reset();
    _watchQueueSlices = 0;
    _lastEmitMicros = null;
    _dirty = false;
    if (mounted) {
      state = LatencyTelemetrySnapshot.empty;
    }
  }

  void _emitIfDue() {
    final nowMicros = _clock.monotonicMicros();
    final last = _lastEmitMicros;
    if (last != null && nowMicros - last < _minEmitInterval.inMicroseconds) {
      return;
    }
    _emitNow(nowMicros);
  }

  void _emitNow([int? nowMicros]) {
    if (!mounted) return;
    _lastEmitMicros = nowMicros ?? _clock.monotonicMicros();
    _dirty = false;
    state = LatencyTelemetrySnapshot(
      watchBatchGap: watchBatchGap.snapshot,
      watchQueueDepth: watchQueueDepth.snapshot,
      watchQueueSlices: _watchQueueSlices,
      touchpadGap: touchpadGap.snapshot,
    );
  }
}

/// Rolling watch and touchpad latency metrics for the debug overlay.
final latencyTelemetryProvider =
    StateNotifierProvider<LatencyTelemetryNotifier, LatencyTelemetrySnapshot>(
  (ref) => LatencyTelemetryNotifier(clock: ref.watch(clockProvider)),
);
