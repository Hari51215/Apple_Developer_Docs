# Core Location

Medium article: [Core Location on iOS 26: A Working Tour From Permissions to Geofences](https://hari51215.medium.com/core-location-on-ios-26-a-working-tour-from-permissions-to-geofences-c9bb285995be).
It covers Core Location and Core Location UI together.

Sample app: [`Pinpoint/`](./Pinpoint/). It's a single-screen SwiftUI app with a `LocationButton` for
one-time access, `CLLocationUpdate.liveUpdates()` for a single fix and for walk tracking held by a
`CLServiceSession`, an authorization/accuracy panel with a temporary full-accuracy request, and a
plain-language view of each update's diagnostic flags. A GPX route is included for simulation.
`CLMonitor`, background sessions, heading, beacons, visits and geocoding are covered in prose.

Verification notes: API claims were checked against the iOS 26.1 SDK on Xcode 26.1 (17B55). That
covers all 28 headers in `CoreLocation.framework/Headers` plus `CoreLocation.apinotes`,
`_LocationEssentials.framework/Headers`, `CoreLocationUI.framework/Headers`, the CoreLocation and
`_CoreLocationUI_SwiftUI` Swift interfaces, and MapKit's `MKReverseGeocodingRequest.h` /
`MKMapItem.h` / `MKAddressRepresentations.h`. All eight Swift listings in the article typecheck
under `-swift-version 6` for `arm64-apple-ios26.1`. Behavioural numbers come from a short Swift
program run on macOS 26.7.1 (Apple silicon):

- `kCLLocationAccuracyReduced` = 6,380,000 m. The other constants are Best −1, BestForNavigation −2,
  10 m, 100 m, 1 km and 3 km.
- `CLLocation(latitude:longitude:)` reports horizontalAccuracy 0 with vertical/speed/course −1, and a
  non-nil `sourceInformation`.
- Chennai → Bengaluru `distance(from:)` = 290,544 m. 1° longitude = 111,319 m at the equator and
  55,800 m at 60° N.
- `CLMonitor.CircularGeographicCondition` encodes as `{"latitude","longitude","radius"}`.
  `BeaconIdentityCondition` with major only encodes as `{"major":7,"minor":null,"uuid":…}`. Event
  states are raw 0–3 (unknown, satisfied, unsatisfied, unmonitored).
- Unconfigured `CLLocationManager` defaults (macOS): desiredAccuracy −1, distanceFilter −1,
  activityType `.other`, maximumRegionMonitoringDistance 2,128,000 m.
- `await CLMonitor("probe")` in an unauthorised command-line tool never returned (killed after 20 s).

Findings from comparing the headers and the documentation:

- The "Suspending authorization requests" sample calls `CLServiceSession.session(authorization:)`,
  which doesn't compile ("type 'CLServiceSession' has no member 'session'").
- That page and four headers name the opt-in key `CLRequireExplicitServiceSession`. The background
  article says `NSLocationRequireExplicitServiceSession`, and only the latter string is present in
  macOS's `/usr/libexec/locationd`.
- `CLServiceSession` and `CLBackgroundActivitySession` are unavailable on macOS.
- `CLMonitor.MinimumAltitudeCondition` exists in the Swift interface but is unavailable on every
  platform.
- `isStationary` is deprecated `ios(17.0, 17.0)` in favour of `stationary`.
- `CLGeocoder` is deprecated in iOS 26 ("Use MapKit"), and `geocodePostalAddress` wrongly points to
  `MKReverseGeocodingRequest`. `CLPlacemark` is to-be-deprecated in favour of
  "GeoToolbox.PlaceDescriptor or MapKit". `CLCircularRegion`, `CLBeaconRegion`,
  `CLBeaconIdentityConstraint` and `startMonitoring(for:)` are all `API_TO_BE_DEPRECATED` in favour of
  `CLMonitor` conditions.
- `CLLocationButton` is watchOS-unavailable in its header, the SwiftUI `LocationButton` is watchOS 8+,
  and the Core Location UI landing page says watchOS 10+.
- The online docs list `CLBodyIdentifiable` / `headingBody` at 27.0. These are absent from the 26.1
  SDK.
- The CLMonitor header says opening a duplicate name "will return false", which doesn't fit an
  initializer returning `CLMonitor`.
- WWDC21 "Meet the Location Button" (not the reference page) is the source for the legibility rule:
  the action fires but no authorization is granted if size, alpha or tint/background contrast is
  insufficient.

Build: Pinpoint builds for `generic/platform=iOS Simulator` and `generic/platform=iOS` with zero
Swift warnings, in both Swift 5 and Swift 6 language modes. It hasn't been run here; test it on the
iPhone.

Style pass: 3,874 words, ~14.6 minutes at 265 wpm (inside the 7–15 minute window). Subtitle is 131
characters. 0 em-dashes, 0 of actually/genuinely/really/honestly, one negation-reveal, no tables,
and Swift-only listings.
