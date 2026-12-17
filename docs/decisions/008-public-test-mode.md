# 008 — A public test mode

Date: 2026-12-16 · FlywheelStudio/analyticsdrop#77 · backend decision D72

## Context

An app could not unit-test its own analytics calls. `track`, `identify`, `setUserProperties` and
`reset` are static calls into `Core.shared`, which uploads. The seams that exist
(`Core(optOut:identityService:queueDirectory:…)`, `drainQueuedEventsForTesting()`) are `internal`.
Primus worked around it by passing `track` and `setUserProperties` in as closures. Because its test
host still starts the real SDK, each `xcodebuild test` also posted a user to production
(FlywheelStudio/analyticsdrop#74).

## Decision

- Add `AnalyticsDrop.startForTesting()`, `AnalyticsDrop.capturedEvents` (`[CapturedEvent]`) and
  `AnalyticsDrop.resetForTesting()`. The same API, with the same names, ships in the JS core
  (web and React Native) and Flutter SDKs.
- `Core.shared` becomes a lock-guarded variable. `startForTesting()` swaps in a test-mode `Core`
  synchronously. That core has no `APIClient`, no `EventQueue`, no flush timer, no swizzle and no
  app-lifecycle observers. Its identity is in memory (`IdentityManager(inMemory:)`). It never reads
  or writes `OptOutStore`, `UserPropertiesStore`, `InternalFlagStore` or the Keychain. `setEnabled`
  and `isEnabled` use an in-memory switch.
- `emit` builds the same `WireEvent` and appends a `CapturedEvent` instead of queueing it. A
  `CapturedEvent` uses the wire names; `name` and `properties` come up from `event` or `screen`.
- Mode rules:
  - Test mode lasts for the process. `start()` after `startForTesting()` does nothing.
  - `startForTesting()` after `start()` stops the live core: no timer, transport, queue or identity
    from then on. Its files stay on disk and its sent events stay sent. The opt-out choice is not
    written.
  - A second `startForTesting()` clears the state, the same as `resetForTesting()`.
  - `resetForTesting()` clears the captured events, identity, user properties, internal flag,
    `setEnabled` choice and session, and stays in test mode. Outside test mode it does nothing.
  - No event is emitted on entry. The first event opens a session, so captures start with
    `session_start`.
- `capturedEvents` reads on the serial queue with `sync`, so it sees every call made before it.

## Alternatives

- **Make the internal `Core` initializer public.** Apps would still call the static API, which goes
  to `Core.shared`. It also exposes the store types.
- **An injectable transport only.** Identity and traits would still reach the Keychain and
  `UserDefaults`, and a test would read JSON, not typed events.
- **Leave test mode on `resetForTesting()`.** A later `start()` in the same test process would then
  go live, which is the #74 problem.

## Consequences

- Minor version: 0.6.0 (new public API).
- `APIClient.createdCount` (internal) lets the SDK's tests prove test mode creates no transport.
- Kotlin (FlywheelStudio/analyticsdrop#115) must add the same API before its first release.
