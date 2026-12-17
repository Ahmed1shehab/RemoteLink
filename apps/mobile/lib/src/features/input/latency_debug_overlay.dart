import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rl_core/rl_core.dart';

import '../../app/l10n.dart';
import '../../app/tokens.dart';
import 'latency_metrics.dart';

/// Debug-only overlay displaying rolling watch and touchpad latency metrics.
///
/// Hidden in release and profile builds: both [enabled] and
/// [latencyOverlayEnabledProvider] default to [kDebugMode]. Hosts wrap this
/// widget in [IgnorePointer] and [ExcludeSemantics] so it never intercepts
/// pointer events or alters screen-reader announcements on the touchpad.
class LatencyDebugOverlay extends ConsumerWidget {
  const LatencyDebugOverlay({
    this.enabled = kDebugMode,
    super.key,
  });

  /// Defaults to [kDebugMode] so release builds render nothing.
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!enabled || !ref.watch(latencyOverlayEnabledProvider)) {
      return const SizedBox.shrink();
    }

    final snapshot = ref.watch(latencyTelemetryProvider);
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;

    final labelStyle = AppTypeScale.caption.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final valueStyle = AppTypeScale.caption.copyWith(
      color: scheme.onSurface,
      fontWeight: FontWeight.w600,
      fontFeatures: AppTypeScale.tabularFigures,
    );

    final watchGapValue = _formatPercentiles(snapshot.watchBatchGap, l10n);
    final queueValue = snapshot.watchQueueDepth.isEmpty
        ? l10n.latencyOverlayEmpty
        : l10n.latencyOverlayQueuePercentiles(
            _formatMillis(snapshot.watchQueueDepth.p50!),
            _formatMillis(snapshot.watchQueueDepth.p95!),
            snapshot.watchQueueSlices,
          );
    final touchpadGapValue = _formatPercentiles(snapshot.touchpadGap, l10n);

    return Align(
      alignment: AlignmentDirectional.bottomStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.92),
            borderRadius: AppRadii.controlBorder,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s12,
              vertical: AppSpacing.s8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _LatencyMetricRow(
                  label: l10n.latencyOverlayWatchGap,
                  value: watchGapValue,
                  labelStyle: labelStyle,
                  valueStyle: valueStyle,
                ),
                const SizedBox(height: AppSpacing.s4),
                _LatencyMetricRow(
                  label: l10n.latencyOverlaySmootherQueue,
                  value: queueValue,
                  labelStyle: labelStyle,
                  valueStyle: valueStyle,
                ),
                const SizedBox(height: AppSpacing.s4),
                _LatencyMetricRow(
                  label: l10n.latencyOverlayTouchpadGap,
                  value: touchpadGapValue,
                  labelStyle: labelStyle,
                  valueStyle: valueStyle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatPercentiles(
    LatencySnapshot snapshot,
    AppLocalizations l10n,
  ) {
    if (snapshot.isEmpty) return l10n.latencyOverlayEmpty;
    return l10n.latencyOverlayPercentiles(
      _formatMillis(snapshot.p50!),
      _formatMillis(snapshot.p95!),
    );
  }

  static String _formatMillis(double value) => value.toStringAsFixed(1);
}

class _LatencyMetricRow extends StatelessWidget {
  const _LatencyMetricRow({
    required this.label,
    required this.value,
    required this.labelStyle,
    required this.valueStyle,
  });

  final String label;
  final String value;
  final TextStyle labelStyle;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.s8,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          label,
          style: labelStyle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            value,
            style: valueStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
