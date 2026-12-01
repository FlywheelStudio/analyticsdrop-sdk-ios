# User properties — `setUserProperties`

Shipped in 0.4.0 (issue #9). Verified live on 2026-12-01: a debug Primus build set `sdk_props_check`, and `list_metadata_facets` listed it.

## What it does

`AnalyticsDrop.setUserProperties(_:)` attaches custom user traits, such as an Apple Ads campaign id.
Every later event carries them as `userProperties`. The backend folds them into the user's metadata
(`backend/lib/user-metadata.ts`), so `get_funnel`, `query_journey` and `query_events` can filter and
group by them. The web, Flutter and React Native SDKs already sent the field; iOS did not.

## How it works

- `UserPropertyBag` (`Internal/UserPropertiesStore.swift`) holds the traits in insertion order.
  `merge` is a shallow merge; the last write wins for each key.
- `Core` loads the bag at init, merges on the serial queue, saves it to `UserDefaults`
  (`dev.analyticsdrop.userProperties`), and puts it on each `WireEvent` in `emit`. An empty bag
  encodes no field (`encodeIfPresent` on a nil optional).
- `reset()` clears the bag in memory and on disk, on both paths: with a live identity, and on the
  early return when there is none (before `start()`, or opted out).
- A call before `start()` is kept. A call while opted out is ignored, like `track` and `identify`.

## Limits

Matched to `SDK/core/src/limits.ts` and `backend/lib/validation.ts`:

| Limit | Value | Over the limit |
| --- | --- | --- |
| Keys | 50 | A new key is dropped. An existing key still updates. |
| Key length | 64 characters | Cut |
| String value length | 1024 characters | Cut |
| Empty key | — | Dropped |

New keys in one call are taken in sorted order, so the same input always keeps the same keys. The
dropped count is logged in debug mode.

Reserved device-context keys (`appVersion`, `build`, `os`, `osVersion`, `device`, `deviceModel`,
`deviceType`, `manufacturer`, `language`, `locale`, `timezone`, `screen`, `sdk`) lose to the device
value at ingest.

## Difference from the JavaScript core

The JS core keeps the bag in memory only. iOS persists it
([decision 006](../decisions/006-persist-user-properties.md)).

## Tests

`Tests/AnalyticsDropTests/UserPropertiesTests.swift`: a property rides on the next event; an empty
bag sends no field; two calls merge and the second wins; the bag survives a new `Core`; a call
before `start()` is kept; a call while opted out is ignored; `reset()` clears the bag with and
without a live identity; key 51 is dropped while an existing key updates; long keys and values are
cut; an empty key is dropped.

## Gotchas

- `swift test` builds for macOS, so it compiles neither `UIKitCapture` nor `ScreenFingerprint`. Build
  a host app (Primus) for an iOS destination to check the iOS compile.
