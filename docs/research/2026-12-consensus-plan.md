# Improvement plan — unanimous consensus of four reviewers (2026-12-16)

Every item was approved by all four read-only reviewers (performance/watch, storage/retry, remotes architecture, product/design). Round-2 amended items (primed IDs) replace the originals of the same ID.

## Security / correctness (C)
S1. Windows command injection: replace `cmd /c start "" <phone string>` in desktop_service.dart:2760-2806 with ShellExecuteW wrapper in rl_native win32_ffi.dart. Test: `&` URL arrives as one arg, cmd never used.
S2. Fail-closed permissions: system.dart:563,575 `_ => true` -> false; 0x0A at readOnly -> canSendInput. Test: dispatcher_matrix_test rows.
S3. Launch only indexed apps: desktop app_index.dart (Win Get-StartApps + shell:AppsFolder; mac /Applications scan + `open -b`), refuse paths/args (args only admin), Windows activate-if-running.
S4. Fix Windows next/prev tab shortcut keymap.dart:243-250 -> Ctrl+PageDown/PageUp.

## Storage — "store nothing" (B)
B1. Delete picker temp copies (image_picker tmp, file_selector Inbox) when a transfer finishes/is removed (PickedFile.ownedCopy).
B2. Startup janitor (both apps): sweep `.remotelink-partials` empty/expired dirs, stray manifest tmp files, iOS tmp/image_picker_* and *-Inbox >1h; commit deletes empty transfer dir.
B3. Fix iPhone 500 MB receive cap: when free space unmeasurable, accept (as desktop does). mobile_transfer_store.dart:182-190.
B4. Legacy `<Documents>/RemoteLink` (pre-2c5bdb9 builds): measure, one-time card "Files from an older version: X GB — Save to Files / Delete". Never auto-delete.
B5. Storage settings: Keep received files (default OFF = store nothing), Resume window (Off/1h/24h default/7d), clipboard history off by default, hard cap 256 MB, Storage used breakdown, Clear now (confirm).
B6. Clipboard history byte cap 16 MiB (rl_core clipboard_history.dart).

## Smooth retry (B)
R1. Keep partials on network failures: sender sends FileAbortReason.timeout for network/ack-timeout (existing reason, no wire change); receiver deletes partials only for cancel/decline/hash mismatch/too large.
R2. Receiver auto-accepts a re-offer of a transfer it already accepted; update row in place (no jump, keep bytes).
R3. Sender shows resumed progress from acceptance token offset instead of 0.
R4. Auto-retry on reconnect: local status waitingForPeer, backoff 1/2/4/8/16 s, max 5; retry while disconnected no longer throws; localized error instead of raw "Bad state".
R5. Stable rows (ValueKey(transferId)) and progress updates throttled to ~10/s.
R6. (optional) Lighter receive I/O: keep file handle open, save manifest every 4 MB/1 s, trim on load.

## Remotes (C + D)
M1. Pure-Dart RemoteDefinition model + action compiler (key chord with `primary` modifier, shortcut, text, media, volume, mouse, scroll, launch, url{param}, sequence ≤8). JSON assets; tests that all assets parse, keys resolve, en+ar labels exist.
M2. Generic RemoteScreen + control widgets: D-pad (press on down, release on up, hold repeats), numpad grid, scroll wheel with phone-side momentum (FrictionSimulation, ≤120 Hz, isMomentum flag, horizontal toggle), text prompt. No ads on remote screens. Arrows/numpad/transport do not mirror in RTL.
M3. Remotes list (replaces Actions tab): search, Favourites (reorderable), Recent, categories Basics/System/Apps/AI; hide remotes not supported by the connected OS or not installed; lock glyph for premium -> paywall sheet; list/grid; reopen last remote.
M4. Pure-data remotes: Navigation, Numpad, Scroll wheel, Slideshow (per-app start keys, B/W blank, app laser + MouseMove; 0x0A codes stay reserved), Chrome, VLC (hotkeys after activate; no VLC HTTP API), Twitch (url + player keys), one AI-app template (Claude, Codex, Antigravity, any installed: prompt, Send, Newline, Stop, New, Paste). Shortcuts verified on real machines before ship.
M5. Start protocol: append-only 0x0808 appCatalogRequest / 0x0809 appCatalog (stable id hash, name, running flag), capability appCatalog=1<<21; phone must advertise launchApps (providers.dart:41-56 bug).
M6. Task Manager protocol: 0x080A processListRequest / 0x080B processList (no window titles) / 0x080C processTerminate (pid+start time), capability processControl=1<<22, tier extended, deny-list of system processes, graceful by default, force = admin + desktop countdown, rate limit 1/s, logged + desktop notification; poll only while visible.
M7. 0x080D systemActionResult so failures surface on the phone ("Show errors").
M8. Tier for launching: keep extended + inline "Request access" (recommended by C).
M9. Free vs premium (ADR 0007): free = navigation, numpad, scroll wheel, slideshow, Chrome; premium = Start, Task Manager, VLC, Twitch, AI apps, custom remotes. Phone-side gating only.

## Design (D, matches docs/design/DESIGN_DECISIONS.md)
D1. Design tokens file (spacing 4/8/12/16/20/24/32, radii 12/20/capsule, iOS type scale) + test banning other radius literals.
D2. One accent: remove #007ACC (touchpad, sensitivity tutorial, watch Theme.swift dotGlow; fix `pending` colour).
D3. Grouped-list primitives (AppGroupedSection/AppRow/AppFooter), no borders, inset separators; tests at text scale 1.0/3.0, LTR/RTL.
D4. Settings rebuilt as iOS inset-grouped, split into section files: Premium row, General, Touchpad & Keyboard, Connections, Clipboard, Storage, Apple Watch, Background (Android), Privacy & Security (ID/fingerprint), About (+Diagnostics).
D5. Four tabs: Touchpad, Keyboard, Remotes, Share (Send/Clipboard segmented). Media becomes a remote.
D6. Adaptive (Cupertino on iOS) switches, sliders, dialogs.
D7. One icon set (Phosphor or Lucide) through AppIcons; correct Mac/Windows glyphs.
D8. Devices screen as grouped list, swipe/context actions, status under nav title.
D9. Short copy rule (no string >120 chars) + card-less empty states.
D10. Accessibility pass: tab bar at large text, Arabic goldens for remotes, watch Dynamic Type.

## Performance / watch (A)
Finding: finger->cursor today ≈345 ms mean (≈108 ms wait for in-flight slot + ≈108 ms BT one-way + ≈130 ms from WatchMotionSmoother payout 1.2×interval in watch_bridge.dart:305,335,514). 10x is NOT achievable over WatchConnectivity; tuning ≈20–25%. Only a BLE watch->iPhone lane could plausibly reach 4–7x (unmeasured).
P1. Latency instrumentation first: pure-Dart LatencyStats (p50/p95) for watch batch gaps + smoother queue depth; WatchLink.swift RTT timing logged every 50 msgs; debug overlay.
P2. reconnectNow(): reset backoff in client.dart:376-383; call from watch `deliver` when disconnected (throttle 500 ms) and on AppLifecycleState.resumed. Kills multi-second first-gesture stall.
P3. "Responsive" watch pointer mode: payout factor 0.6, prediction cap 80 ms, setting Smooth/Responsive. ≈345->≈280 ms.
P4. Kind-4 watch payload with flags byte (ended bit + up to 2 button edges); keep decoding kinds 2/3. Gesture end settles ≈220 ms sooner.
P5. Spike (go/no-go, deleted after): fire-and-forget sendMessageData throughput; adopt only if ≥1.6× rate and no backlog.
P6. Spike (go/no-go): BLE fast lane watch(CBCentral)->iPhone(CBPeripheral, write-without-response), ChaChaPoly with key over WCSession; gate median ≤50 ms, p95 ≤90 ms with phone locked in pocket; WC stays fallback. Needs bluetooth-peripheral background mode.
P7. Lighten watch main thread: glow state in own ObservableObject throttled to 30 Hz; DragGesture.Value.time instead of Date().
P8. UDP lossy input channel (RL-103, "Fast Connection" setting), cumulative-total + seq so loss loses no motion; only helps under load.
P9. Offset-based TCP frame reader (framed_connection.dart:178-210 O(k²) copying).
P10. Measure before moving desktop input off UI isolate (low priority).

## ROUND 2 — amended items (all other items passed unanimously)
B3'. iOS free space: read real free space via a method channel (volumeAvailableCapacityForImportantUsageKey). Only if that channel itself fails, accept without a check; on an ENOSPC write error, delete that transfer's partials and fail with "Not enough space on this phone".
B5'. Storage settings as B5, but the 256 MB hard cap applies ONLY to retained data (kept files, partials past their resume window, clipboard history), never to an in-flight transfer; eviction is oldest-first.
M3'. Remotes list as M3, plus a "Computer actions" section showing the desktop's CommandCatalog entries (Quick Actions, RL-207), gated on Capabilities.commandRegistry exactly as the tab is today, run via the existing ActionsController.run. The Actions tab goes away only once this section exists.
M9'. Free = Media, Navigation, Numpad, Scroll wheel, Slideshow, Chrome, Computer actions. Premium = Start, Task Manager, VLC, Twitch, AI apps, custom remotes. Phone-side gating only. Recorded in ADR 0007 amending ADR 0006.
D9'. 120-char limit applies to screen titles, body text and empty-state text only; legal/disclosure (e.g. autoRenewDisclosure) and diagnostics strings are exempt via an explicit allowlist in the ARB length test. Empty states are card-less.
