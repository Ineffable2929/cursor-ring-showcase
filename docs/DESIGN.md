# CursorRing

A native Mac menu-bar app. A small circular pointer gesture summons a ring of favorite applications near the pointer. Clicking an icon opens or activates that application. Escape, an outside click, or the global shortcut dismisses it.

Safari, Finder, Messages, Calendar, and Mail are the initial favorites. Settings supports adding installed applications, removing favorites, and changing their order. Removal only changes the ring. Favorites and settings persist locally across relaunches. Icons stay in fixed positions; running applications have a small indicator.

Use Swift, AppKit, and SwiftUI with no third-party dependencies or network service. A transparent nonactivating panel hosts the ring. Observe mouse movement without suppressing or generating input. Register a global Control–Option–R shortcut using Carbon, with alternative presets in Settings. Ignore drags and scrolling when recognizing circles. Bound and age out gesture samples, require a closed loop in either direction, and debounce successful gestures. Expose sensitivity and an enable switch.

The ring remains within the active screen's visible frame. Keep the system Dock and login settings as they are. Do not open an app by hovering: activation requires an explicit click. Store bundle identifiers and application URLs locally, resolve relocated apps by identifier, and show launch errors to the user. Limit the first version to twelve favorites for usable icon spacing. Clearly show empty and missing-app states.

Approaches considered: a native app gives system application icons, native app selection, and global pointer access; a browser UI cannot provide the intended system interaction alone. The proposed circular gesture is the first implementation; its comfort and accidental-trigger rate need testing with physical pointer use.

Developer choices: working name CursorRing; macOS 14 or later; a user-visible preview button and shortcut provide fallbacks while gesture sensitivity is tuned. No automatic login agent or installer.
