# CursorRing

A small native macOS launcher: draw a circle with your pointer, and your favorite apps appear around it. Click the app you want, or press Escape to dismiss the ring.

This showcase is a standalone source edition of the launcher. It demonstrates interaction design, native desktop engineering, and the separation of pure, testable logic from UI and operating-system integration.

## Features

- Circular gestures in either direction, with configurable sensitivity and a cooldown.
- A radial launcher that stays inside the current display's visible frame.
- Live running indicators, app picker, reorder/remove controls, local preferences, and a configurable global hotkey.
- Fresh settings start with Safari, Finder, Messages, Calendar, and Mail. Removing favorites never removes apps.
- A menu-bar **Show Ring** command and **Preview Ring** in Settings, even if gesture recognition is disabled or the shortcut cannot register.

## Build and try

Requires macOS 14 or later and Swift 6 tools included with Xcode or Command Line Tools. No third-party dependencies.

```sh
swift test
bash scripts/build-app.sh
open dist/CursorRing.app
```

The app bundle is ad-hoc signed for local testing, not a notarized distribution. No installer, login item, Dock modification, or background service is created. The showcase bundle identifier is `org.example.CursorRingShowcase` to keep the source edition separate from another installation.

Draw a deliberate, small circular loop in less than 1.6 seconds. Or use Control–Option–R, the default hotkey. If it conflicts with an existing shortcut, change it from Settings or use the menu-bar preview. Click an icon explicitly to activate that app. Quit from the menu-bar icon.

## Engineering notes

The Swift package divides the deterministic core (gesture recognition, ring geometry, preferences and validation) from the AppKit/SwiftUI application. The 15 core tests cover both circle directions, non-circles, cooldown, screen geometry, capacity, reorder, persistence, and corrupt settings. A macOS CI workflow runs the tests and verifies the local build. The alternate test runner in `scripts/review_tests.py` uses Swift Testing directly in environments where SwiftPM build IPC is unavailable.

Core tests use synthetic points and isolated test preference suites. They do not prove behavior for every physical mouse/trackpad or shortcut configuration. Test actual circle gestures, the configured shortcut, focus return and dismissal on your machine. A successful local build does not imply notarization.

## Privacy and permissions

The app passively observes pointer movement and button/scroll events through AppKit's event-monitor APIs. Pointer samples are bounded in memory, aged out on subsequent movement, and never written to disk or sent elsewhere. The keyboard shortcut is registered through the system hotkey API; arbitrary keystrokes are not collected. No network service, analytics, credential, or provider API is present. macOS and the availability of event monitoring/hotkey registration determine which shortcuts work; Settings reports unavailable monitoring or shortcut registration. You can disable the pointer gesture or quit the app. It does not modify system permission settings.

App identifiers, names, file paths, and options are stored locally in UserDefaults as preferences; system logs include operational events but launch error details are private. The repository contains only generic default apps and fictional test values, never saved user preferences. The test and build scripts do not launch the GUI.

See [the design notes](docs/DESIGN.md) for the architecture and constraints.
