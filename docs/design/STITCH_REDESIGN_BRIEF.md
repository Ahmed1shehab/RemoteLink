# Remote Link — Redesign Brief for Google Stitch

How to use this file:

1. Paste **Part 1 (App description)** and **Part 2 (Design system prompt)** into Stitch first, so every screen shares one look.
2. Then paste the **Stitch prompt** for each screen in Part 3 (mobile), Part 4 (desktop) and Part 5 (Apple Watch), one at a time, in the same project.
3. Generate each screen in **dark** first, then ask Stitch for the **light** variant, and spot-check one in **Arabic (RTL)**.

Screen sharing is deliberately left out of this release. Do not design a screen-share button, viewer or banner.

---

## Part 1 — App description (paste first)

**Remote Link** turns your phone into a remote for your computer, over your own Wi-Fi. No cloud, no account, no IP addresses, and nothing leaves the room.

Install the desktop app on a Mac or Windows PC once. After that the phone finds the computer by itself, you confirm a six-digit code on both screens, and from then on it reconnects on its own. Where the network blocks discovery, the computer shows a QR code that the phone scans. Two phones can also send files and text to each other with no computer at all.

**What you can do from the phone**

- **Touchpad**: drag to move the pointer, tap to click, two fingers to scroll or right-click, hold to drag. Fine/Normal/Coarse arrow nudges for precise moves.
- **Keyboard**: type text straight to the computer, or use a full key layout with modifiers (⌘ ⌥ ⌃ ⇧ / Ctrl Alt Win) and one-tap shortcuts (Copy, Paste, Undo, Switch app, Task manager…).
- **Media**: play/pause, next/previous, volume, mute, screen brightness, and the track that is playing now.
- **Clipboard**: copy on either device and paste on the other, with a searchable, pinnable history.
- **Send**: send photos, videos, files and text to the computer or to another phone; track progress, speed and ETA.
- **Quick Actions**: run commands the computer's owner has set up (e.g. "Lock screen", "Open Spotify", "Start backup").
- **Apple Watch**: a trackpad on the wrist — drag to move, tap to click, Digital Crown to scroll.
- **Android extras**: copy in any app and it reaches the computer; share into Remote Link from any app; stays connected in the background.

**Trust and safety are the product.** Pairing compares a six-digit code on both screens. A paired device can still be held at the door until someone on the computer taps Allow. Each device gets a permission tier: View only → Control → Control + Launch apps → Administrator. Clipboard items a password manager marks confidential are never stored.

**Business model (mobile only).** Free with small banner ads and an occasional full-screen ad after a transfer. **Premium**: $0.99/month or $4.99 lifetime. It removes ads and unlocks the Watch trackpad, Android background clipboard and unlimited clipboard history. The desktop app has no ads and no account.

**Platforms**: iPhone, Android phone, Apple Watch, macOS, Windows. Languages: English and Arabic (full RTL).

**Audience**: people who sit away from their computer — on the couch driving a media PC, presenting from across a room, moving files from phone to laptop without cables or cloud, or controlling a desktop from bed. Not IT admins; normal people who want it to "just work" and feel safe.

**Personality**: calm, precise, trustworthy, quietly premium. Like a well-made hardware remote — not a hacker tool, not a toy.

---

## Part 2 — Design system prompt (paste second)

> Design system for "Remote Link", a phone-to-computer remote control app for iOS, Android, Apple Watch, macOS and Windows.
>
> **Mood**: calm, precise, trustworthy, premium hardware. Dark mode is the default; also produce a light mode.
>
> **Brand colour**: deep navy `#1B2438` with white `#FFFFFF`. Dark theme surfaces: near-black navy `#0B1020` background, `#121A2B` cards, `#1B2438` raised surfaces, primary accent soft periwinkle `#B6C8E6`. Light theme: white/`#F7F9FC` surfaces, navy `#1B2438` primary, `#4A5568` secondary text. Status colours: connected green, waiting amber, failed red, offline grey — always paired with an icon or label, never colour alone.
>
> **Shape and depth**: generous rounded corners (20–28 px cards, fully rounded pills), soft frosted-glass ("liquid glass") floating tab bar and sheets, very subtle shadows. No harsh borders, no neon, no purple gradients, no emoji icons.
>
> **Typography**: SF Pro on Apple, Roboto/Inter on Android and Windows. Clear hierarchy: large bold screen titles, medium section headers, comfortable body text. Must still look right at 150% text size.
>
> **Icons**: one consistent outlined icon set (SF Symbols style), 24 px, rounded strokes.
>
> **Motion**: short, physical springs; the touchpad must feel instant.
>
> **Layout rules**: 16–20 px screen padding, 8 px spacing grid, 44×44 px minimum touch targets, thumb-reachable primary actions at the bottom on mobile. Support right-to-left Arabic by mirroring the layout (arrows and play controls follow platform RTL rules).
>
> **Ads**: a small banner slot (320×50) sits above the bottom tab bar on free mobile screens; design it to look tidy and clearly separate from app controls. No ads on desktop or Watch.

---

## Part 3 — Mobile app screens (iPhone + Android)

Navigation map:

```
Splash → Devices (home)
  ├─ Scan code (QR) → Pair (six-digit check) → Waiting to be let in → Remember this connection?
  ├─ Settings → Paired devices → Permissions for a computer
  │            → Premium (paywall)
  └─ Tap a connected computer → Control hub
       Floating tab bar: Touchpad · Keyboard · Media · Clipboard · Send · Actions
       Top bar: computer name + connection status, Settings
Global sheets: Incoming connection request · Incoming files · Pairing request (when a phone pairs with this phone)
```

### M1. Splash

- **Purpose**: brand moment while the secure service starts (≤1 s).
- **Content**: centred app mark on navy, "Remote Link", small "Starting the service…" line only if slow.
- **Stitch prompt**:
  > Mobile splash screen for "Remote Link". Deep navy background, centred minimal logo mark (a phone and a computer linked by a single curved line), app name below in white, tiny progress hint "Starting the service…" near the bottom. Calm and premium.

### M2. Devices (home)

- **Purpose**: find and pick a computer (or another phone). The first screen people see every time.
- **Content**:
  - Top bar: title "Devices", Settings gear, "Scan code" button.
  - List of computers, each card shows: platform icon (Mac / Windows PC / phone), computer name, status line: "Connected · tap for the controls", "Paired · 192.168.1.20", "Paired · not seen right now", "Tap to pair", or "This computer removed your access".
  - Long-press / overflow menu on a card: Rename computer, Pair again, Disconnect, Forget.
  - "Reconnecting to MacBook Pro" banner with "Choose a different computer".
- **States to design**:
  1. **Searching**: "Looking for computers" with a gentle radar/pulse and the hint "Make sure Remote Link is running on your computer and both devices are on the same Wi-Fi network."
  2. **List with devices**: one connected (green), one paired but offline, one new "Tap to pair".
  3. **None found**: "No computers found", the explanation, buttons "Search again" and "Scan code".
  4. **Can't search** (iPhone local-network permission off or Wi-Fi blocks it): "This device can't search automatically" with "Scan code" as the main action.
  5. **Switch computers?** dialog: "This phone talks to one computer at a time…" with "Stay" / "Switch to Office PC".
- **Stitch prompt**:
  > Mobile home screen "Devices" for a phone-to-computer remote app, dark mode. Large title "Devices", a gear icon and a "Scan code" pill button at the top. A list of rounded device cards: "MacBook Pro" with an Apple laptop icon and a green "Connected · tap for the controls" status; "Office PC" with a Windows desktop icon and grey "Paired · not seen right now"; "Living-room Mac mini" with "Tap to pair · 192.168.1.42". Subtle animated radar pulse at the top indicating it is still searching the Wi-Fi. A 320×50 banner ad slot above the bottom safe area. Also show the empty state "No computers found" with an illustration, explanation text, and buttons "Search again" and "Scan code".

### M3. Scan code (QR scanner)

- **Purpose**: pair when discovery is blocked; the code carries the computer's real identity.
- **Content**: full-screen camera, rounded scan frame, title "Scan code to pair", instruction "On your computer, open Remote Link and click 'Pair a phone'.", torch toggle, close.
- **States**: scanning; "That code is not from Remote Link." warning; camera permission denied ("Remote Link cannot use the camera" + "Open settings"); no camera; camera failed to start.
- **Stitch prompt**:
  > Full-screen QR scanner for pairing a phone with a computer. Live camera background dimmed outside a large rounded square scan frame with animated corner brackets. Title "Scan code to pair", helper text "On your computer, open Remote Link and click 'Pair a phone'." Torch button and close button in frosted-glass circles. Also show the error state "Remote Link cannot use the camera" with an icon, explanation and an "Open settings" button.

### M4. Pair — check the six digits

- **Purpose**: the security moment. The user confirms the same six digits appear on the computer.
- **Content**: "Pair with MacBook Pro", step text "Connecting securely…" → "Checking the code…", then six large digits in two groups (e.g. **482 913**), "Check that your computer is showing these digits", warning "If the numbers are different, something is intercepting the connection…", buttons **"The numbers match"** (primary) and "Cancel".
- **Failure states**: "Could not establish a secure connection"; "This is not the computer on the code" (scanned identity mismatch) — serious, red, with "Try again".
- **Stitch prompt**:
  > Mobile pairing verification screen. Title "Pair with MacBook Pro". Huge, spaced six-digit security code "482 913" in a monospaced font on a rounded card, with a small laptop-and-phone illustration above. Instruction "Check that your computer is showing these digits." A small amber caution line: "If the numbers are different, something is intercepting the connection. Cancel and try again on a network you trust." Bottom: primary full-width button "The numbers match", secondary text button "Cancel". Feels serious and secure but friendly.

### M5. Waiting to be let in

- **Purpose**: the computer requires someone to tap Allow before a paired phone connects.
- **Content**: "Waiting to be let in", "MacBook Pro is asking whether to allow this connection.", "Go to it and tap Allow. Nothing is sent until someone does.", soft animated indicator, "Stop waiting".
- **Outcomes**: declined ("MacBook Pro did not allow the connection." + Try again), timed out, approved (brief success then into the Control hub).
- **Stitch prompt**:
  > Mobile waiting screen "Waiting to be let in". A calm animated illustration of a door or shield with a gentle pulsing ring. Text: "MacBook Pro is asking whether to allow this connection. Go to it and tap Allow. Nothing is sent until someone does." Bottom text button "Stop waiting". Dark navy, reassuring.

### M6. Remember this connection? (bottom sheet)

- **Content**: "Remember this connection?", "Remote Link can reconnect to MacBook Pro by itself next time — no code to scan, and nobody asked to allow it.", "Both devices have to agree, and either one can change its mind later.", buttons "Remember" / "Not now".
- **Stitch prompt**:
  > Frosted-glass bottom sheet asking "Remember this connection?" with a small link/chain icon, two short paragraphs of explanation, primary button "Remember" and secondary "Not now".

### M7. Control hub — shell

- **Purpose**: the main workspace once connected.
- **Content**: top bar with computer name and a status pill (Connected / Reconnecting / Waiting), small computer vitals on demand (battery %, CPU %, memory %, uptime), Settings. A **floating frosted-glass tab bar** at the bottom with six tabs: Touchpad, Keyboard, Media, Clipboard, Send, Actions. The bar can hide to give the touchpad more room ("Show the tabs again" handle). Banner ad sits just above the tab bar for free users.
- **Stitch prompt**:
  > Mobile app shell for a connected remote-control session. Top bar: "MacBook Pro" with a green "Connected" pill and a gear icon. A floating frosted-glass pill tab bar at the bottom with six icon+label tabs: Touchpad, Keyboard, Media, Clipboard, Send, Actions (Touchpad selected). A thin 320×50 ad banner floats just above the tab bar. Content area empty for now.

### M8. Touchpad tab

- **Content**: a large touch surface filling most of the screen with a faint watermark hint ("Drag to move · Tap to click / Two fingers to scroll or right-click / Hold to drag"). Below it: Left / Mid / Right click buttons, scroll up/down, and a collapsible **pointer controls** row: arrow pad with step size Fine / Normal / Coarse. One-time banner "Pointer Sensitivity — Tap for tutorial or adjust in Settings".
- **Stitch prompt**:
  > Mobile touchpad screen for controlling a computer's mouse. A large rounded dark surface covering most of the screen, with a faint dotted texture and centered watermark hints "Drag to move · Tap to click", "Two fingers to scroll or right-click", "Hold to drag". Below it a row of three wide click buttons "Left", "Mid", "Right" and two small scroll buttons. A collapsible strip with a four-way arrow pad and a segmented control "Fine / Normal / Coarse". A dismissible tip banner at top "Pointer Sensitivity — Tap for tutorial or adjust in Settings" with an "Adjust" button. Floating glass tab bar at the bottom with Touchpad selected.

### M9. Keyboard tab

- **Modes**: segmented "Text" / "Keys".
  - **Text**: a transcript area ("Tap here, then type."), what you type goes straight to the computer, "Sent to your computer" tick, Clear.
  - **Keys**: sections **Shortcuts** (Copy, Paste, Cut, Undo, Redo, Select all, Save, Find, Switch app, Close tab, Refresh, Task manager), **Modifiers** (⌘ Command, ⌥ Option, ⌃ Control, ⇧ Shift — tap to hold, double-tap to lock), **Keys** (Esc, Tab, arrows, Home/End, Page up/down, Delete, Return, F-keys).
- Labels adapt to the computer: ⌘/⌥ for Mac, Ctrl/Alt/Win for Windows.
- **Stitch prompt**:
  > Mobile remote keyboard screen with a segmented control "Text | Keys". Show the "Keys" mode: a grid of rounded shortcut chips with icons (Copy, Paste, Cut, Undo, Redo, Select all, Save, Find, Switch app, Close tab, Refresh, Task manager), a row of modifier keys (⌘ Command, ⌥ Option, ⌃ Control, ⇧ Shift) where Command is shown "locked on" with an accent outline and a lock dot, and a compact block of navigation keys (Esc, Tab, arrow keys, Home, End, Page up, Page down, Delete, Return). Floating glass tab bar with Keyboard selected.

### M10. Media tab

- **Content**: now playing card (artwork, title, artist, app), previous / play-pause / next, volume slider with mute, display brightness slider.
- **States**: "Nothing playing — Play something and it will appear here. Controls work with any app, including browsers."; "Track details are unavailable on this computer" (Windows: controls still work); "Media control isn't available" (computer didn't offer it).
- **Stitch prompt**:
  > Mobile media remote screen. A large rounded now-playing card with album artwork, song title, artist and source app ("Spotify on MacBook Pro"). Big circular play/pause button flanked by previous and next. Below: a volume slider with a mute toggle and percentage, and a "Display" brightness slider with a sun icon. Dark, premium, music-app quality. Also show the empty state "Nothing playing" with a soft illustration.

### M11. Clipboard tab

- **Content**: "Clipboard sync" card with status ("Connected and active" / "Sync is paused"), the latest item with origin ("From MacBook Pro" / "From this phone") and two buttons **Send** (phone → computer) and **Get** (computer → phone). **History** list: tap to copy again, swipe to remove, pin/unpin (pin limit). Free users keep 5 items with an "Unlock unlimited clipboard history with Premium" row; a lock badge.
- **Android**: a row "Copy in any app, paste on your computer" with On/Off (Premium).
- **Empty**: "Nothing copied yet — Recent items appear here. Anything your password manager marks confidential is never recorded."
- **Stitch prompt**:
  > Mobile clipboard sync screen. Top card "Clipboard sync" with a green "Connected and active" dot, showing the latest copied text snippet in a quote-style block with a label "From MacBook Pro", and two buttons "Send" (arrow up) and "Get" (arrow down). Below a "History" section: a list of past clipboard items (text snippets, a URL with favicon, a short code snippet) with relative times, one pinned item at top with a pin icon. After five items, a soft locked row "Unlock unlimited clipboard history with Premium" with a small PREMIUM badge. Floating glass tab bar with Clipboard selected.

### M12. Send tab (and Transfers)

- **Content**: target selector "to MacBook Pro" (or "to Pixel 8, of 2" when several devices are reachable), two big pickers **Media** and **Files**, a selection list with thumbnails/sizes ("3 items · 24.6 MB") and remove buttons, a primary **Send** button. Below: **Transfers** list — each row: file name + thumbnail, direction ("To MacBook Pro" / "From Office PC"), progress bar, speed, "ETA 0:12", status chip (Waiting for you, Awaiting response, Offered, Transferring, Completed, Declined, Cancelled, Failed) and actions (Open, Share, Retry, Delete).
- **Empty**: "Nowhere to send yet — Connect to a computer, or open Remote Link on another phone on the same Wi-Fi and it will appear here." / "No transfers yet".
- **Stitch prompt**:
  > Mobile "Send" screen for sending files from a phone to a computer over Wi-Fi. Header "Send" with a device selector pill "to MacBook Pro". Two large rounded picker tiles side by side: "Media" (photo icon) and "Files" (folder icon). A selection list of three items with thumbnails, names and sizes, summary "3 items · 24.6 MB", and a full-width primary "Send" button. Below, a "Transfers" section: one row mid-transfer with a progress bar, "18.4 MB/s · ETA 0:12"; one completed row with a green check and "Open" and "Share" actions; one failed row with "Connection lost" and a "Retry" button. Floating glass tab bar with Send selected.

### M13. Actions tab

- **Content**: grid or list of Quick Actions published by the computer (icon, name, short description), tap to run, "Action started." toast. Refusals: "This action is disabled on the computer", "This action requires more permissions".
- **Empty**: "Add and enable Quick Actions in Settings on your computer."
- **Stitch prompt**:
  > Mobile "Actions" screen: a 2-column grid of large rounded action tiles a computer owner configured, each with an icon and label — "Lock screen", "Sleep display", "Open Spotify", "Start backup", "Mute mic", "Open VS Code". One tile shows a brief running spinner, one is dimmed with a lock icon labelled "Needs more permissions". Toast at the bottom "Action started." Floating glass tab bar with Actions selected.

### M14. Incoming sheets (global, appear over any screen)

1. **Incoming files**: "Office PC wants to send you 3 files (24.6 MB)", first file names "and 1 more", note about where photos/files go, buttons Accept / Decline.
2. **A device wants to connect** (when another phone pairs with this phone): six digits + "Codes match" / Decline.
3. **Allow this device to connect?** (paired device, ask-first is on): Allow / Decline, "You will not be asked about it again until Remote Link restarts."
- **Stitch prompt**:
  > Three frosted-glass bottom sheets for a mobile app. (1) "Incoming files": "Office PC wants to send you 3 files (24.6 MB)" with a short file list with type icons and "and 1 more", helper text, buttons "Accept" and "Decline". (2) "A device wants to connect" showing a large six-digit code "205 771" and buttons "Codes match" and "Decline". (3) "Allow this device to connect?" with device name "Sara's iPhone", short explanation, buttons "Allow" and "Decline".

### M15. Settings

- **Sections (in order)**:
  - **Premium** card at top (Upgrade to Premium / "Premium Active").
  - **This phone**: device name (Rename), device ID, public-key fingerprint.
  - **Appearance**: Theme — Follow the phone's setting / Always light / Always dark.
  - **Touchpad**: Pointer sensitivity slider (0.5×–3.5×), pointer acceleration, scroll speed, natural scrolling, tap to click, haptic feedback.
  - **Receiving**: "Let nearby devices send to this phone" ("Visible on this Wi-Fi as 'Ahmed's iPhone'").
  - **Connections**: "Ask before a paired device connects".
  - **Paired devices** → list.
  - **Clipboard**: Sync from computer, Sync to computer, Keep history on this phone (encrypted).
  - **Background** (Android): Stay connected in the background; Copy in any app (Premium); "Remote Link keeps stopping?" battery guidance.
  - **Apple Watch** (iPhone): status — Ready on your wrist / Not installed / Out of range / No watch paired (Premium lock).
  - **Diagnostics**: connection state, round-trip time, discovery route, Export logs.
  - **About**: version, open-source licences.
- **Stitch prompt**:
  > Mobile settings screen for a remote-control app, grouped inset rounded sections. At the top a premium upsell card with navy gradient "Remote Link Premium — Ad-free experience and premium features" and an "Upgrade" button. Sections: "This phone" (Device name, Device ID, Public-key fingerprint), "Appearance" (Theme: System / Light / Dark segmented), "Touchpad" (Pointer sensitivity slider showing 1.5×, Scroll speed slider, toggles Natural scrolling, Tap to click, Haptic feedback), "Receiving" (toggle "Let nearby devices send to this phone", subtitle "Visible on this Wi-Fi as 'Ahmed's iPhone'"), "Connections" (toggle "Ask before a paired device connects"), "Paired devices" row with count, "Clipboard" toggles, "Apple Watch" row with status "Ready on your wrist" and a small PREMIUM badge, "Diagnostics", "About". Clean iOS-style list design in dark mode.

### M16. Paired devices & permissions

- **Paired devices list**: each computer with platform icon, name, "Last seen: 192.168.1.20", a toggle-like icon for "connects without being asked" vs "ask first", and Rename / Forget.
- **Permissions for MacBook Pro**: current tier card (View only / Standard / Extended / Admin with plain-language "What Standard allows"), "Request higher tier" picker, optional reason field ("e.g. Need to transfer files"), "Request elevation" button.
- **Stitch prompt**:
  > Mobile screen "Permissions · MacBook Pro". A card showing the current permission tier "Standard" with a shield icon and a description "Allows sending keyboard and mouse input, synchronizing clipboard, controlling media and transferring files." Below, a vertical stepper of four tiers — View only, Standard (current), Extended, Admin — each with an icon and one-line description; "Extended" selected as the request. A text field "Reason (optional)" with placeholder "e.g. Need to run my backup action", and a primary button "Request elevation".

### M17. Premium (paywall) and Premium active

- **Paywall content**: hero ("Remote Link Premium"), feature list — Ad-free, Apple Watch trackpad, Background clipboard, Unlimited clipboard history — two plan cards: **Monthly $0.99 / month** (auto-renewing) and **Lifetime $4.99 one-time** with a "Best Value" badge (pre-selected), "Continue" button, "Restore Purchases", auto-renew disclosure small print. Must pass App Store / Play review: price and terms clearly visible, close button obvious.
- **Premium active**: "You're a Premium Member — All premium features and ad-free access are unlocked. Thank you for supporting Remote Link!"
- **Stitch prompt**:
  > Mobile paywall for "Remote Link Premium". Close button top-left. Hero illustration of a phone, a laptop and an Apple Watch linked together, title "Remote Link Premium", subtitle "Ad-free experience and premium features". Checklist of four features with icons: "Ad-free", "Apple Watch trackpad", "Background clipboard", "Unlimited clipboard history". Two selectable plan cards: "Monthly — $0.99 / month · Auto-renewing subscription" and "Lifetime — $4.99 one-time · Pay once, keep forever" with a "Best Value" ribbon and selected state. Full-width "Continue" button, a "Restore Purchases" text link, and small legal text about auto-renewal. Premium but honest — no fake urgency or countdown timers.

---

## Part 4 — Desktop app screens (macOS + Windows)

One window with a **left sidebar**, plus a **menu-bar (Mac) / tray (Windows) icon**. Closing the window keeps the service running. The desktop app is the "trusted host": it approves people, so its dialogs must be extremely clear.

Navigation map:

```
Sidebar: Overview · Devices · Send · Activity (transfers) · Clipboard
Sidebar footer: service status (Running / Stopped · Discoverable on this network), Diagnostics, Settings
Dialogs: Pair a phone (QR) · Pairing request · Incoming connection · Remember device · Incoming transfer · Permission request
Menu bar / tray menu: status, Open Remote Link, Allow new devices to pair, Quit
```

### D1. Overview (home)

- **Content**: title "Workspace — Manage connections, permissions, and transfers from one place." Three stat tiles: Connected (2 connected), Transfers (5 recent), Clipboard Sync (Active/Paused). Recent activity. Service card "Discoverable on this network · Mac Studio · port 47820". Warning banner on Mac when Accessibility is off: "Input simulation blocked — Accessibility permissions are required on macOS to simulate mouse and keyboard input." + "Open System Settings".
- **Stitch prompt**:
  > Desktop app window (macOS style, 1200×780) for "Remote Link". Left sidebar with app logo and nav items: Overview (selected), Devices, Send, Activity, Clipboard; sidebar footer shows a green dot "Running · Discoverable on this network", a Diagnostics icon and a Settings gear. Main area: heading "Workspace" with subtitle "Manage connections, permissions, and transfers from one place." Three rounded stat tiles: "Connected — 2", "Transfers — 5 recent", "Clipboard Sync — Active". An amber warning banner "Input simulation blocked — Accessibility permissions are required on macOS to simulate mouse and keyboard input." with button "Open System Settings". A "Recent activity" list below. Dark navy theme, calm and premium. Show a Windows 11 variant too.

### D2. Devices

- **Content**: "Devices — Phones and tablets that can reach this computer", primary button **Pair a phone**. Device rows: phone icon, name, tier chip (View-only / Interactive / Elevated), "192.168.1.31 · 12 ms · 4/4" signal, "Remember this device" toggle, Disconnect. Pending row "Awaiting pairing confirmation".
- **Empty**: "No devices connected — Tap 'Pair a phone' to connect your phone or tablet."
- **Stitch prompt**:
  > Desktop "Devices" page in the Remote Link window. Heading "Devices", subtitle "Phones and tablets that can reach this computer", primary button "Pair a phone" at top right. A list of device cards: "Ahmed's iPhone" with an "Interactive" tier chip, signal bars and "192.168.1.31 · 12 ms", a "Remember this device" toggle on, and a "Disconnect" button; "Pixel 8" with "View-only" chip; a third row in a pending state "Awaiting pairing confirmation" with a spinner. Sidebar with Devices selected.

### D3. Pair a phone (dialog)

- **Content**: "Pair a phone", large QR code, "Open Remote Link on your phone and tap 'Scan code'.", the address with "Copy address", note "This computer has more than one address. If the phone cannot reach it, try another." (address switcher).
- **Stitch prompt**:
  > Desktop modal dialog "Pair a phone". A large crisp QR code on a white rounded tile in the centre, with the Remote Link mark in the middle of the QR. Instruction "Open Remote Link on your phone and tap 'Scan code'." Below, an "Address" field showing "192.168.1.20:47820" with a "Copy address" button and a small dropdown to pick another network address. "Done" button.

### D4. Security dialogs (most important on desktop)

1. **Device pairing request**: "'Ahmed's iPhone' wants to pair with this computer. Verify that the security code matches:" big six digits, Decline / Codes match.
2. **Incoming connection**: "'Ahmed's iPhone' is asking to connect. Allow this connection?" Decline / Allow.
3. **Remember device**: "Always allow" / "This session only" / "Don't allow".
4. **Incoming file transfer**: file list with sizes, "Total size: 24.6 MB", "First transfer from this device. Files will be saved in: ~/Downloads", Decline / Accept.
5. **Permission elevation request**: "'Ahmed's iPhone' is requesting Control + Launch Apps access to this computer.", "What this allows:", "Message from device:", duration choice "Temporary · 30 minutes" / "Permanent", countdown "Automatically denied in 25 seconds", Deny / Approve. Admin variant adds a red warning: "Admin access allows restarting or shutting down your machine and discarding unsaved work."
- **Stitch prompt**:
  > A set of desktop security dialogs for a remote-control app, consistent style, centred modals with a shield icon. (1) "Device Pairing Request": "'Ahmed's iPhone' wants to pair with this computer. Verify that the security code matches:" with a huge spaced code "482 913", buttons "Decline" and "Codes match". (2) "Incoming File Transfer" listing three files with icons and sizes, "Total size: 24.6 MB", a note "First transfer from this device. Files will be saved in: ~/Downloads", buttons "Decline" and "Accept". (3) "Permission elevation request": "'Ahmed's iPhone' is requesting Administrator (Full Access) to this computer", a "What this allows" list, a quoted "Message from device", a segmented choice "Temporary · 30 minutes / Permanent", a red warning box "Admin access allows restarting or shutting down your machine and discarding unsaved work.", a countdown "Automatically denied in 25 seconds", buttons "Deny" and "Approve".

### D5. Send

- **Content**: "Send to device — Share files, links, or notes with a connected phone", "Send to" device dropdown, tabs **File / Drag & Drop** and **Text / URL**. Big drop zone "Drag and drop files here to send" + "Choose files"; selected file chips; text area "Enter text to send directly to the phone…", optional file name "snippet.txt"; Send File / Send Text.
- **Stitch prompt**:
  > Desktop "Send to device" page. Heading and subtitle "Share files, links, or notes with a connected phone". A "Send to" dropdown showing "Ahmed's iPhone". Segmented tabs "File / Drag & Drop" and "Text / URL". A large dashed rounded drop zone with an upload icon, text "Drag and drop files here to send" and a "Choose files" button; below it two selected file chips with remove buttons and a primary "Send File" button. Sidebar with Send selected.

### D6. Activity (transfers)

- **Content**: "Transfers — Files sent and received with connected devices", list with direction, peer, file count, progress, speed "18.4 MB/s", ETA, status; actions Open, Show in Finder/folder, Remove; header actions "Open folder", "Clear history".
- **Stitch prompt**:
  > Desktop "Activity" page showing file transfers in a clean table-like list: columns for file (icon + name), device ("To Ahmed's iPhone" / "From Pixel 8"), progress bar with "18.4 MB/s · ETA 0:12", status chip (Transferring, Completed, Declined, Failed) and row actions (Open, Show in Finder, Remove). Header buttons "Open folder" and "Clear history".

### D7. Clipboard history

- **Content**: "Clipboard history — Quickly reuse recent content from this computer", persistence note ("Kept on this computer, encrypted…" or "Kept in memory only…"), items with relative time ("Just now", "5 min ago"), Copy, Pin/Unpin, Remove, Clear all.
- **Stitch prompt**:
  > Desktop "Clipboard history" page. Subtitle "Quickly reuse recent content from this computer". A small lock note "Kept on this computer, encrypted. Content marked confidential by a password manager is never recorded." A list of clipboard cards (text, URL, code snippet) with relative timestamps, pin, copy and remove icons; two pinned at the top. "Clear all" button at top right.

### D8. Settings

- **Sections**: **Startup** (Start when I log in — starts hidden), **Connections** (Ask before a paired device connects; Allow new devices to pair), **Closing the window** (keeps the service running; reachable from the menu bar / notification area), **Saving received files** (folder path, Use Downloads, Change…), **This computer** (name + Rename — "this is what your phone shows in its list"), **Quick Actions** (list of commands with name, icon, required tier, enabled toggle, Add / Edit — command editor dialog), **Support** (Diagnostics), version.
- **Stitch prompt**:
  > Desktop settings page with grouped rounded sections: "Startup" (toggle "Start when I log in" with explanation), "Connections" (toggle "Ask before a paired device connects"), "Closing the window" (info row "Closing this window keeps the service running"), "Saving received files" (folder path "~/Downloads/Remote Link" with "Use Downloads" and "Change…" buttons), "This computer" (Name "Mac Studio" with "Rename"), "Quick Actions" (a list of configured commands — "Lock screen", "Start backup", "Open Spotify" — each with an icon, a tier chip and an enable toggle, plus "Add action"), "Support" (Diagnostics row). Version at the bottom.

### D9. Diagnostics

- **Content**: System health; Service & Network (status, device name, port, device ID, LAN addresses); Discovery beacon (advertising, interfaces, last error); Command dispatcher counters (Applied / Denied / Unsupported); Backend availability (input, clipboard, media — Available/Unavailable + reason); Connected devices; System logs with level filter, "Copy logs", "Copy All".
- **Stitch prompt**:
  > Desktop diagnostics page for a network app. Grid of compact cards: "Service & Network" (Running, Port 47820, device ID, LAN addresses), "Discovery Beacon" (Advertising: Active, interfaces en0), "Command Dispatcher" (Applied 1,204 · Denied 3 · Unsupported 0), "Backend Availability" (Input ✓, Clipboard ✓, Media ✓). Below, a monospaced live log viewer with a level filter dropdown "All Levels", "Showing 120 of 840", and buttons "Copy Logs" and "Copy All". Technical but tidy.

### D10. Menu bar / tray menu and first-run states

- **Menu**: status line ("1 device connected"), "Open Remote Link", "Allow new devices to pair" toggle, "Quit Remote Link".
- **Already running**: "Remote Link is already running — Your phone can already reach this computer. Open the copy that is running from its icon in the menu bar at the top of the screen." + "Close this window".
- **Could not start**: error + Retry.
- **Stitch prompt**:
  > macOS menu bar dropdown for "Remote Link": status line "1 device connected" with a green dot, items "Open Remote Link", a checkmark toggle "Allow new devices to pair", separator, "Quit Remote Link". Also a small centred window "Remote Link is already running" with an explanation and a "Close this window" button. Show the matching Windows 11 tray menu.

---

## Part 5 — Apple Watch

### W1. Wrist trackpad

- **Content**: almost the whole screen is a dot-field trackpad. Drag to move, tap to click, Digital Crown to scroll. Small connection state at top ("MacBook Pro" / "Open Remote Link on your iPhone"). Premium-only — non-premium shows a lock card "Apple Watch trackpad requires Remote Link Premium".
- **Stitch prompt**:
  > Apple Watch app screen (45 mm) for a wrist trackpad. Black background with a subtle grid of small dots that glow where the finger touches. Tiny label at top "MacBook Pro" with a green dot, and a Digital Crown hint icon on the right edge "scroll". Also show a locked state card "Apple Watch trackpad requires Remote Link Premium" and a disconnected state "Open Remote Link on your iPhone".

---

## Part 6 — Hard constraints for the redesign

- **Keep every state** listed above. Empty, error and waiting states are where trust is won.
- **Security moments stand out**: six-digit codes huge and monospaced; Allow/Decline never ambiguous; destructive and Admin actions red with plain warnings.
- **Never rely on colour alone** for status (colour-blind users, outdoor glare).
- **Arabic RTL**: every screen must mirror cleanly; numbers (codes, sizes, IPs) stay left-to-right.
- **Text size**: layouts must survive 150% text without clipping (the tab bar grows).
- **Touchpad is sacred**: nothing should intrude on it — the tab bar hides, ads never overlay it.
- **Ads**: banner only above the tab bar and at the bottom of lists; never on pairing, security, paywall or Watch screens.
- **Store rules**: paywall shows exact price, renewal terms, Restore Purchases and an obvious close.
- **Out of scope**: screen sharing / screen viewer, presentation mode, gamepad, Linux.
