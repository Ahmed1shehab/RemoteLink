import 'dart:typed_data';

import 'package:meta/meta.dart';

/// Immutable point-in-time summary of a [LatencyStats] rolling window.
@immutable
final class LatencySnapshot {
  const LatencySnapshot({
    required this.count,
    this.p50,
    this.p95,
    this.min,
    this.max,
    this.latest,
  });

  /// Snapshot with no samples recorded.
  static const LatencySnapshot empty = LatencySnapshot(count: 0);

  /// Number of samples currently inside the rolling window.
  final int count;

  /// 50th percentile (median), or `null` when [isEmpty].
  final double? p50;

  /// 95th percentile, or `null` when [isEmpty].
  final double? p95;

  /// Smallest sample in the window, or `null` when [isEmpty].
  final double? min;

  /// Largest sample in the window, or `null` when [isEmpty].
  final double? max;

  /// Most recently recorded sample, or `null` when [isEmpty].
  final double? latest;

  bool get isEmpty => count == 0;
  bool get isNotEmpty => count > 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LatencySnapshot &&
          other.count == count &&
          other.p50 == p50 &&
          other.p95 == p95 &&
          other.min == min &&
          other.max == max &&
          other.latest == latest;

  @override
  int get hashCode => Object.hash(count, p50, p95, min, max, latest);

  @override
  String toString() => isEmpty
      ? 'LatencySnapshot.empty'
      : 'LatencySnapshot(count: $count, '
          'p50: ${p50?.toStringAsFixed(1)}, '
          'p95: ${p95?.toStringAsFixed(1)}, '
          'min: ${min?.toStringAsFixed(1)}, '
          'max: ${max?.toStringAsFixed(1)}, '
          'latest: ${latest?.toStringAsFixed(1)})';
}

/// Rolling fixed-window percentile tracker for latency and queue-depth samples.
///
/// Backed by a pre-allocated ring buffer so [record] performs zero heap
/// allocations on hot input paths. Percentiles use exact linear interpolation
/// between closest ranks (matching `tool/latency_harness`).
final class LatencyStats {
  LatencyStats({this.capacity = defaultCapacity})
      : _buffer = Float64List(_requirePositiveCapacity(capacity));

  /// Default rolling window size.
  static const int defaultCapacity = 128;

  /// Maximum number of recent samples retained in the rolling window.
  final int capacity;

  final Float64List _buffer;
  int _writeIndex = 0;
  int _count = 0;
  int _totalCount = 0;
  double? _latest;

  static int _requirePositiveCapacity(int capacity) {
    if (capacity <= 0) {
      throw ArgumentError.value(
        capacity,
        'capacity',
        'Capacity must be positive',
      );
    }
    return capacity;
  }

  /// Number of samples currently inside the rolling window (`0..capacity`).
  int get count => _count;

  /// Total valid samples recorded since creation or the last [reset].
  int get totalCount => _totalCount;

  bool get isEmpty => _count == 0;
  bool get isNotEmpty => _count > 0;

  /// Most recently recorded valid sample, or `null` when empty.
  double? get latest => _latest;

  /// 50th percentile (median) of the current window, or `null` when empty.
  double? get p50 => percentile(50);

  /// 95th percentile of the current window, or `null` when empty.
  double? get p95 => percentile(95);

  /// Minimum sample in the current window, or `null` when empty.
  double? get min {
    if (_count == 0) return null;
    var best = _buffer[0];
    for (var i = 1; i < _count; i++) {
      final value = _buffer[i];
      if (value < best) best = value;
    }
    return best;
  }

  /// Maximum sample in the current window, or `null` when empty.
  double? get max {
    if (_count == 0) return null;
    var best = _buffer[0];
    for (var i = 1; i < _count; i++) {
      final value = _buffer[i];
      if (value > best) best = value;
    }
    return best;
  }

  /// Records one non-negative finite sample into the rolling window.
  ///
  /// Non-finite (`NaN`, infinity) and negative values are ignored so a clock
  /// glitch cannot poison the percentile window.
  void record(double sample) {
    if (!sample.isFinite || sample < 0) return;
    _buffer[_writeIndex] = sample;
    _writeIndex = (_writeIndex + 1) % capacity;
    if (_count < capacity) _count++;
    _totalCount++;
    _latest = sample;
  }

  /// Computes the [p]-th percentile (`0.0..100.0`) over the current window
  /// using linear interpolation between closest ranks, or `null` when empty.
  ///
  /// Throws [ArgumentError] if [p] is non-finite or outside `[0.0, 100.0]`.
  double? percentile(double p) {
    if (!p.isFinite || p < 0 || p > 100) {
      throw ArgumentError.value(
        p,
        'p',
        'Percentile rank must be in range [0.0, 100.0]',
      );
    }
    if (_count == 0) return null;
    if (_count == 1) return _buffer[0];
    final sorted = _sortedSamples();
    return _percentileOfSorted(sorted, p);
  }

  /// Computes an immutable [LatencySnapshot] from a single sort of the window.
  LatencySnapshot get snapshot {
    if (_count == 0) return LatencySnapshot.empty;
    if (_count == 1) {
      final value = _buffer[0];
      return LatencySnapshot(
        count: 1,
        p50: value,
        p95: value,
        min: value,
        max: value,
        latest: _latest,
      );
    }
    final sorted = _sortedSamples();
    return LatencySnapshot(
      count: _count,
      p50: _percentileOfSorted(sorted, 50),
      p95: _percentileOfSorted(sorted, 95),
      min: sorted.first,
      max: sorted.last,
      latest: _latest,
    );
  }

  /// Discards all recorded samples.
  void reset() {
    _writeIndex = 0;
    _count = 0;
    _totalCount = 0;
    _latest = null;
  }

  List<double> _sortedSamples() {
    final copy = List<double>.generate(
      _count,
      (index) => _buffer[index],
      growable: false,
    )..sort();
    return copy;
  }

  static double _percentileOfSorted(List<double> sorted, double p) {
    final length = sorted.length;
    if (length == 1) return sorted.first;
    final rank = (p / 100.0) * (length - 1);
    final lowerIndex = rank.floor();
    final fraction = rank - lowerIndex;
    if (lowerIndex >= length - 1) return sorted.last;
    final lower = sorted[lowerIndex];
    final upper = sorted[lowerIndex + 1];
    return lower + fraction * (upper - lower);
  }
}
