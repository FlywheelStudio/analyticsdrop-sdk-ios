# STATE — AnalyticsDrop iOS SDK

_Last updated: 2026-12-18_

## In Progress

_Nothing._

## Completed

| Feature | Shipped | Doc |
| --- | --- | --- |
| Core SDK: transport, session/seq, identity, UIKit + SwiftUI capture | 0.1.0 | [README](../README.md) |
| Gzip transport, privacy manifest, screen-name hints | 0.1.0 | [README](../README.md) |
| Delivery reliability & consent (issues #1–#4) | 0.2.0 — 2026-08-04 | [features/delivery-and-consent.md](features/delivery-and-consent.md) |
| `reset()` for logout / account deletion | 2026-10-05 (unreleased, `feature/sdk-reset`) | [features/identity-reset.md](features/identity-reset.md) |
| `setUserProperties` (issue #9) | 0.4.0 — 2026-12-01 (`feature/user-properties`) | [features/user-properties.md](features/user-properties.md) |
| Context keys `osVersion`, `deviceModel`, `deviceType`, `manufacturer`, `language`, `locale`, `timezone` (FlywheelStudio/analyticsdrop#75) | 0.5.0 — 2026-12-14 (`feature/set-internal`, unreleased) | `Internal/Event.swift`, `DeviceContextTests` |
| `setInternal` and build environment (issue #11) | 0.5.0 — 2026-12-14 (`feature/set-internal`, unreleased) | [features/internal-devices.md](features/internal-devices.md) |
| CI: `swift test`, iOS Simulator build and tests, DemoHarness build (FlywheelStudio/analyticsdrop#76) | 2026-12-15 (PR #13) | `.github/workflows/ci.yml` |
| CI: release tag fails unless it equals `SDKInfo.version` (FlywheelStudio/analyticsdrop#76) | 2026-12-16 (`chore/ci`) | [decisions/007-ci-and-release-tag-check.md](decisions/007-ci-and-release-tag-check.md) |
| Debug payload logging and the ingest report (FlywheelStudio/analyticsdrop#78, backend D68) | 0.5.1 — 2026-12-16 (`feature/debug-ingest-detail`, unreleased) | [features/debug-logging.md](features/debug-logging.md) |
| Public test mode: `startForTesting`, `capturedEvents`, `resetForTesting` (FlywheelStudio/analyticsdrop#77, backend D72) | 0.6.0 — 2026-12-16 (`feature/test-mode`, unreleased) | [features/test-mode.md](features/test-mode.md) |
| `setExperiment(key, variant:)` (backend D81) | 0.7.0 — 2026-12-18 (`feature/experiments`) | [features/experiments.md](features/experiments.md) |
| Skip screens that Apple's system frameworks present (PR #19) | 0.7.1 — 2026-12-21 | `SystemFrameworkTests` |

0.2.0 is source-breaking: `AnalyticsDrop.start` now requires `endpoint`
([decision 001](decisions/001-endpoint-is-required.md)).

## Backlog

- **Mechanism A** — real `NavigationStack` observation behind `.analyticsDropTracked()`, which would
  let the modifier enable and scope capture instead of being a no-op
  ([decision 004](decisions/004-swiftui-modifier-stays-a-no-op.md)).
- **Hosted ingest default** — once `ingest.analyticsdrop.dev` (or its replacement) is provisioned,
  reintroduce a correct default endpoint additively, superseding decision 001. Tracked in the
  backend repo's GO-LIVE checklist.
- **Same placeholder-endpoint footgun in the sibling SDKs** (`SDK/core`, `SDK/flutter` in the
  `analyticsdrop` repo) — file there.
- Redacted thumbnails; XCUITest capture-rate harness.
- CI follow-ups (FlywheelStudio/analyticsdrop#76):
  - protect `main` on the green check (a repo setting);
  - give the simulator test run a host app, so the Keychain suites `CoreResetTests` and
    `IdentityResetTests` can run there (CI skips them now; `swift test` runs them on macOS).
