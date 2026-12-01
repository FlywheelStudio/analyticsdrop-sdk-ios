# 006 — Persist user properties across launches

Date: 2026-12-01 · Issue #9

## Context

`setUserProperties` arrives in the iOS SDK so Primus can split its funnel by Apple Ads campaign. The
JS core SDK keeps the bag in memory only, so an app must set it again on each launch. Primus resolves
its Apple Ads attribution once per install. It would have to store and replay the ids itself.

## Decision

The iOS SDK persists the bag in `UserDefaults` and loads it at init. `reset()` clears it in memory
and on disk.

## Alternatives

- **Memory only, like the JS core.** Every integrator would rebuild the bag on each launch, and an
  event sent before that call would go out without it.
- **Keychain, like the anonymous id.** The Keychain survives a reinstall. Traits should not.

## Consequences

- iOS and the JS core differ. The README and the feature doc say so.
- A trait stays on the device until `reset()`. An app that must drop one on logout calls `reset()`.
