# Darkroom — Core Image Sample Project

A three-tab iPhone app that exercises the parts of Core Image you touch first: building a filter
chain as a lazy recipe, rendering it through one shared `CIContext`, fixing the edge problems that
neighbourhood filters create, running a custom `[[stitchable]]` Metal kernel wrapped in a `CIFilter`
subclass, generating barcodes, and detecting faces and rectangles with `CIDetector`.

The app is intentionally narrower than the article. RAW decoding, HDR, `CIImageProcessorKernel` and
video are covered in prose there. They either need inputs a sample can't ship (RAW files, HDR
captures) or would turn a readable demo into a camera app.

---

## 📁 Project Structure

```
Darkroom/
├── Darkroom.xcodeproj
└── Darkroom/
    ├── DarkroomApp.swift      → @main entry point; owns the shared PhotoModel
    ├── ContentView.swift      → TabView (Edit / Generate / Detect) + RenderedImage helper view
    ├── PhotoModel.swift       → loads the picked photo, keeps a downsampled preview, re-renders on
    │                            every settings change, saves full-size HEIF to Photos
    ├── Renderer.swift         → the one CIContext, CGImage rendering, Lanczos downsampling
    ├── FilterPipeline.swift   → EditSettings + the filter chain (auto-enhance, exposure, vibrance,
    │                            photo-effect look, duotone, clamped/unclamped blur, vignette)
    ├── Duotone.metal          → the [[stitchable]] Core Image color kernel
    ├── DuotoneFilter.swift    → CIFilter subclass that loads and applies the kernel
    ├── EditView.swift         → sliders, toggles, press-and-hold before/after, save button
    ├── GenerateView.swift     → QR, rounded QR (iOS 26), Aztec and Code 128 generators
    ├── DetectView.swift       → CIDetector faces/rectangles with flipped overlay boxes
    ├── Info.plist             → NSPhotoLibraryAddUsageDescription, portrait-only
    └── Assets.xcassets        → AccentColor + AppIcon placeholders
```

---

## 🛠️ Step-by-Step Xcode Setup

### Step 1 — Create the iOS App project
File → New → Project → iOS → App. Product Name `Darkroom`, Interface **SwiftUI**, Language
**Swift**. Save it so the `.xcodeproj` sits at `CoreImage/Darkroom/`.

### Step 2 — Add the source files
Replace the generated `ContentView.swift` and `DarkroomApp.swift` and drop the remaining files,
including `Duotone.metal`, into the `Darkroom/` folder. The project uses Xcode 16+ synchronised
folder groups, so the `.metal` file is compiled into `default.metallib` automatically.

### Step 3 — Target settings
- Deployment target: **iOS 26.1** (the rounded QR generator is iOS 26+)
- Targeted device family: **iPhone only**
- Bundle identifier: `com.hari.Darkroom`
- Signing: Automatic, personal team is fine

### Step 4 — The one Core Image build setting
Target → Build Settings → search **Other Metal Linker Flags** (`MTLLINKER_FLAGS`) → set it to:

```
-framework CoreImage
```

This links the `[[stitchable]]` kernel against Core Image's Metal library. Without it the app still
builds, but `CIColorKernel(functionName:fromMetalLibraryData:)` throws at runtime and the duotone
slider does nothing. No `-fcikernel` compiler flag is needed; that belongs to the older
non-stitchable workflow.

### Step 5 — Install the Metal Toolchain (Xcode 26 only, once per Mac)
Xcode 26 ships without the Metal compiler. If the first build fails with
*"cannot execute tool 'metal' due to missing Metal Toolchain"*, run:

```
xcodebuild -downloadComponent MetalToolchain
```

(about 705 MB), or install it from Xcode → Settings → Components.

### Step 6 — Info.plist privacy string
`NSPhotoLibraryAddUsageDescription` is already in the provided `Info.plist`. Picking photos uses
`PhotosPicker`, which runs out of process and needs no permission. Only saving does, and only the
add-only level.

### Step 7 — Clean and build
Product → Clean Build Folder, then Product → Build. Verified with `xcodebuild` for both
`generic/platform=iOS Simulator` and `generic/platform=iOS` on Xcode 26.1 (17B55): zero Swift
warnings, and `default.metallib` in both products exports the `duotone` kernel.

---

## ▶️ How to Run

Build to an iPhone or the Simulator. The Simulator's photo library comes with sample photos, so
every tab works there too. Detection quality is best on real photos of people.

| Tab | Try this |
|---|---|
| **Edit** | Pick a photo (toolbar). Move Exposure and Vibrance, try each Look, add Duotone. Press and hold the image to see the original. |
| **Edit, blur** | Set Blur radius to 40 and turn **Clamp edges** off: the border fades into the grey backdrop. Turn it back on and the edges are solid again. |
| **Edit, save** | "Save full size to Photos" re-runs the same recipe on the full-resolution image and writes HEIF. Allow *Add Photos Only* when asked. |
| **Generate** | Switch between QR, Rounded QR, Aztec and Code 128. The footer shows the native size (e.g. a 31×31 QR). Toggle nearest-neighbour off to see the blur. |
| **Detect** | Uses the photo from Edit. Switch between Faces and Rectangles. Faces report smile/blink. |

---

## 🧭 What This Demonstrates

| Concept | Where |
|---|---|
| `CIImage` as a lazy recipe; filters chained without rendering | `FilterPipeline.swift` |
| Typed filters via `CoreImage.CIFilterBuiltins` | `FilterPipeline.swift`, `GenerateView.swift` |
| String-keyed filters (`setValue(_:forKey:)`) for auto-adjust and photo effects | `FilterPipeline.swift` |
| `autoAdjustmentFilters(options:)` with red-eye disabled | `FilterPipeline.swift` |
| One shared `CIContext` for the whole app | `Renderer.swift` |
| Rendering to `CGImage` for SwiftUI | `Renderer.swift`, `ContentView.swift` |
| Lanczos downsampling for a fast preview | `Renderer.swift` |
| Orientation applied on load (`.applyOrientationProperty`) | `PhotoModel.swift` |
| Encoding HEIF straight from the context (`heifRepresentation`) | `PhotoModel.swift` |
| `clampedToExtent()` + `cropped(to:)` around a blur | `FilterPipeline.swift` |
| `[[stitchable]]` Metal color kernel | `Duotone.metal` |
| Loading a kernel from `default.metallib`; `CIFilter` subclass | `DuotoneFilter.swift` |
| QR / rounded QR / Aztec / Code 128 generators | `GenerateView.swift` |
| `samplingNearest()` vs `samplingLinear()` when enlarging | `GenerateView.swift` |
| `CIDetector` faces (smile, blink) and rectangles | `DetectView.swift` |
| Bottom-left → top-left coordinate flip for overlays | `DetectView.swift` |

---

## 🧯 Troubleshooting

| Problem | Fix |
|---|---|
| `cannot execute tool 'metal' due to missing Metal Toolchain` | `xcodebuild -downloadComponent MetalToolchain`, or Xcode → Settings → Components. |
| Duotone slider has no effect | The kernel failed to load. Check **Other Metal Linker Flags** = `-framework CoreImage`. The underlying error reads *"Function does not exist in library data. Check if Metal library is linked with -cikernel option."* |
| `use of undeclared identifier 'premultiply'` in the `.metal` file | Qualify Core Image helpers: `coreimage::premultiply` / `coreimage::unpremultiply`. |
| Photo appears rotated 90° | The image was loaded without `.applyOrientationProperty: true`. |
| Blurred photo has dark or transparent edges | Expected with **Clamp edges** off. That toggle exists to show it. |
| Enlarged QR code looks soft | Turn nearest-neighbour scaling on; the generator outputs one pixel per module. |
| Code 128 shows "Nothing to encode" | Code 128 is ASCII-only; the filter returns `nil` for other characters. |
| Save says to allow access | Settings → Darkroom → Photos → *Add Photos Only*. |
| Detect tab finds nothing | `CIDetector` needs reasonably large, frontal faces or clear quadrilaterals; try a different photo. |
| Signing error on device | Select your personal team under Signing & Capabilities; no capabilities are required. |

---

_This pairs with the Medium article "Core Image Turned My 500-Filter Chain Into One GPU Pass"._
