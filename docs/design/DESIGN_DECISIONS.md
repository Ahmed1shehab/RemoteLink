# Design decisions — Stitch redesign, cleaned

Status: accepted 2026-12-16. Source mockups: `~/Downloads/stitch_remote_link_redesign/` (Stitch).
Judged against Apple's design principles (Designing Fluid Interfaces, HIG, iOS 26 Liquid Glass).
This file is what implementers follow. Where a Stitch mockup disagrees with this file, this file wins.

## Verdict per screen

| Mockup | Verdict | Fixes required |
|---|---|---|
| m2 Devices home | Adopt with fixes | Use an inset-grouped list (one card holding rows with hairline separators), not one floating card per device. "Scan code" becomes a toolbar icon button. Searching status becomes a small inline row, not a pill. |
| m2b/m2c/m2d empty, can't search, switch | Adopt | Empty states: one SF-style glyph, one sentence, one button. |
| m3–m6 pairing flow | Adopt | Six-digit code stays mono + tabular. |
| m7 Control hub shell | Adopt with fixes | Drop the "Connected" green pill in the header; the connection state is a small dot + device name in the nav title. Tab bar is the system floating (Liquid Glass) tab bar, max 4 tabs + "More". |
| m8 Touchpad | Adopt with fixes | Remove the "Pointer Sensitivity" banner card (it belongs in Settings). Remove dotted grid. Left/Mid/Right buttons become one segmented strip flush under the pad. Arrow cluster moves to the new Navigation remote. Touchpad fills the screen. |
| m9 Keyboard | Adopt | — |
| m10 Media | Adopt with fixes | Album art placeholder must never show alt text; fallback is a tinted glyph. Volume/Display sliders without card backgrounds. |
| m13 Actions | Adopt with fixes | Becomes the Remotes list (see below). |
| m15 Settings | Adopt with fixes | iOS grouped Settings style. Premium row is a normal first row, not a big card with a pill button. Add the Storage section below. |
| m16 Permissions, m17 Premium | Adopt | — |
| w1a/w1b/w1c Watch | Adopt with fixes | Remove the dotted grid and the centre "joystick" rings: the whole screen is the pad, the status dot + name is the only chrome. Crown scrolls. |
| d1–d10 Desktop | Adopt with fixes | Same rules: one accent, grouped lists, no per-row cards. |

## What "not clean" meant, and the rules that fix it

1. **One accent colour.** Periwinkle `#B6C8E6` (dark) / navy `#1B2438` (light) for interactive elements only. Status colours appear only as a small dot or glyph next to text, never as filled pills.
2. **No card-per-row.** Lists are inset-grouped (radius 26 container, rows 52–60 pt, hairline separators inset to the text). Cards only for genuinely separate objects (now-playing).
3. **No decorative texture.** No dotted grids, no dashed borders, no glows, no gradients.
4. **Type scale (SF Pro / system font, Dynamic Type):** Large Title 34/41 bold −0.4 tracking · Title 2 22/28 semibold · Headline 17/22 semibold · Body 17/22 · Subheadline 15/20 · Footnote 13/18 · Caption 12/16. Numbers (codes, IPs, sizes) use tabular figures. Never more than 3 sizes on one screen.
5. **Spacing grid of 4.** Screen margins 16 (20 on Pro Max). Section gap 32. Row padding 12 vertical / 16 horizontal.
6. **Icons.** SF Symbols on iOS/watch (`CupertinoIcons` / native), Material Symbols Rounded on Android/Windows. One weight per screen. App remotes use the real app icon from the computer when available, else a monochrome glyph.
7. **Materials.** Navigation bar and tab bar are translucent (blur, content scrolls under). Never translucent on translucent. Respect Reduce Transparency (solid fallback).
8. **Motion.** Critically damped springs (damping 1.0, response 0.35) for UI; slight bounce (0.8) only after a flick. Press feedback on touch-down (scale 0.97, 100 ms). Respect Reduce Motion: cross-fades instead of slides.
9. **Haptics.** Light impact on button press in remotes; selection tick on scroll-wheel detents; success/error notifications only on commit/failure. User can turn haptics off.
10. **Copy.** One short sentence per state. No marketing tone inside the app. Status reads "Connected", "Waiting", "Not found" — never paragraphs.
11. **RTL.** Mirror layout and directional arrows; media transport (play/next) and numpad do not mirror.
12. **Ads** never on touchpad, remotes in use, pairing, watch, or desktop.

## Remotes list (new; replaces "Actions")

Modelled on the reference competitor's list, cleaned:
- Large title "Remotes", search field in the nav bar, List / Grid toggle (Settings → Remotes Layout).
- Sections: **Favourites** (user pins), **Basic** (Navigation, Numpad, Scroll Wheel, Touchpad, Keyboard, Media), **Apps** (only apps detected as installed on the connected computer: Start, Task Manager, VLC, Chrome, Claude, Codex, Antigravity, …), **Web** (Twitch, YouTube).
- Row: icon 32 pt · name (Body) · one-line description (Subheadline, secondary) · chevron. Locked premium rows show a lock glyph instead of the chevron and open the paywall.
- Remotes not supported by the connected OS (e.g. Start on macOS) are hidden, not greyed.

## Settings additions

- **Storage** section: "Keep received files" (off = store nothing; files are handed to the share sheet / Files and deleted from the app), "Keep history" (off by default), "Delete after" (1 day / 7 days / 30 days), "Storage used" (live figure), "Clear now" (destructive, confirm).
- **Connection**: Keep Alive, Fast Connection (UDP input), Show connection errors.
- **Remotes**: Layout (List/Grid), Haptics, Orientation lock.
