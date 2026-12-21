# AnalyticsDrop iOS SDK

One-line screen-journey analytics for iOS (UIKit **and** SwiftUI). Zero third-party dependencies.

```swift
import AnalyticsDrop

// App launch (AppDelegate / App init). This one call is what enables capture.
AnalyticsDrop.start(apiKey: "ad_test_…", endpoint: URL(string: "http://localhost:3100")!, debug: true)

// SwiftUI root — forward-compatible marker, NOT the thing that turns capture on (see below):
WindowGroup { ContentView().analyticsDropTracked() }

// Optional:
AnalyticsDrop.identify("cust_123")
AnalyticsDrop.track("purchase", properties: ["value": 9.99])
AnalyticsDrop.setUserProperties(["plan": "pro"])  // custom traits on every later event
AnalyticsDrop.setExperiment("paywall_annual_first", variant: "annual_first")  // A/B exposure
SomeView().analyticsDropScreen("Checkout")   // exact name escape hatch
AnalyticsDrop.setEnabled(false)              // runtime opt-out (consent toggle / kill switch)
AnalyticsDrop.reset()                        // on logout, and after account deletion succeeds
```

`endpoint` is **required** — point it at your ingest host (`https://…`) or a local backend in dev.
There is deliberately no default: the previous placeholder default meant an omitted argument sent
every batch to a host that doesn't exist, with no error and (outside `debug`) no log.

**Check what the SDK sent from the Xcode console.** With `debug: true` the SDK logs each event's
full JSON when it is emitted (properties, `userProperties`, context), each batch's HTTP status, and
the backend's per-batch ingest report: which fields it truncated, which keys it dropped at the
50-key cap, and which traits lost to a reserved device key. Thumbnails are never logged. With
`debug: false` (the default) the SDK prints nothing. See
[docs/features/debug-logging.md](docs/features/debug-logging.md).

> **`.analyticsDropTracked()` is a no-op in 0.2.x.** Capture comes entirely from `start()`, which
> installs a global `UIViewController.viewDidAppear` swizzle. The modifier neither enables capture
> (omit `start()` and you get nothing) nor scopes it (apply it to a subtree and you still capture
> the whole app). It's kept as the stable integration point for richer navigation observation
> (Mechanism A). DEBUG builds log once if the modifier is used without `start()`.

## How it works

- **UIKit** — swizzles `UIViewController.viewDidAppear`; leaf content controllers become screens
  named by their class (`CheckoutViewController`). Container and system controllers are filtered,
  including screens that Apple's frameworks present in your window (the password save sheet,
  AutoFill, the contact picker).
- **SwiftUI** — the same swizzle fires for the `UIHostingController`s that back `NavigationStack`
  pushes, sheets, and `TabView` switches. Since the hosting class name is useless, the SDK computes
  a **structural fingerprint** of the view hierarchy (Mechanism C) as the screen id.
- **Privacy invariant** — fingerprints record only structure (`depth, class, bucketed frame,
  hasText`); never text content.
- **Wireframe thumbnails** — on the first sighting of each screen (once per device, tracked in a
  local registry), the SDK renders a **redacted wireframe**: colored rounded rectangles for
  blocks/controls, a constant neutral block for images (pixels are never sampled), and
  fixed-pattern bars for text. The draw vocabulary has no text operation, so OCR-able text cannot
  appear by construction. The PNG rides on the queued `screen_view` event.

Events batch and upload to `POST {endpoint}/v1/events` with header `X-AnalyticsDrop-Key`.

## Delivery & retention

Events are buffered in memory and mirrored to JSON-lines files in
`Application Support/AnalyticsDrop` (excluded from iCloud backup — not `Caches`, which iOS purges
under storage pressure). A batch is uploaded on the flush interval, at the flush threshold, and on
background.

Failures are classified: **4xx** (bad key, malformed batch) drops the batch, since resending the
same bytes changes nothing; **network errors, 5xx, 408, 429** retry twice in-flight (1s, 2s) and are
then spooled to disk and re-sent on the next flush cycle and the next launch. The spool is bounded
at 512 KB (oldest dropped first) and 7 days.

## Consent & opt-out

`AnalyticsDrop.setEnabled(false)` stops emission, discards everything pending (memory *and* disk —
an opted-out user never ships their backlog), and ends the session; `setEnabled(true)` resumes with
a fresh session. The choice persists across launches, and `AnalyticsDrop.isEnabled` reads it back.

Not calling `start()` is still the strongest off-switch — no swizzle, no session, no queue. Prefer
it when the decision can be made at launch (e.g. gating Debug/TestFlight builds out of prod data).

## Experiments

`AnalyticsDrop.setExperiment("paywall_annual_first", variant: "annual_first")` records that the
user sees one variant of an A/B test. Call it once, when the user sees the variant. Your own flag
system still decides who gets which variant.

- It sets the trait `exp_<key>` and sends one `$exposure` track event with `key` and `variant`.
- The backend counts the first variant each user saw. A user who later sees another variant is
  left out of the numbers and counted as a crossover.
- `key`: 1–60 characters; `variant`: 1–64. Use letters, digits, `_`, `-` and `.`. An invalid call
  is ignored, with a debug log.
- The `exp_*` traits count toward the 50-trait limit below.
- Apps on SDK versions before 0.7.0 can set the trait `exp_<key>` with `setUserProperties`. The
  backend counts those users from the day the trait first arrived.

## User properties

`AnalyticsDrop.setUserProperties(["plan": "pro"])` attaches custom user traits. Every later event
carries them as `userProperties`, and the backend adds them to the user's metadata, so funnels and
event queries can filter and group by them.

- Each call shallow-merges; the last write wins for each key. Values are scalars.
- Limits match the backend: at most 50 keys (a new key over the cap is dropped), keys cut at 64
  characters, string values cut at 1024, empty keys dropped.
- **The traits persist across launches.** This differs from the JavaScript SDKs, which keep them in
  memory only. `reset()` clears them.
- Device-context keys (`appVersion`, `build`, `os`, `osVersion`, `device`, `deviceModel`,
  `deviceType`, `manufacturer`, `language`, `locale`, `timezone`, `screen`, `sdk`) are reserved.
  They lose to the device value at ingest.
- Safe before `start()`. Ignored while collection is disabled.

## Segments

Segments on the dashboard, through MCP and in the API are built from what this SDK already sends.
There is no segment call in the SDK.

```swift
AnalyticsDrop.setUserProperties(["plan": "pro"])   // → a "Trait" condition: plan is pro
AnalyticsDrop.setScreenName("Paywall")             // → "Screen viewed": Paywall
AnalyticsDrop.track("paywall_viewed")              // → "Event": did paywall_viewed
```

| Condition | Fed by |
| --- | --- |
| Trait | `setUserProperties`. Keys use letters, digits, `_ . -` only: a key with a space (`"workout goal"`) never matches a rule. |
| Screen viewed | Automatic screen capture (UIKit and SwiftUI), or `setScreenName` |
| Event | `track(_:properties:)`. A rule can test "did" or "did not", ever or in the last N days (up to 90). |
| App version, first seen, last seen | Automatic |
| Tag | Not from the SDK: set on the dashboard's Users page or with MCP `tag_user` |

See `docs/features/segments.md` in the AnalyticsDrop repo for every condition.

## Keep your own devices out of the numbers

DEBUG builds, the simulator and XCTest runs are left out automatically: the SDK sends
`environment: "debug"` with every event, and AnalyticsDrop leaves those devices out of every
report. Their events are still sent and kept. TestFlight builds report `testflight`.

Mark a team phone by hand:

```swift
AnalyticsDrop.setInternal(true)   // this device is a team or test device
AnalyticsDrop.setInternal(false)  // count it again
```

The flag belongs to the device. It survives a relaunch and `reset()`. To override detection, pass
`environment:` to `start`.

## Logout & account deletion

Call `AnalyticsDrop.reset()` when the user logs out, and after an account deletion succeeds. It ends
the session under the old identity, clears the `identify` user ID, and rotates the anonymous device
ID. It also clears the user properties. Skip it and the next account on the same device inherits the old anonymous ID: the backend then
stitches both people into one user. Events already queued keep their original identity and still
upload. `reset()` is safe before `start()` and while opted out — it rotates the stored ID and sends
nothing.

`reset()` does not delete data already on the server. Erasing a user's history (GDPR/CCPA) is a
backend operation keyed on the `identify` user ID.

## Testing your integration

Test mode lets your app's unit tests assert its own analytics calls. In test mode the SDK keeps
events in memory and sends nothing. It writes nothing to the Keychain, `UserDefaults` or disk, and
it installs no screen-capture swizzle.

```swift
import XCTest
import AnalyticsDrop

final class AttributionTests: XCTestCase {
    override func setUp() {
        super.setUp()
        AnalyticsDrop.startForTesting()
    }

    override func tearDown() {
        AnalyticsDrop.resetForTesting()
        super.tearDown()
    }

    func testInstallIsAttributedOnce() {
        Attribution.handleLaunch()   // your code calls AnalyticsDrop.track("install_attributed", …)
        Attribution.handleLaunch()

        let tracked = AnalyticsDrop.capturedEvents.filter { $0.name == "install_attributed" }
        XCTAssertEqual(tracked.count, 1)
        XCTAssertEqual(tracked.first?.userProperties?["ads_campaign_id"], "c1")
    }
}
```

- `capturedEvents` is a list of `CapturedEvent`: `type`, `name`, `properties`, `userProperties`,
  `userId`, `anonymousId`, `sessionId`, `seq` and `ts`, with the wire format's names. Reading it
  waits for the calls made before it.
- The first event opens a session, so the list starts with a `session_start`. `reset()` adds a
  `session_end` and a new `session_start`. Filter on `type` when you only care about `track`.
- Test mode lasts for the process. A later `start()` does nothing. A second `startForTesting()` clears
  the captured events and the identity, the same as `resetForTesting()`.
- If your test host app calls `start()` at launch, that client has already run before `setUp`.
  `startForTesting()` stops it, but it cannot recall what it already sent. To send nothing from a
  test run, also skip `start()` when tests run.

## Status (POC)

Requires iOS 15+, swift-tools 5.9. Transport, session/seq, identity, durable queue with retry,
runtime opt-out, user properties, UIKit + SwiftUI capture, and redacted wireframe thumbnails are implemented.
Deferred to the next milestone: richer `NavigationStack` observation (Mechanism A) and the full
XCUITest capture-rate harness.

## Install (Swift Package Manager)

In Xcode: **File → Add Package Dependencies…** and paste:

```
https://github.com/FlywheelStudio/analyticsdrop-sdk-ios
```

Or in `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/FlywheelStudio/analyticsdrop-sdk-ios", from: "0.1.0")
]
```

## License

MIT — see [LICENSE](./LICENSE).

---

AnalyticsDrop is a product of [Flywheel Studio](https://flywheel.so).
