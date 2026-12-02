# Core Haptics

Medium article: [Core Haptics Ships on Devices That Can't Vibrate](https://hari51215.medium.com/core-haptics-ships-on-devices-that-cant-vibrate-f4777f653086)

No sample app for this topic. Core Haptics produces nothing a screenshot or a screen recording can
capture, and the Simulator has no haptics at all, so a demo app would be a set of buttons whose
only output is invisible in the repo and unverifiable in CI. Everything the framework teaches —
the engine lifecycle, event types, the event/dynamic parameter split, curves, players, the AHAP
file format and the loader's validation behaviour — is observable from the headers and from
running the framework directly, which is what was done instead.

Every claim in the article was checked against the iOS 26.1 SDK headers rather than the rendered
documentation pages, on Xcode 26.1 (17B55) / macOS 26.7 / Swift 6.2.1 on an Apple-silicon Mac. All
seven headers were read in full (`CHHapticEngine.h`, `CHHapticEvent.h`, `CHHapticParameter.h`,
`CHHapticPattern.h`, `CHHapticPatternPlayer.h`, `CHHapticDeviceCapability.h`, `CHHapticErrors.h`)
plus `CoreHaptics.apinotes`, `GameController/GCDeviceHaptics.h`, and SwiftUI's
`arm64e-apple-ios.swiftinterface` for the `SensoryFeedback` surface. Core Haptics is available on
macOS, so the behavioural claims were produced by compiling and running short Swift programs
against the framework on this Mac.

**Findings from comparing the headers against the documentation:**

- **watchOS has no `CoreHaptics.framework` at all** — not a deprecated or stubbed copy, no
  framework directory in `WatchOS.sdk`. Every symbol in the framework carries
  `API_UNAVAILABLE(watchos)`. SwiftUI's `SensoryFeedback`, by contrast, is available from
  watchOS 10, so the modifier can tap a wrist that Core Haptics cannot reach.
- **The visionOS header is byte-for-byte identical to the iPhone one**, confirmed with `diff` on
  `CHHapticEngine.h`, on a device with no haptic actuator. The `playsAudioOnly` property (iOS 16)
  and `intendedSpatialExperience` (visionOS 26, typed `CASpatialAudioExperience`) are what makes
  that coherent: on Vision Pro the framework is an audio scheduler.
- **`CHHapticAudioResourceKey` is the one string typedef declared without `NS_TYPED_ENUM`.** The
  other four (`CHHapticEventType`, `CHHapticEventParameterID`, `CHHapticDynamicParameterID`,
  `CHHapticPatternKey`) all have it. The consequence is that
  `CHHapticAudioResourceKey.loopEnabled` does not compile; the two constants stay global and
  un-dotted. This was found by type-check failure, not by reading.
- **An API-notes rename in Apple's own file is dead code.** `CoreHaptics.apinotes` asks for
  `attributesForEventParameter:eventType:type:error:` to become `attributes(for:eventType:)`, but
  files it under the class `CHHapticEngine` when the method is declared on the
  `CHHapticDeviceCapability` protocol, and the selector it names has a `type:` component the real
  selector doesn't have. It matches nothing, so Swift keeps `attributes(forEventParameter:
  eventType:)` — which is also what Apple's documentation page shows.
- **`CHHapticParameterCurve` is the only class in the framework with no annotations at all** — no
  `CH_EXPORT`, no `API_AVAILABLE`, not even the `API_UNAVAILABLE(watchos)` its six siblings carry.
  Its own nested `CHHapticParameterCurveControlPoint` has the full set.
- **A header comment contradicts two shipped keys.** The `CHHapticEventTypeAudioCustom` docs in
  `CHHapticEvent.h` still say custom audio events behave as transients with "no looping or
  enveloping", while `CHHapticAudioResourceKeyUseVolumeEnvelope` (iOS 15) and
  `...KeyLoopEnabled` (iOS 16) exist to do exactly those two things.

**Findings from running the framework:**

- **`exportDictionary()` is not a round trip to a valid AHAP.** A pattern built from
  `CHHapticEvent` objects exports a dictionary with a single top-level key, `Pattern`, and no
  `Version`. Build the same pattern from a dictionary that included `Version` and the export has
  it. Written straight to disk, the first case produces a file missing one of AHAP's two
  top-level keys.
- **A misspelled `EventType` fails silently.** `"HapticSquishy"` constructs a `CHHapticPattern`
  without error, reports `duration` 0, survives `exportDictionary()` with the bogus string intact,
  and loads from a real `.ahap` on disk without complaint. Two inputs do throw: a negative `Time`
  gives `-4822` (`invalidEventTime`), and a dictionary with no `Pattern` key gives `-4814`
  (`invalidPatternDictionary`). Malformed JSON fails as `NSCocoaErrorDomain` 3840, which shows the
  AHAP loader is `JSONSerialization` underneath.
- **A device with no actuator reports no audio either.** On this Mac (no Force Touch trackpad),
  `capabilitiesForHardware()` returns `supportsHaptics: false` *and* `supportsAudio: false`, and
  `CHHapticEngine()` throws `com.apple.CoreHaptics` `-4809` (`notSupported`). There is no
  audio-only consolation engine.
- **The capability query answers without hardware.** On that same machine,
  `attributes(forEventParameter: .hapticSharpness, eventType: .hapticContinuous)` returned
  min 0.0, max 1.0, default **0.4226** — not 0.5, and not an error.
- **Pattern `duration` counts parameters, not just events.** A transient at t=0 plus a continuous
  at t=0.04 lasting 0.45 gives 0.49. A single transient at t=0 with one `CHHapticDynamicParameter`
  scheduled at t=2.0 gives 2.0, although nothing is vibrating at the end.
- **The AHAP strings are the Swift constants' raw values**, printed from the running framework
  rather than taken from the docs: `.hapticTransient` → `"HapticTransient"`, `.hapticIntensity` →
  `"HapticIntensity"`, `.hapticIntensityControl` → `"HapticIntensityControl"`, and the pattern
  keys `Version`/`Pattern`/`Event`/`EventType`/`Time`/`EventDuration`/`EventParameters`/
  `EventWaveformPath`/`EventWaveformUseVolumeEnvelope`/`EventWaveformLoopEnabled`/`Parameter`/
  `ParameterID`/`ParameterValue`/`ParameterCurve`/`ParameterCurveControlPoints`.

**Verification notes:**

- All 11 Swift blocks were extracted from the finished article verbatim and type-checked against
  the iOS SDK with `xcrun --sdk iphoneos swiftc -typecheck -target arm64-apple-ios26.0`; all 11
  pass. Fragments were wrapped in a throwing method supplying `engine`, `pattern`, `url` and
  `speed`, and nothing else was altered. Two blocks failed on the first attempt — the
  `CHHapticAudioResourceKey` dotted members and the `attributes(for:eventType:)` labels — and both
  failures became findings above rather than silent fixes.
- The AHAP listing in the article was parsed with `json.loads`, and every key it uses was checked
  against the `CHHapticPatternKey` constants in `CHHapticPattern.h`.
- Every availability claim (iOS 13/15/16, macOS 10.15, tvOS 14, visionOS 26, watchOS absent) comes
  from an `API_AVAILABLE` / `API_UNAVAILABLE` line in the headers, and every error code quoted
  (`-4805`, `-4809`, `-4814`, `-4822`, `-4897`) from the `CHHapticErrorCode` enum in
  `CHHapticErrors.h`.
- Style pass: 3,909 words, ~14.7 minutes at 265 wpm (inside the 7–15 minute window); 3 em-dashes
  across 83 prose paragraphs; zero uses of "actually", "genuinely", "really", "honestly",
  "simply" or "truly"; one negation-reveal construction in the whole piece ("this is not a vibrate
  API"); 16 H2 sections and no H3s, split roughly evenly between plain and shaped headers; no
  tables; no references to other articles in this repo and no series framing; no reused analogy
  (the piece uses no extended metaphor at all).
