---
title: 'Phones rotate freely: the native apps unlock landscape, the page clears the side notch'
type: 'feature'
ticket: ''
created: '2026-11-30'
status: 'built'
baseline_revision: '9475fc4d09270c3ebf69256254bd678a10063d64'
route: 'oneshot'
route_source: 'auto'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The planning documents say phones are portrait only, locked by the manifest. Yet on 2026-11-18 the duel gained a landscape layout for phones, and the native apps lock portrait: iOS through `UISupportedInterfaceOrientations`, Android through `keepPortraitOnPhones()`. As a result, app players never reach that duel layout. Meanwhile, a phone held sideways in a browser tab gets the 720–1179px layout, which the docs do not describe.

**Approach:** Rotation is free everywhere (author, 2026-11-30). There is no portrait lock in the iOS app, the Android app or the PWA manifest. Outside the duel, a phone held sideways keeps the existing width-driven layout (720–1179px band), with no new landscape CSS (author, 2026-11-30). With `viewport-fit=cover`, the page keeps its content clear of a sideways notch through the side safe-area insets. The UX, spec and architecture documents now say what is built.

</frozen-after-approval>

## Implementation Notes

Oneshot: about 30 lines across the iOS project, three Android Kotlin files, one stylesheet and the planning docs. There is no new logic to test. A rotation check runs on a device.

- `mobile/ios/project.yml`: `UISupportedInterfaceOrientations` gains `UIInterfaceOrientationLandscapeLeft` and `UIInterfaceOrientationLandscapeRight` (iPhone only, `TARGETED_DEVICE_FAMILY: "1"`).
- `mobile/android/.../SystemBars.kt`: drop `keepPortraitOnPhones()` and `LARGE_SCREEN_MIN_WIDTH_DP`. In `GamebleActivity.kt` and `SignInActivity.kt`, drop its calls and the `onConfigurationChanged` overrides that only re-applied it. `android:configChanges` stays in the manifest so the WebView survives a rotation.
- `app/frontend/styles/shell.css`: `body` pads its inline sides with `env(safe-area-inset-left/right, 0px)`.
- The docs that now state free rotation: `ux-gameble/DESIGN.md` (Phone composition), `ux-gameble/EXPERIENCE.md` (Phone held sideways row; Responsive, Phone; this drops the WCAG 1.3.4 exception), `ux-gameble/ux-gameble.md`, `spec-gameble/spec-gameble.md` (Platforms), and `architecture-gameble/architecture-gameble.md` (layout). One decision line is added to each memlog.
- Review patches: the native top bars keep their controls inside the side safe areas. On iOS, `TopBarView` anchors to `content.safeAreaLayoutGuide`. On Android, `TopBarView.clearSystemBars` pads left, top and right. In the apps, the landscape duel subtracts the native bar's height. The bell panel, player menu and shell popovers add the right safe-area inset. EXPERIENCE.md Foundation drops "(portrait only)".
- The `env()` calls on `body` have no `0px` fallback, because stylelint's `length-zero-no-unit` refuses it outside `calc()`. Without a fallback, an unsupported `env()` resolves to 0 just the same.
- `./gradlew compileDebugKotlin` passes. The iOS change is not compiled, because this host runs Linux.

## Plan Change Log

## Review Triage Log

Quick pass: 1 high, 2 medium, 2 low, 1 false.
- high, patch: in the apps, the landscape duel overflowed by the native bar's height (`native.css` body `padding-top`). It now subtracts `--topbar-height` under `[data-native-bar]`.
- medium, patch: the iOS native top bar controls sat under the side notch, because they were pinned to `content` edges. They now pin to its safe-area guide.
- medium, patch: the Android native top bar ignored the side cutout and the navigation bar insets. `clearSystemBars` now pads left and right as well.
- low, patch: the fixed bell panel, player menu and shell popover sat 12–20px from the viewport edge, under a sideways notch. Each adds `env(safe-area-inset-right)`.
- low, patch: the EXPERIENCE.md Foundation still said "portrait only". Removed.
- false: the reviewer asked for the `env()` fallback `0px` on `body`. Stylelint refuses it there, and an unsupported `env()` resolves to 0 anyway.

## Verification

**Commands:**
- `npm run lint:css && npm run format:check && script/check_planning_references` -- expected: pass

**Manual checks (if no CLI):**
- On an iPhone and an Android phone with the app, rotate on a duel: the landscape duel layout shows. Rotate on the hub: the 720–1179px layout shows, with no content under the notch.
