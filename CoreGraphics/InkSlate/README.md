# InkSlate — Core Graphics Sample Project

A single-screen iPhone app that renders thirteen Core Graphics drawings and shows them in a
list. Each entry is one function of roughly twenty lines that receives a bare `CGContext` and
the size it should fill. Tapping an entry shows the result at a larger size with a note on what
the drawing code did.

The point of the gallery shape is isolation. Core Graphics is a wide, flat API, and a single
composed illustration would have entangled clipping with patterns with blend modes in a way
that makes none of them readable. Here, the only thing that changes between entries is the
drawing function, so each concept can be read on its own and compared against the picture it
produces.

Nothing in the app is clever. There is no gesture handling, no persistence, no export and no
animation, all of which would have been easy to add and none of which would teach anything
about the drawing API itself.

---

## 📁 Project Structure

```
InkSlate/
├── InkSlate.xcodeproj
└── InkSlate/
    ├── InkSlateApp.swift      → @main entry point, one WindowGroup
    ├── ContentView.swift      → the list, and the detail screen for one demo
    ├── Demo.swift             → the Demo enum (title, caption, dispatch), the shared
    │                            Palette, and the background fill every demo starts with
    ├── PathDrawings.swift     → paths, winding rules, line attributes, the transform stack
    ├── PaintDrawings.swift    → clipping, gradients, shading, patterns, blend modes, shadows
    ├── ImageDrawings.swift    → raw-byte bitmaps, image masks, glyphs as a clip path, and
    │                            the flip helper that draws a CGImage the right way up
    ├── CGRenderView.swift     → the UIGraphicsImageRenderer wrapper every demo renders through
    ├── Info.plist             → portrait-only iPhone app, no capabilities required
    └── Assets.xcassets        → AccentColor + AppIcon placeholders
```

---

## 🛠️ Step-by-Step Xcode Setup

### Step 1 — Create the iOS App project
File → New → Project → iOS → App. Product Name `InkSlate`, Interface **SwiftUI**, Language
**Swift**. Save it so the `.xcodeproj` sits at `CoreGraphics/InkSlate/`.

### Step 2 — Add the source files
Replace the generated `ContentView.swift` with the one here and drop the other five Swift files
into the `InkSlate/` folder. The project uses Xcode 16+ synchronised folder groups, so there is
no file list to maintain in the project file; adding a demo means adding a case to the `Demo`
enum and a function in one of the drawing files.

### Step 3 — Target settings
- Deployment target: **iOS 26.1**
- Targeted device family: **iPhone only** (`TARGETED_DEVICE_FAMILY = 1`)
- Bundle identifier: `com.hari.InkSlate`
- Signing: Automatic, personal team is fine

### Step 4 — No capabilities, no entitlements, no privacy strings
Core Graphics touches no protected resource. The Info.plist carries only the standard bundle
keys and a portrait-only orientation list, and nothing needs to be enabled in Signing &
Capabilities.

### Step 5 — No frameworks to link
`CoreGraphics`, `CoreText` and `UIKit` are all implicitly available to an iOS app target. The
only `import` worth noting is `CoreText` in `ImageDrawings.swift`, which is there because the
glyph demo needs a `CTLine`; Core Graphics itself cannot turn a string into glyphs.

### Step 6 — Clean and build
Product → Clean Build Folder, then Product → Build. The project builds with zero warnings
against the iOS 26.1 SDK.

---

## ▶️ How to Run

Build to an iPhone (simulator or device). There is one list and one detail screen.

| Control | What it does |
|---|---|
| **A list row** | Renders that demo at 120pt as a thumbnail. All thirteen render when the list first appears, so a slow first frame means a slow drawing function. |
| **Tapping a row** | Pushes the detail screen, which re-renders the same demo at 280pt and shows the explanatory caption below it. |
| **Back** | Returns to the list. Nothing is cached, so each push re-runs the drawing code. |

---

## ✅ How to Verify It's Working

1. **Winding rules**: the two rings should differ. The left one is a solid disc, the right one
   has a hole punched through the middle. If both look the same, the fill rule argument is not
   being passed.
2. **Transform stack**: the six squares should fan out from the centre at increasing angles and
   decreasing sizes, all with the same visual stroke weight. Accelerating rotation or
   compounding shrinkage means a `restoreGState()` is missing.
3. **Clipping**: the stripes must stop at the star's edge, and the star's outline must be drawn
   on top. An outline missing from the picture means the clip was never restored.
4. **Shading**: the ellipse should show three distinct colour bands, not one smooth ramp. A
   smooth ramp means the `CGFunction` callback is not being consulted.
5. **Patterns**: the two blocks use the same cell in different colours. If both come out the
   same colour, the pattern was created as coloured rather than as a stencil.
6. **Shadows**: in the top row each card casts its own shadow onto its neighbour; in the bottom
   row the three overlapping cards cast one shadow as a group. If the bottom row looks like the
   top row, the transparency layer is not wrapping the loop.
7. **Raw bitmap**: the eight-by-eight grid should show hard-edged squares with a visible X
   across it, not a blur. A blur means `interpolationQuality` was not set to `.none`.
8. **Orientation**: the X in the raw bitmap is symmetric, but the background behind it is not.
   Green increases from the top row to the bottom, so the lower half reads greener. If the
   greener half is at the top, `drawUpright` was bypassed.
9. **Glyph clipping**: the word QUARTZ should be filled with a diagonal gradient and read
   left-to-right the right way up. Mirrored text means the flip around the text block is wrong.

---

## 🐛 Troubleshooting

| Problem | Fix |
|---|---|
| A `CGImage` renders upside down | `draw(_:in:)` lays row 0 along the +y edge, and the renderer's context has y pointing down. Flip around the destination rect, as `drawUpright` does. |
| Every shape after the first is rotated or clipped wrongly | An unbalanced `saveGState()` / `restoreGState()` pair. The clip and the CTM both live in the saved state. |
| The dashed line is fine but later strokes are dashed too | The dash pattern is graphics state. Clear it with `setLineDash(phase: 0, lengths: [])`. |
| `CGFunction` callback will not compile with a captured value | The callback is a C function pointer and cannot capture. Pass data through the `info` pointer instead. |
| The stencil pattern paints in the wrong colour, or black | The fill colour space must be set to a pattern space before `setFillPattern`, and the component array must match the base space plus alpha. |
| Text comes out mirrored or upside down | Core Text expects y to point up. Flip the context and set `textMatrix` to `.identity` before `CTLineDraw`. |
| `.font` is unavailable in `ImageDrawings.swift` | That attribute key belongs to UIKit. Use `kCTFontAttributeName as NSAttributedString.Key`. |
| Raw pixel colours look washed out at the edges | The bitmap info says premultiplied but the bytes are not. Scale each colour component by alpha before storing it. |
| A pointer-lifetime crash when building an image by hand | Keep the bytes in an array and scope the pointer to `withUnsafeMutableBytes`. `makeImage()` copies, so nothing needs to outlive the block. |

---

## 📚 What This Demonstrates

| Feature | File |
|---|---|
| Multiple subpaths in one `CGPath`, filled and stroked separately | `PathDrawings.swift:9-32` |
| Nonzero vs even-odd fill rules on identical geometry | `PathDrawings.swift:46`, `50` |
| Line caps, joins and `strokeLineSegments(between:)` | `PathDrawings.swift:54-77` |
| Dash phase and lengths, and clearing them again | `PathDrawings.swift:80`, `84` |
| CTM translate/rotate/scale inside balanced save and restore | `PathDrawings.swift:88-106` |
| Clipping to a path, and restoring the state to undo it | `PaintDrawings.swift:6-37` |
| Axial and radial `CGGradient` with extend options | `PaintDrawings.swift:39-64` |
| `CGShading` driven by a non-capturing `CGFunction` callback | `PaintDrawings.swift:66-100` |
| An uncoloured `CGPattern` painted twice in different colours | `PaintDrawings.swift:102-136` |
| A blend-mode grid over a shared backdrop | `PaintDrawings.swift:138-164` |
| Per-shape shadows against one group shadow in a transparency layer | `PaintDrawings.swift:166-196` |
| A `CGImage` built from hand-written premultiplied bytes | `ImageDrawings.swift:8-55` |
| `interpolationQuality = .none` for nearest-neighbour scaling | `ImageDrawings.swift:47` |
| A grayscale `CGImage` mask used as a stencil for colour and for a gradient | `ImageDrawings.swift:57-103` |
| `setTextDrawingMode(.clip)` with a `CTLine` as a clipping path | `ImageDrawings.swift:105-140` |
| The flip that draws a `CGImage` the way it was authored | `ImageDrawings.swift:142-148` |
| A shared `CGColorSpace` and `CGColor` set, built once | `Demo.swift:109-118` |
| The `UIGraphicsImageRenderer` wrapper every demo renders through | `CGRenderView.swift:20-28` |

This pairs with the Medium article "Core Graphics from the Context Up: Paths, Pixels, PDF, and
the Half iOS Never Ships".
