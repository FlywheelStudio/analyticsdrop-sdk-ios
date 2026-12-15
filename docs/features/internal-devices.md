# Team and test devices: `setInternal` and the build environment

Backend decision D60 (FlywheelStudio/analyticsdrop#83). Issue #11.

## What it does

- `AnalyticsDrop.setInternal(true)` marks this device as a team or test device, and
  `setInternal(false)` counts it again. AnalyticsDrop leaves internal devices out of every report.
  Their events are still sent and kept.
- Every event carries `context.environment`: `production`, `testflight` or `debug`. The backend marks
  a `debug` device internal unless the event also says `internal: false`.

## How it works

- `InternalFlagStore` (`Internal/InternalFlagStore.swift`) keeps the flag in `UserDefaults` under
  `dev.analyticsdrop.internal`. `nil` until set, and then the wire omits `context.internal`.
- The flag belongs to the device. `reset()` does not touch it, and opt-out does not block it.
- `start()` fixes the environment once: the `environment:` argument, else
  `AnalyticsDropEnvironment.detect()`:
  - `debug`: a `DEBUG` build, the simulator, or an XCTest run (`XCTestConfigurationFilePath`).
  - `testflight`: the App Store receipt is named `sandboxReceipt`.
  - `production`: otherwise.
- `Core.emit` copies `DeviceContext.shared` and sets both keys on each event.

## Testing

`Tests/AnalyticsDropTests/InternalFlagTests.swift` covers these cases:
- absent until set;
- persists across a new `Core`;
- survives `reset()`;
- `false` unmarks, and a set before `start()` is kept;
- an internal device still sends;
- the environment rides on every event;
- detection per input.

## Gotchas

- `internal` is a Swift keyword: the wire field is `` `internal` `` in `WireContext`, and the public
  parameter is `isInternal`.
- An Xcode install on a device also has a sandbox receipt. A DEBUG build reports `debug` first, so
  only a Release build installed from Xcode reads as `testflight`.
- In the simulator test run (no host app), the 6 Keychain tests in `ResetTests` fail on `main` too:
  the test bundle has no Keychain access. `swift test` on macOS passes them.
