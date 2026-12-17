@../../conventions/ios-swift.md

# CLAUDE.md

AnalyticsDrop iOS SDK: a Swift package with zero third-party dependencies that captures screen
journeys and events and uploads them to the AnalyticsDrop ingest backend
([FlywheelStudio/analyticsdrop](https://github.com/FlywheelStudio/analyticsdrop)). No backend lives
in this repo.

## Commands

```bash
swift test                 # macOS build; compiles neither UIKitCapture nor ScreenFingerprint
swift build
scripts/check-version-tag.sh 0.5.0   # release tag must equal SDKInfo.version
```

CI (`.github/workflows/ci.yml`) also builds for the iOS Simulator, runs the tests there, and builds
`Examples/DemoHarness`. To check the iOS compile locally:

```bash
xcodebuild build -scheme AnalyticsDrop -destination 'generic/platform=iOS Simulator' > /tmp/ios.log 2>&1; echo "exit: $?"
grep -E "BUILD (SUCCEEDED|FAILED)|: error:" /tmp/ios.log
```

## Codebase map

- `Sources/AnalyticsDrop/AnalyticsDrop.swift` — the whole public API
- `Sources/AnalyticsDrop/Internal/` — `Core` (serial-queue orchestrator), wire format (`Event.swift`),
  queue, transport, identity, opt-out and user-property stores
- `Sources/AnalyticsDrop/Capture/` — UIKit swizzle, SwiftUI fingerprinting, wireframe thumbnails
- `Tests/AnalyticsDropTests/` — XCTest suite
- `Examples/` — sample host app
- `docs/` — `INDEX.md`, `STATE.md`, `features/`, `decisions/`

## Environment variables

None. The host app passes the API key and endpoint to `AnalyticsDrop.start`.

## Keep in sync

The wire format and limits mirror `SDK/core/src/wire.ts`, `SDK/core/src/limits.ts` and
`backend/lib/validation.ts` in the `analyticsdrop` repo. Bump `SDKInfo.version` in `Event.swift` with
each release.
