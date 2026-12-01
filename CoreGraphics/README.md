# Core Graphics

Medium article: [Core Graphics from the Context Up: Paths, Pixels, PDF, and the Half iOS Never Ships](https://hari51215.medium.com/core-graphics-from-the-context-up-paths-pixels-pdf-and-the-half-ios-never-ships-290d7fda0d0c)

Sample app: [`InkSlate/`](./InkSlate) — a thirteen-entry gallery where each entry is one drawing
function taking a bare `CGContext`, covering winding rules, line attributes, the transform
stack, clipping, gradients, a callback-driven shading, stencil patterns, blend modes, group
shadows, hand-written bitmaps, image masks and glyph clipping. See
[`InkSlate/README.md`](./InkSlate/README.md) for setup and testing instructions.

Written and built against Xcode 26.1 with the iOS 26.1 SDK on an Apple-silicon Mac. Every
availability and platform claim in the article was checked against the thirty-six headers in
`iPhoneOS26.1.sdk/System/Library/Frameworks/CoreGraphics.framework/Headers` and the fifty
in the matching macOS SDK, not against the rendered documentation pages.

**Findings from comparing the headers against the documentation:**

- **Two documented types exist in the binary and in no header.** `CGPDFStructureElement` and
  `CGPDFMarkedContentItem` both have documentation pages with Swift declarations
  (`init(tagType:)`, `addChild(_:)`, `addMarkedContentItem(_:)`, and a nested `Attributes`
  structure), and ten matching C symbols are exported from `CoreGraphics.tbd` on iOS:
  `_CGPDFStructureElementCreate`, `…AddStructureElement`, `…AddMarkedContentItem`,
  `…SetTitle`, `…SetLanguageIdentifier`, `…SetAlternativeText`, `…SetActualText`,
  `…SetExpansionText`, plus retain and release. Grepping the entire iOS SDK for the name returns
  exactly one file, the stub library. There is no declaration in any CoreGraphics header on iOS
  *or* macOS, and nothing in the Swift overlay. Both doc pages carry an empty abstract and no
  `introducedAt` on any platform. The older tagged-PDF API they appear to supersede
  (`CGPDFContextBeginTag`/`EndTag`, `CGPDFTagType`, `kCGPDFTagProperty…`) is fully public in
  `CGPDFContext.h` and has been since `macos(10.15), ios(13.0)`.

- **iOS ships thirty-six CoreGraphics headers; macOS ships fifty.** The fourteen extras are
  three complete subsystems plus three strays: `CGDirectDisplay.h`, `CGDirectDisplayMetal.h`,
  `CGDirectPalette.h`, `CGDisplayConfiguration.h`, `CGDisplayFade.h`, `CGDisplayStream.h`
  (Quartz Display Services); `CGEvent.h`, `CGEventSource.h`, `CGEventTypes.h`,
  `CGRemoteOperation.h` (Quartz Event Services); `CGWindow.h`, `CGWindowLevel.h` (Quartz Window
  Services); and `CGPSConverter.h`, `CGSession.h`. All three service groups are listed on the
  framework's landing page with no platform note of any kind.

- **The landing page's PDF section lists exactly one type.** `CGPDFDocument` is the only entry
  under "Working with PDF Documents", while the SDK ships eleven PDF headers: `CGPDFArray`,
  `CGPDFContentStream`, `CGPDFContext`, `CGPDFDictionary`, `CGPDFDocument`, `CGPDFObject`,
  `CGPDFOperatorTable`, `CGPDFPage`, `CGPDFScanner`, `CGPDFStream` and `CGPDFString`, with the
  tagging constants inside `CGPDFContext.h`.

- **The framework's newest work is HDR, and it is only half-documented.** `CGToneMapping.h`
  arrived in `macos(15.0), ios(18.0)`; iOS 26 added `CGContentToneMappingInfo`,
  `kCGPreferredDynamicRange`, `kCGContentAverageLightLevel`, `kCGContentAverageLightLevelNits`,
  `CGImage.calculatedContentHeadroom`, `CGImage.contentAverageLightLevel`,
  `CGImage.copyWithCalculatedHDRStats()`, `CGImageCreateCopyWithContentAverageLightLevel`, and
  `CGColor.init(headroom:colorSpace:red:green:blue:alpha:)`. Requesting the doc JSON by symbol
  gives `cgcontenttonemappinginfo` → 404 while `cgcontentinfo` → 200.

- **A whole new bitmap-description vocabulary landed in iOS 26 with no documentation page.**
  `CGBitmapContext.h` gained `CGColorModel` (line 93), `CGComponent` (102), `CGContentInfo`
  (118), `CGBitmapLayout` (120) and `CGBitmapParameters` (147, marked `CF_REFINED_FOR_SWIFT`),
  and `CGRenderingBufferProvider.h` is an entirely new header, all
  `API_AVAILABLE(macos(26.0), ios(26.0), tvos(26.0), watchos(26.0), visionos(26.0))`.
  `cgbitmapparameters` → 404 while the landing page lists it under "Structures".

- **Core Graphics' string-based text API has been dead since iOS 7.** `CGContextSelectFont`,
  `CGContextShowText`, `CGContextShowTextAtPoint`, `CGContextShowGlyphs`,
  `CGContextShowGlyphsAtPoint`, `CGContextShowGlyphsWithAdvances` and the `CGTextEncoding` enum
  all carry `API_DEPRECATED("No longer supported", macos(10.0,10.9), ios(2.0,7.0))` in
  `CGContext.h` (lines 59, 1089–1120). `CGContextShowGlyphsAtPositions` is the only survivor.

- **A pile of API is reshaped or hidden by `CoreGraphics.apinotes`, not by the headers.**
  `CGRectDivide` is `SwiftPrivate` (Swift gets `divided(atDistance:from:)`).
  `CGColorConversionInfoCreateFromListWithArguments` is `Availability: nonswift`.
  `CGColorGetComponents`, `CGColorEqualToColor`, `CGColorGetConstantColor`,
  `CGColorSpaceGetName` and the colour-table getters are all refined away behind
  double-underscore names. Every pointer-plus-count context call is replaced by an array-taking
  Swift form, and `CGContextAddArc` swaps an `Int32` clockwise flag for a `Bool`. None of this
  appears on the rendered pages; it is all in one YAML file in the framework's Headers folder.

- **`CGLayer` has never been deprecated.** Every function in `CGLayer.h` is still plain
  `API_AVAILABLE(macos(10.4), ios(2.0))`, despite the general advice to render into an image
  instead.

**Verification notes:**

- The coordinate-flip claim that opens the article was not taken on trust. A throwaway
  `swiftc` program built a 1×2 `CGImage` with a red first row and a blue second row, drew it
  into two 1×2 bitmap contexts (one plain, one with `translateBy`/`scaleBy(1, -1)` applied) and
  read the destination bytes back. Result: plain context keeps red first, flipped context
  returns blue first. The article states only what that run printed.
- All four Swift listings in the article were extracted into one throwaway file outside the
  repo and typechecked with `swiftc -typecheck -sdk $(xcrun --sdk iphonesimulator
  --show-sdk-path) -target arm64-apple-ios26.1-simulator`. Zero errors; one unused-variable
  warning from the extraction harness itself.
- The sample app was verified by building, not running:
  `xcodebuild -project CoreGraphics/InkSlate/InkSlate.xcodeproj -scheme InkSlate -destination
  'platform=iOS Simulator,name=iPhone 17 Pro' -configuration Debug CODE_SIGNING_ALLOWED=NO
  build` → `** BUILD SUCCEEDED **`, no warnings. On-device testing is the user's.
- The topic inventory (6 geometry types, 5 under 2D Drawing, 4 under Colors and Fonts, 1 under
  PDF, 6 utility classes, 3 service groups, 5 reference pages, 3 newer classes, 3 structures,
  4 enumerations) came from
  `developer.apple.com/tutorials/data/documentation/coregraphics.json`, the JSON behind the
  rendered landing page.
- Missing-documentation claims were checked by HTTP status on each symbol's doc JSON:
  `cgpdfstructureelement` → 200, `cgpdfmarkedcontentitem` → 200, `cgrenderingbufferprovider`
  → 200, `cgcontentinfo` → 200, `cgbitmapparameters` → 404, `cgcontenttonemappinginfo` → 404.
- Style pass on the final draft: 3,997 words (≈15 min read), 0 em-dashes across 53 prose
  paragraphs and bullets, zero intensifiers (`actually`, `really`, `genuinely`, `honestly`,
  `simply`), 16 H2 sections, no tables, no cross-references to other topics in this repo.
