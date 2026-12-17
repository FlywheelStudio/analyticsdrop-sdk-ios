# Debug payload logging

Shipped in 0.5.1 (FlywheelStudio/analyticsdrop#78 items 1 and 2, backend decision D68).

## What it does

With `debug: true`, a developer can confirm a new event property or user trait from the Xcode
console alone, without a production query. The SDK prints:

- `[AnalyticsDrop] event {…}`: each event's full JSON when it is emitted: `event.properties`,
  `userProperties`, `context`, ids and `seq`. Keys are sorted.
- `[AnalyticsDrop] flushed 1234B (HTTP 200)`: each batch's HTTP status at upload, and a
  `retrying in Ns` line for each in-flight retry.
- `[AnalyticsDrop] ingest {"report":{…}}`: the backend's per-batch report, when the backend sends
  one, plus `skipped` and `reasons` when it skipped invalid events.

The report (backend D68) holds `received`, `accepted`, `duplicates`, `skipped`, `truncated` and
`truncatedFields`, `droppedProperties` and `droppedFields` (the 50-key cap), `reservedKeyConflicts`
and `reservedKeys` (traits a device-context key overwrote), and `thumbnailsDropped`. Counts are
distinct fields per batch. The lists name fields, never values.

With `debug: false` (the default) the SDK prints nothing and builds none of these strings.

## How it works

- `Internal/DebugLog.swift` holds the helpers. `Core.log` and `APIClient.log` call
  `DebugLog.emit` only when `config.debug` is true.
- `Core.emit` encodes the event with `DebugLog.eventJSON` after it appends it to the queue. The
  copy it logs has no `thumbnailPng`.
- `APIClient` reads the response body on a 2xx only in debug mode. `DebugLog.ingestLine` returns
  nil for a body that is not JSON or that carries no report (an older backend). A bad body never
  changes the upload result, so it can never cause a resend.
- Recovered and spooled lines are not logged again: each was logged when it was emitted.

## Privacy

The SDK never captures screen text, so the event JSON has none. The thumbnail is a redacted
wireframe, but it is screen-derived and large, so the debug log leaves it out.
`DebugLogTests.testEventJSONNeverCarriesAThumbnail` asserts this.

## Testing

`Tests/AnalyticsDropTests/DebugLogTests.swift`:

- event JSON carries `userProperties` and `context`, and never a thumbnail;
- the ingest line carries the report, `skipped` and `reasons`, and is nil for an old backend;
- an upload against a stubbed `URLProtocol` logs the status and the report with debug on, and
  nothing with debug off; an unreadable body still succeeds;
- a debug `Core` logs the tracked event's properties and traits at emit.

`DebugLog.sink` is an internal test hook that receives each line instead of `print`.

## Gotchas

- `swift test` builds for macOS only. Check the iOS compile through a host app or
  `Examples/DemoHarness`.
- The report needs a backend with D68. Against an older backend the SDK logs the status line only.
