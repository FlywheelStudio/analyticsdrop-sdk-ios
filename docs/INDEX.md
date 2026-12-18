# Docs Index — AnalyticsDrop iOS SDK

Entry point for all documentation in this repo. Update in the same commit as any doc change.

| Doc | What's in it |
| --- | --- |
| [STATE.md](STATE.md) | Living status board: in progress, completed, backlog |
| [features/delivery-and-consent.md](features/delivery-and-consent.md) | Durable queue, retry spool, storage location, runtime opt-out |
| [features/identity-reset.md](features/identity-reset.md) | `reset()` for logout and account deletion: session hand-off, id rotation |
| [features/user-properties.md](features/user-properties.md) | `setUserProperties`: persisted trait bag, limits, reset |
| [features/internal-devices.md](features/internal-devices.md) | `setInternal` and the build environment: keep team and test devices out of the numbers |
| [features/debug-logging.md](features/debug-logging.md) | `debug: true` logs each event's JSON, each batch's HTTP status and the ingest report |
| [features/experiments.md](features/experiments.md) | `setExperiment`: the `$exposure` event and the `exp_<key>` trait (backend D81) |
| [features/test-mode.md](features/test-mode.md) | `startForTesting`, `capturedEvents`, `resetForTesting`: unit-test an app's analytics calls |
| [decisions/001-endpoint-is-required.md](decisions/001-endpoint-is-required.md) | Why `endpoint` lost its default (breaking, 0.2.0) |
| [decisions/002-retry-spool-and-storage.md](decisions/002-retry-spool-and-storage.md) | Keep retriable failures on disk; Application Support over Caches |
| [decisions/003-runtime-opt-out.md](decisions/003-runtime-opt-out.md) | `setEnabled` semantics: discard-not-hold, persisted choice |
| [decisions/004-swiftui-modifier-stays-a-no-op.md](decisions/004-swiftui-modifier-stays-a-no-op.md) | Why `.analyticsDropTracked()` isn't made "real" yet |
| [decisions/005-reset-identity.md](decisions/005-reset-identity.md) | `reset()` semantics: old-identity session end, Keychain id rotation |
| [decisions/006-persist-user-properties.md](decisions/006-persist-user-properties.md) | User properties persist across launches, unlike the JS core |
| [decisions/007-ci-and-release-tag-check.md](decisions/007-ci-and-release-tag-check.md) | What CI checks; release tags must equal `SDKInfo.version` |
| [decisions/008-public-test-mode.md](decisions/008-public-test-mode.md) | Public test mode: swapped-in in-memory core, mode rules, parity with the other SDKs |

Product/API overview lives in the repo [README](../README.md).
