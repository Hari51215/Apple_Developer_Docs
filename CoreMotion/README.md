# Core Motion

Medium article: [Core Motion, Class by Class: What Each Manager Measures and Where It Quietly Fails](https://hari51215.medium.com/core-motion-class-by-class-what-each-manager-measures-and-where-it-quietly-fails-11b0604895ab)

There's no sample app for this topic. Core Motion's interesting behaviour lives in physical
hardware: accelerometer, gyroscope, magnetometer, barometer, AirPods, and Apple Watch-only sensors
such as water submersion and fall detection. The simulator has none of that, and half the
framework is either watchOS-only or entitlement-gated. A demo app would show one tilt view and
hide everything else, so the article was verified with SDK headers, Apple's documentation JSON,
throwaway Swift probes on the iOS simulator and macOS, and `swiftc -typecheck` runs of every
snippet against the iOS and watchOS SDKs.

Written and verified against Xcode 26.1 (17B55), Swift 6.2.1, macOS 26.7.1 (25G241) on Apple
silicon, and the iOS 26.1 simulator runtime (23B86). Availability claims were checked against the
`CoreMotion.framework` headers and `CoreMotion.swiftinterface` in the iOS, watchOS, macOS and
visionOS 26.1 SDKs.

**Findings from the probes and the headers:**

- **Starting an unavailable stream fails silently.** On the simulator,
  `startAccelerometerUpdates(to:withHandler:)` never calls the handler. There's no error, and
  `isAccelerometerActive` stays `false`. Every availability check in the framework returns `false`
  there.
- **Update intervals are clamped without warning.** In the simulator,
  `accelerometerUpdateInterval = 0.0001` reads back as `0.01` (100 Hz), while `100` stays `100`.
- **`availableAttitudeReferenceFrames()` is `0` on the simulator**, yet `attitudeReferenceFrame`
  still reports `1`. The header calls that value undefined when device motion isn't available.
- **`CMMotionManager` and `CMMotionActivityManager` are unavailable on macOS**, while the
  `CMMotionActivity` data class is available on macOS 15 (for `CMHeadphoneActivityManager`).
  `CMPedometer` compiles on macOS, but `isStepCountingAvailable()` is `false` on a Mac.
- **visionOS has no magnetometer, pedometer or headphone APIs.** `isMagnetometerAvailable`,
  `heading`, `CMPedometer` and `CMHeadphoneMotionManager` all fail to compile for visionOS.
- **`CMHeadphoneMotionManager.isDeviceMotionAvailable` is `true` on a Mac with no headphones
  connected.** It reports support, not connection.
- **Authorization in a bare harness doesn't match a real app.** A simulator executable with no
  Info.plist reads *denied* for pedometer, activity, altimeter, sensor recorder and headphones. The
  same headphone check in a bare macOS executable reads *not determined*.
- **`CMBatchedSensorManager` has no iOS annotation in its header** (only `watchos(10.0)` and
  `macos` unavailable), so developer.apple.com lists it as "iOS 4.0+". The Objective-C API compiles
  for iOS, but the Swift `AsyncSequence` methods are explicitly iOS-unavailable.
- **Several Core Motion data classes are only delivered by SensorKit.** `CMOdometerData`,
  `CMHighFrequencyHeartRateData`, `CMRecordedPressureData` and `CMRecordedRotationRateData` have no
  vending API in Core Motion. `SRSensors.h` is the only SDK header that returns them.
- **Only `CMOdometerData` is marked `NS_SWIFT_SENDABLE`.** No other Core Motion sample class is
  `Sendable`, so handlers should copy values out before hopping actors.
- **`CMError` imports into Swift as a C struct with a `rawValue`**, not a catchable `Error` enum.
- **The docs are ahead of the local SDK.** developer.apple.com lists iOS 27 additions
  (`CMMotionManager.deviceMotionBody`, `CMBodyIdentifiable`, `CMRecordedDeviceMotion`) and a 27.2
  beta `CMMotionManager.authorizationStatus`. None of these exist in the Xcode 26.1 SDK, so the
  article describes them from the docs without compiling against them.
