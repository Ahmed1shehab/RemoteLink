import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remotelink_mobile/src/app/providers.dart';
import 'package:remotelink_mobile/src/features/input/latency_debug_overlay.dart';
import 'package:remotelink_mobile/src/features/input/latency_metrics.dart';
import 'package:remotelink_mobile/src/features/input/touchpad_screen.dart';
import 'package:rl_core/rl_core.dart';
import 'package:rl_crypto/rl_crypto.dart';
import 'package:rl_transport/rl_transport.dart';

import 'support/fakes.dart';
import 'support/l10n.dart';

void main() {
  group('LatencyTelemetryNotifier', () {
    test('throttles high-rate updates with clock and flushes on demand', () {
      final clock = FakeClock();
      final notifier = LatencyTelemetryNotifier(
        clock: clock,
        minEmitInterval: const Duration(milliseconds: 200),
      );
      addTearDown(notifier.dispose);

      // First sample publishes immediately.
      notifier.recordTouchpadGap(8.0);
      expect(notifier.state.touchpadGap.count, 1);
      expect(notifier.state.touchpadGap.p50, closeTo(8.0, 1e-9));

      // Samples inside the throttle window accumulate without rebuilding UI.
      clock.advance(const Duration(milliseconds: 50));
      notifier.recordTouchpadGap(16.0);
      expect(notifier.state.touchpadGap.count, 1);

      // Flush publishes accumulated samples immediately (no timers needed).
      notifier.flush();
      expect(notifier.state.touchpadGap.count, 2);
      expect(notifier.state.touchpadGap.p50, closeTo(12.0, 1e-9));
      expect(clock.pendingCount, 0);

      // Advancing past the throttle interval emits on the next sample.
      clock.advance(const Duration(milliseconds: 250));
      notifier.recordTouchpadGap(24.0);
      expect(notifier.state.touchpadGap.count, 3);
      expect(notifier.state.touchpadGap.p50, closeTo(16.0, 1e-9));

      notifier.reset();
      expect(notifier.state, equals(LatencyTelemetrySnapshot.empty));
    });
  });

  group('LatencyDebugOverlay', () {
    testWidgets('shows watch gap, smoother queue, and touchpad gap percentiles',
        (tester) async {
      final clock = FakeClock();
      final notifier = LatencyTelemetryNotifier(
        clock: clock,
        minEmitInterval: Duration.zero,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            latencyOverlayEnabledProvider.overrideWithValue(true),
            latencyTelemetryProvider.overrideWith((ref) => notifier),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: LatencyDebugOverlay(enabled: true),
            ),
          ),
        ),
      );

      expect(find.text('Watch gap'), findsOneWidget);
      expect(find.text('Smoother queue'), findsOneWidget);
      expect(find.text('Touchpad gap'), findsOneWidget);
      expect(find.text('—'), findsNWidgets(3));

      notifier.watchBatchGap
        ..record(180)
        ..record(200)
        ..record(220);
      notifier.watchQueueDepth
        ..record(100)
        ..record(140)
        ..record(180);
      notifier.notifyWatchBatch(queueSlices: 4);
      notifier
        ..recordTouchpadGap(8.0)
        ..recordTouchpadGap(16.0);
      notifier.flush();
      await tester.pump();

      expect(find.text('p50 200.0 · p95 218.0 ms'), findsOneWidget);
      expect(find.text('p50 140.0 · p95 176.0 ms (4)'), findsOneWidget);
      expect(find.text('p50 12.0 · p95 15.6 ms'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('is hidden when enabled is false (release builds)',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: LatencyDebugOverlay(enabled: false),
            ),
          ),
        ),
      );

      expect(find.text('Watch gap'), findsNothing);
      expect(find.text('Smoother queue'), findsNothing);
      expect(find.text('Touchpad gap'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'TouchpadSurfaceView hides overlay when latencyOverlayEnabledProvider is false',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            identityProvider.overrideWith(
              (ref) => DeviceIdentity.fromPrivateKey(Uint8List(32)),
            ),
            clientStateProvider.overrideWith(
              (ref) => Stream<ClientState>.value(ClientState.connected),
            ),
            latencyOverlayEnabledProvider.overrideWithValue(false),
          ],
          child: const MaterialApp(
            home: Scaffold(body: TouchpadSurfaceView()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Watch gap'), findsNothing);
      expect(find.text('Smoother queue'), findsNothing);
      expect(find.text('Touchpad gap'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders localized Arabic labels without overflowing in RTL',
        (tester) async {
      final clock = FakeClock();
      final notifier = LatencyTelemetryNotifier(
        clock: clock,
        minEmitInterval: Duration.zero,
      );
      notifier.watchBatchGap.record(210);
      notifier.notifyWatchBatch(queueSlices: 2);

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            latencyOverlayEnabledProvider.overrideWithValue(true),
            latencyTelemetryProvider.overrideWith((ref) => notifier),
          ],
          child: wrapWithMobileLocalization(
            locale: const Locale('ar'),
            child: const Scaffold(
              body: LatencyDebugOverlay(enabled: true),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('فاصل الساعة'), findsOneWidget);
      expect(find.text('طابور التنعيم'), findsOneWidget);
      expect(find.text('فاصل اللوحة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'overlay ignores pointer events and touchpad records move gaps without altering input',
        (tester) async {
      final hapticCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            hapticCalls.add(call);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      final clock = FakeClock();
      final notifier = LatencyTelemetryNotifier(
        clock: clock,
        minEmitInterval: Duration.zero,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            identityStoreProvider.overrideWith(
              (ref) async => InMemoryIdentityStore(),
            ),
            identityProvider.overrideWith(
              (ref) => DeviceIdentity.fromPrivateKey(Uint8List(32)),
            ),
            clientStateProvider.overrideWith(
              (ref) => Stream<ClientState>.value(ClientState.connected),
            ),
            latencyTelemetryProvider.overrideWith((ref) => notifier),
          ],
          child: const MaterialApp(
            home: Scaffold(body: TouchpadSurfaceView()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      // Drag directly over the painted overlay badge to verify IgnorePointer
      // lets the touchpad handle every event underneath.
      final overlayPoint = tester.getCenter(find.text('Watch gap'));
      final gesture = await tester.startGesture(overlayPoint, pointer: 1);
      await tester.pump();
      await gesture.moveBy(
        const Offset(20, 0),
        timeStamp: const Duration(milliseconds: 16),
      );
      await tester.pump();
      await gesture.moveBy(
        const Offset(20, 0),
        timeStamp: const Duration(milliseconds: 32),
      );
      await tester.pump();
      await gesture.up();
      await tester.pump();

      // The watermark hid on pointer-down over the overlay and touchpad move
      // gaps were recorded and rendered in the debug overlay.
      final watermark = tester.widget<AnimatedOpacity>(
        find.byType(AnimatedOpacity),
      );
      expect(watermark.opacity, 0);
      expect(notifier.state.touchpadGap.count, 1);
      expect(notifier.state.touchpadGap.p50, closeTo(16.0, 1e-9));
      expect(find.text('p50 16.0 · p95 16.0 ms'), findsOneWidget);

      // A tap directly over the overlay badge still triggers tap-to-click.
      await tester.tapAt(overlayPoint);
      await tester.pump();
      expect(hapticCalls, isNotEmpty);

      // Settle fade animation cleanly (no lingering timers from the overlay).
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('watch RTT logging guard', () {
    test(
        'WatchLink.swift logs sendMessageData RTT every 50 messages under DEBUG',
        () {
      final watchLink =
          File('ios/RemoteLinkWatch/WatchLink.swift').readAsStringSync();
      expect(watchLink, contains('ProcessInfo.processInfo.systemUptime'));
      expect(watchLink, contains('private static let rttLogInterval = 50'));
      expect(watchLink, contains('#if DEBUG'));
      expect(watchLink, contains('p50='));
      expect(watchLink, contains('p95='));

      final pbxproj =
          File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
      final watchDebugSection = RegExp(
        r'BFA2D6BF86C91C6099421060 /\* Debug \*/ = \{[\s\S]*?name = Debug;\s*\};',
      ).stringMatch(pbxproj);
      expect(watchDebugSection, isNotNull);
      expect(
        watchDebugSection,
        contains('SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;'),
      );

      final watchReleaseSection = RegExp(
        r'A5441B2B9DD9C1736B039F13 /\* Release \*/ = \{[\s\S]*?name = Release;\s*\};',
      ).stringMatch(pbxproj);
      expect(watchReleaseSection, isNotNull);
      expect(
        watchReleaseSection,
        isNot(contains('SWIFT_ACTIVE_COMPILATION_CONDITIONS')),
      );
    });
  });
}
