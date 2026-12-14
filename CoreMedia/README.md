# Core Media

Medium article: [Core Media in Swift: The Time, Buffer and Clock Types Underneath AVFoundation](https://hari51215.medium.com/core-media-in-swift-the-time-buffer-and-clock-types-underneath-avfoundation-704b52d21b9c)

There's no sample app for this topic. Core Media has no UI of its own. It's the vocabulary layer
that AVFoundation, VideoToolbox and ScreenCaptureKit speak (timestamps, sample and block buffers,
format descriptions, clocks), and the interesting parts are numbers, orderings and failure modes,
none of which a SwiftUI screen shows better than printed output. Everything was instead verified with
throwaway Swift command-line harnesses, which is where every number in the article came from.

Written and verified against Xcode 26.1 (17B55), Swift 6.2.1, macOS 26.7.1 (25G241) on Apple
silicon, and the iOS 26.1 simulator runtime (23B86). Availability claims were checked against the
`CoreMedia.framework` headers and `CoreMedia.swiftinterface` in the iOS 26.1 and macOS SDKs, not
against developer.apple.com.

**Findings from the experiments and the headers:**

- **iOS 26's `CMReadOnlyDataBlockBuffer` / `CMMutableDataBlockBuffer` subscripts trap on any byte
  ≥ 0x80.** The trap is reproducible with a one-byte buffer: `127` reads fine and `128` kills the
  process with a trace trap. It happens on both the iOS 26.1 simulator and macOS 26.7.1. `first` and
  iteration trap too, since they go through the subscript. `regions`,
  `withContiguousStorageIfAvailable`, `copyBytes(to:)`, `Data(buffer)` and
  `withUnsafeBlockBuffer` + `CMBlockBufferCopyDataBytes` all return the correct bytes.
- **`CMReadySampleBuffer(unsafeBuffer:)` traps on a not-ready buffer.** It doesn't wait or throw.
  Calling `makeDataReady()` first avoids it.
- **The audio clock APIs split by platform.** `CMAudioClockCreate` is marked unavailable on macOS.
  `CMAudioDeviceClockCreate` and the rest of `CMAudioDeviceClock.h` are wrapped in
  `#if !TARGET_OS_IPHONE`, so they're absent from the iOS SDK even though the header file ships there.
- **The C `CMTag` struct and the `CMTagCollection` C functions are `CF_SWIFT_UNAVAILABLE`.** Swift uses
  the overlay's `CMTag` / `CMTypedTag` classes instead.
- **`kCMSampleAttachmentKey_PostDecodeProcessingMetadata` is macOS 15+ only.** It's unavailable on
  iOS, tvOS, watchOS and visionOS.
- **The docs are ahead of the local SDK.** developer.apple.com already lists iOS 27 additions
  (`CMAttachmentAccess`, `CMAttachmentValueRepresentable`, `CMSampleBufferAttachmentKeyDefinitions`,
  `CMDroppedFrameReason`, `kCMFormatDescriptionLogTransferFunction_AppleLog2`, genlock clock symbols).
  None of these exist in the Xcode 26.1 SDK, so the article mentions them without testing them.
- **Rounding is flagged, not prevented.** `CMTime(seconds: 0.1, preferredTimescale: 1)` returns 0 with
  `.hasBeenRounded` set and only logs a console warning. Converting 1001/30000 to timescale 600 gives
  20/600, also flagged as rounded.
- **One hour of 1/30 s increments drifts about 4.9 s with `Float`**, a few nanoseconds with `Double`,
  and not at all with `CMTime`.
- **`CMMemoryPool` showed only a small win on a Mac.** 2,000 × 8 MB page-touched block buffers took
  11.6 ms with the default allocator and 9.7 ms with the pool. At 64 KB the difference was noise.

Measured behaviour quoted in the article:

| Experiment | Result |
|---|---|
| 1/600 + 1/44100 | `149/88200` (LCM timescale) |
| 1/7 + 1/2147483647 | falls back to timescale 1,000,000,000, rounded |
| `CMTimeCompare(.invalid, .zero)` | `1` (invalid sorts last) |
| Timebase at rate 2.0 for 0.505 s wall time | 1.009 s timebase time |
| Paused timebase → `convertTime(_:to: hostTimeClock)` | `nan` seconds |
| Child timebase rate 0.5, parent set to 4.0 | child `effectiveRate` 2.0 |
| Timebase timer at second 1, rate 4 | fired after 0.253 s wall time |
| `CMBufferQueue` PTS order 0,3,1,2 with `.outputPTSSortedSampleBuffers` | dequeues 0,1,2,3 |
| Enqueue after `markEndOfData()` | OSStatus -12763 |
| Mismatched pixel buffer vs. video format description | OSStatus -12743 (`kCMSampleBufferError_InvalidMediaFormat`) |
| 1024-frame PCM sample buffer | `numSamples` 1024, one timing entry |
| Stereo `CMTaggedBuffer` group format description | FourCC `'tbgr'` |
