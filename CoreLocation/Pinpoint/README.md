# Pinpoint — Core Location Sample Project

A single-screen iPhone app that walks the modern Core Location path: a Core Location UI
`LocationButton` for one-time access, `CLLocationUpdate.liveUpdates()` for a single fix and for
continuous tracking, a `CLServiceSession` that states the authorization the tracking needs, and an
authorization panel that reacts to denied, restricted and approximate-only states, including a
temporary full-accuracy request.

The app is intentionally narrower than the article. `CLMonitor` geofences, background sessions,
heading, beacons, visits and MapKit geocoding are covered in prose there. They need Always
authorization, extra hardware, or a walk long enough that a demo stops being a demo.

---

## 📁 Project Structure

```
Pinpoint/
├── Pinpoint.xcodeproj
├── MarinaWalk.gpx             → 70-point, ~1 km simulated walk (not bundled in the app)
└── Pinpoint/
    ├── PinpointApp.swift      → @main entry point; owns the shared LocationModel
    ├── LocationModel.swift    → @Observable model: one-shot and tracking flows over
    │                            CLLocationUpdate.liveUpdates(), CLServiceSession, temporary
    │                            full accuracy, update-flag descriptions, distance accumulation
    ├── ContentView.swift      → Permission / LocationButton / readout / walk / flag sections
    ├── Info.plist             → NSLocationWhenInUseUsageDescription and
    │                            NSLocationTemporaryUsageDescriptionDictionary
    └── Assets.xcassets        → AccentColor + AppIcon placeholders
```

---

## 🛠️ Step-by-Step Xcode Setup

### Step 1 — Create the iOS App project
File → New → Project → iOS → App. Product Name `Pinpoint`, Interface **SwiftUI**, Language
**Swift**. Save it so the `.xcodeproj` sits at `CoreLocation/Pinpoint/`.

### Step 2 — Add the source files
Replace the generated `ContentView.swift` and `PinpointApp.swift`, and drop `LocationModel.swift`
and `Info.plist` into the `Pinpoint/` folder. The project uses Xcode 16+ synchronised folder groups,
so new files join the target automatically. `Info.plist` is excluded from the Copy Bundle
Resources phase and referenced through **Info.plist File** (`INFOPLIST_FILE = Pinpoint/Info.plist`).

Keep `MarinaWalk.gpx` next to the `.xcodeproj`, *outside* the `Pinpoint/` folder. Inside it, the
synchronised group would copy it into the app bundle.

### Step 3 — Target settings
- Deployment target: **iOS 26.1**
- Targeted device family: **iPhone only**
- Bundle identifier: `com.hari.Pinpoint` (change the prefix if it clashes with your team)
- Signing: Automatic, personal (free) team is fine

### Step 4 — Info.plist keys
Both are already in the provided `Info.plist`:

| Key | Why |
|---|---|
| `NSLocationWhenInUseUsageDescription` | Required for any location access. Without it, requests silently do nothing. |
| `NSLocationTemporaryUsageDescriptionDictionary` | Dictionary with two entries: `PreciseFix` (the "Use precise location once" button) and `RouteTracking` (the `CLServiceSession` purpose key used when tracking). |

No capabilities, entitlements or background modes are needed. The app only uses location while it's
on screen.

### Step 5 — Clean and build
Product → Clean Build Folder, then Product → Build. Verified with `xcodebuild` for both
`generic/platform=iOS Simulator` and `generic/platform=iOS` on Xcode 26.1 (17B55), in Swift 5 and
Swift 6 language modes: zero Swift warnings.

---

## ▶️ How to Run

Build to an iPhone. Location behaves very differently on real hardware, especially accuracy and
stationary detection.

| Try this | What you should see |
|---|---|
| Fresh install, tap **Current Location** | First tap: a one-time sheet asking whether you're OK using the button. Then a fix appears. **Access** reads "While using the app" until you leave the app. |
| Tap **Start tracking a walk** | The standard When In Use prompt. "Waiting for you to answer the permission prompt" appears under the readout until you answer. |
| Walk 100 m with tracking on | **Updates received** climbs. **Distance** grows only from fixes with accuracy ≤ 25 m. |
| Stand still for a minute | "You're stationary; Core Location is holding updates back" appears. Updates resume when you move. |
| Settings → Pinpoint → Location → turn **Precise Location** off, then come back | **Accuracy** reads "Approximate". A **Use precise location once** button appears, and tracking shows the approximate-only note. |
| Settings → Pinpoint → Location → **Never** | **Access** reads "Denied" and an **Open Settings** button appears. A running track stops on its own. |

### Simulated route (Simulator or device from Xcode)
Run from Xcode, then **Debug → Simulate Location → Add GPX File to Project…** and choose
`MarinaWalk.gpx` (or add it to the scheme's Run → Options → Default Location). The route walks about
1 km south along Marina Beach, Chennai, at roughly 1.4 m/s. The readout shows an orange
**Simulated location** label because `CLLocationSourceInformation.isSimulatedBySoftware` is true.
In the Simulator, **Features → Location → City Walk** works too.

---

## 🧭 What This Demonstrates

| Concept | Where |
|---|---|
| `LocationButton` with a fixed title, `symbolVariant`, `labelStyle`, tint/foreground/shape styling | `ContentView.swift` |
| Fetching the location yourself after the button grants one-time access | `LocationModel.fetchOnce()` |
| `CLLocationUpdate.liveUpdates(.fitness)` as an async loop, stopped by cancelling the task | `LocationModel.start(_:configuration:)` |
| Waiting for a usable first fix (≤ 100 m, max five updates) | `LocationModel.handle(_:)` |
| Update flags: denied, denied globally, restricted, insufficiently in use, accuracy limited, location unavailable, stationary, service session required, request in progress | `LocationModel.describe(_:)` |
| `CLServiceSession(authorization:fullAccuracyPurposeKey:)` held for the life of a track | `LocationModel.startTracking()` / `stop()` |
| `requestTemporaryFullAccuracyAuthorization(withPurposeKey:)` (async) | `LocationModel.requestPreciseOnce()` |
| Reading `authorizationStatus` / `accuracyAuthorization` with no delegate, refreshed on scene activation | `LocationModel.refreshAuthorization()`, `ContentView.swift` |
| `CLLocation` fields and their "negative means unknown" convention | `ContentView.swift` (`ReadoutSection`) |
| `distance(from:)` with an accuracy cutoff to ignore GPS jitter | `LocationModel.accumulateDistance(to:)` |
| `sourceInformation.isSimulatedBySoftware` | `ContentView.swift` |
| GPX location simulation | `MarinaWalk.gpx` |

---

## 🧯 Troubleshooting

| Problem | Fix |
|---|---|
| Tapping the location button does nothing, with no sheet and no fix | The button was judged illegible: too small, too transparent, or too little contrast between tint and background. The action still runs but authorization isn't granted. Check the console and restore the default styling. |
| No prompt ever appears | `NSLocationWhenInUseUsageDescription` is missing or empty in the built Info.plist. Check that **Info.plist File** points at `Pinpoint/Info.plist`. |
| Temporary precise request returns immediately with no alert | The purpose key isn't in `NSLocationTemporaryUsageDescriptionDictionary`, or Precise is already on. |
| "Pinpoint isn't in use, so updates are paused" | Expected after leaving the app. The sample has no background mode or `CLBackgroundActivitySession`. |
| Distance stays at 0 m while walking | Fixes are worse than 25 m (indoors, approximate mode). Go outside, or turn Precise Location on. |
| Readout never appears in the Simulator | No simulated location is set. Use Features → Location, or the GPX file above. |
| `Multiple commands produce …/Info.plist` | `Info.plist` ended up in Copy Bundle Resources. Keep the membership exception in the synchronised group. |
| GPX file shows up inside the app bundle | It was moved into `Pinpoint/`. Move it back next to the `.xcodeproj`. |
| Signing error on device | Select your personal team under Signing & Capabilities and change the bundle ID prefix if needed. |

---

_This pairs with the Medium article "Core Location on iOS 26: A Working Tour From Permissions to Geofences"._
