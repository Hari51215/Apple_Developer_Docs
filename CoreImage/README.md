# Core Image

Medium article: [Core Image Turned My 500-Filter Chain Into One GPU Pass](https://hari51215.medium.com/core-image-turned-my-500-filter-chain-into-one-gpu-pass-6808aa62c3f9)

Sample app: [`Darkroom/`](./Darkroom/). It's a three-tab SwiftUI app (Edit, Generate, Detect)
covering filter chains, the shared `CIContext`, clamp-and-crop around a blur, a custom
`[[stitchable]]` Metal kernel in a `CIFilter` subclass, barcode generators, and `CIDetector`. The
article covers the rest of the framework in prose.

Verification notes: API claims were checked against the iOS 26.1 SDK headers (all 26 files in
`CoreImage.framework/Headers`, plus `CoreImage.apinotes` and AVFoundation's Swift interface for the
iOS 26 `AVVideoComposition(applyingFiltersTo:)` initialiser) on Xcode 26.1 (17B55). All nine Swift
listings typecheck under `-swift-version 6` for `arm64-apple-ios26.1`. Behavioural numbers come from
short Swift programs run against Core Image on macOS 26.7 (Apple silicon):

- A 500-step exposure chain was built in 8.9 ms, rendered first in 267 ms and then in 7.4 ms, as a
  single pass according to `CIRenderInfo`. Three colour filters also took 1 pass, and adding a
  Gaussian blur made it 3.
- `CIContext()` creation took 31.8 ms. The default working space is extended linear sRGB in `RGBAh`.
- A radius-20 blur grew a 2000×1500 extent to −60, −60, 2120×1620. A white corner blurred with
  sigma 10 read back RGBA 69/69/69/69 unclamped and 255/255/255/255 after clamp + crop.
- QR for the Medium profile URL at level M is 31×31, and Aztec for "hello" is 19×19.
- `filterNames(inCategory: nil)` returns 247 filters. The header declares 239 typed factory methods.
- A face `CIDetector` prints as `CIVNFaceDetector`, so it runs on Vision. No `CIDetector` API is
  deprecated in the headers.
- The duotone kernel, compiled and linked with `-framework CoreImage`, mapped a 0.5 grey to sRGB
  127/0/229, which shows it receives linear values (0.5 sRGB ≈ 0.21 linear). Without the linker
  flag, the load error still says to link "with -cikernel option".
- `CIKernel.kernels(withMetalString:)` returned a `CIColorKernel` at runtime.

Findings from comparing the headers against the documentation: `CIFilterGenerator`, `CIPlugIn`,
`CIImage.definition` and `CIContext.reclaimResources()` are macOS-only. `input/outputImageMaximumSize()`
is iOS-only. All 45 annotations for this year's additions read `NS_AVAILABLE(16_0, 19_0)` and never
say 26. `initWithPortaitEffectsMatte` is misspelled, and the typo carries into Swift as
`CIImage(portaitEffectsMatte:)`. The Aztec generator's comments say "set to nil" for properties
typed as non-optional `float`. iOS 26 added six built-in filters (rounded QR, blurred rounded
rectangle, two distance-gradient filters, system tone map, and area average maximum red).

Build: Darkroom builds for `generic/platform=iOS Simulator` and `generic/platform=iOS` with zero
Swift warnings. It hasn't been run here; test it on the iPhone. Building it on Xcode 26 required
`xcodebuild -downloadComponent MetalToolchain` (704.6 MB) first.

Style pass: 3,898 words, ~14.7 minutes at 265 wpm (inside the 7–15 minute window). 15 H2
sections, 0 em-dashes, 1 intensifier ("actually", in one header), no tables, and no Metal or C
listings (the kernel is described in prose).
