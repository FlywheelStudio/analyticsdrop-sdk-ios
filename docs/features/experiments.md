# Experiments: `setExperiment`

Backend decision: D75 in `FlywheelStudio/analyticsdrop`. Shipped in 0.7.0.

## What it does

`AnalyticsDrop.setExperiment(key, variant:)` records that the user sees one variant of an A/B
test. The backend then reports every metric per variant, from each user's first exposure.

## How it works

`Core.setExperiment` checks the key and variant (`Internal/Experiments.swift`). Then it calls
`setUserProperties(["exp_<key>": variant])` and `track("$exposure", ["key": key, "variant": variant])`,
in that order, on the serial queue. So the exposure event carries the trait, and every later event
does too.

Nothing new goes on the wire: the exposure is a plain `track` event and the trait is a plain user
property. A backend without D75 stores both as ordinary data.

## Limits

- `key`: 1–60 characters, so `exp_<key>` fits the 64-character trait key cap.
- `variant`: 1–64 characters.
- Both: letters, digits, `_`, `-` and `.`. An invalid call is ignored and logged in debug mode.
- `exp_*` traits count toward the 50-trait cap.

## Testing

`Tests/AnalyticsDropTests/ExperimentTests.swift`, through the public API in test mode. The same
script and expectations run in the JS core (`SDK/core/test/experiment.test.js`) and Flutter
(`SDK/flutter/test/experiment_test.dart`).

## Gotchas

- The backend keeps the **first** variant. Calling `setExperiment` again with another variant
  makes the user a crossover, and the reads leave them out.
- `reset()` clears the traits, as for any user property. The next user on the device starts with
  no experiment.
