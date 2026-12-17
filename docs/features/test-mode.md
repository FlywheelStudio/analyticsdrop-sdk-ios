# Test mode

Shipped in 0.6.0 (FlywheelStudio/analyticsdrop#77, [decision 008](../decisions/008-public-test-mode.md),
backend decision D72).

## What it does

`AnalyticsDrop.startForTesting()` lets an app's unit tests assert its own analytics calls. Events go
to `AnalyticsDrop.capturedEvents` (`[CapturedEvent]`). Nothing is sent, and nothing is written to the
Keychain, `UserDefaults` or disk. `AnalyticsDrop.resetForTesting()` clears the captured events and
the in-memory state.

## How it works

- `Core.shared` is a lock-guarded variable. `Core.startForTesting()` swaps in a core made by the
  private `init(testMode:)`, and stops any live core it replaced (`suspendForTestMode`).
- The test core has a fixed config (`http://test.invalid`, never used), environment `debug`, and an
  in-memory `IdentityManager`. It has no transport, queue, timer, thumbnails, swizzle or observers.
- `emit` checks `testMode` and appends `CapturedEvent(event)` to `captured`.
- Every store write (`OptOutStore`, `UserPropertiesStore`, `InternalFlagStore`, the Keychain
  rotation in `reset`) is skipped when `testMode` is true.
- `capturedEvents` and `isEnabled` read the test core's state with `queueSerial.sync`.

Key files: `Sources/AnalyticsDrop/AnalyticsDrop.swift`, `Sources/AnalyticsDrop/CapturedEvent.swift`,
`Sources/AnalyticsDrop/Internal/Core.swift`, `Sources/AnalyticsDrop/Internal/IdentityManager.swift`.

## Testing

- `TestModePublicTests` imports the module without `@testable`, as an app's test target does. It
  covers the event sequence, reset (no user id, no traits, new anonymous id), `start()` after test
  mode, `setEnabled`, `resetForTesting`, and the Primus `install_attributed` case.
- `TestModeIsolationTests` proves no `APIClient` is created and the Keychain id, the three
  `UserDefaults` keys and the queue directory do not change. It also covers `startForTesting()`
  after a live `start()`.

## Gotchas

- Test mode cannot recall what a test host app's `start()` already sent. Apps should skip `start()`
  under XCTest as well.
- The SDK's own tests that set `Core.shared` must put it back with `Core.setSharedForSDKTests(nil)`.
