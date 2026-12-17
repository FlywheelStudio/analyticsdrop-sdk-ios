# 007 — CI jobs and the release-tag version check

Date: 2026-12-16 · FlywheelStudio/analyticsdrop#76

## Context

`swift test` builds for macOS, where `UIKitCapture` and `ScreenFingerprint` compile out behind
`#if canImport(UIKit)`. A change that breaks the capture core passed every local check. PR #13 added
`.github/workflows/ci.yml` with four checks: `swift test`, a generic iOS Simulator build, simulator
tests, and a `DemoHarness` build. Nothing stopped a release tag that did not match `SDKInfo.version`,
which the backend reads from the wire as the SDK version.

## Decision

- A `version` job runs `scripts/check-version-tag.sh` on every tag push. It fails unless
  `SDKInfo.version` (without the `analyticsdrop-ios/` prefix) equals the tag.
- Releases are tagged bare semver (`0.5.0`), as SPM consumers already resolve them. The trigger also
  accepts `v*`, and the script strips a leading `v`.
- On pull requests and `main`, the same job self-tests the script: the current version passes and a
  wrong tag fails. Nobody pushes a test tag, because a pushed tag is a release.
- The check compares the tag and the version only. It does not check whether `Sources/` changed since
  the last tag, as the issue first proposed. A tag is the release, so equality is the rule that matters.
- The simulator test step picks the iPhone on the newest installed iOS runtime at run time.
- The simulator run skips `CoreResetTests` and `IdentityResetTests`. Without a host app the test
  bundle gets no Keychain access. `swift test` runs both suites on macOS.

## Alternatives

- **Check only on `v*` tags.** No release has used that format, so the check would never run.
- **Read the version in Swift through a test.** That needs a full build to answer a text question.

## Consequences

- A wrong tag still exists after the job fails. Delete it and tag again after the bump.
- Two items stay open: protect `main` on the green check (a repo setting) and give the simulator run
  a host app for the Keychain suites.
