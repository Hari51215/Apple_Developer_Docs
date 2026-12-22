# Tally — Core ML Sample Project

A three-tab iPhone app built around two small models trained with Create ML: **ExpenseTagger**, a
text classifier that tags a spending note with one of seven categories, and **SpendForecaster**, a
boosted-tree regressor that estimates next month's spend in a category from the previous three
months. The app covers Core ML's core prediction path: Xcode-generated model classes, model
configuration and compute units, async loading and prediction, the generic `MLFeatureProvider` API,
batch prediction, `MLModelDescription`, and what Core ML errors look like.

The app is intentionally narrower than the article. `MLTensor`, `MLState`, multi-function models,
`MLComputePlan`, on-device updates, encryption and runtime compilation are covered in prose there.
Most of them need a neural network or ML program that Create ML can't produce (stateful models,
updatable models, compute plans), so a demo would mean shipping someone else's converted model.

---

## 📁 Project Structure

```
Tally/
├── Tally.xcodeproj
├── Tally/
│   ├── TallyApp.swift        → @main entry point; owns the ModelStore and loads models on launch
│   ├── ContentView.swift     → TabView (Tag / Forecast / Models) + Duration formatting helper
│   ├── ModelStore.swift      → loads both models once per MLModelConfiguration; compute-units
│   │                           setting; wraps the tagger in NLModel for probabilities
│   ├── TagView.swift         → typed async prediction with ExpenseTaggerInput; shows the label,
│   │                           top-3 probabilities, and flags tie-break "guesses"
│   ├── ForecastView.swift    → MLDictionaryFeatureProvider + MLArrayBatchProvider batch call vs
│   │                           seven typed async calls, with timings
│   ├── ModelInfoView.swift   → MLModelDescription viewer, availableComputeDevices, compute-units
│   │                           picker, and deliberately bad inputs to show MLModelError
│   ├── Models/
│   │   ├── ExpenseTagger.mlmodel    (7.5 KB, MaxEnt text classifier)
│   │   └── SpendForecaster.mlmodel  (112 KB, boosted tree regressor pipeline)
│   ├── Info.plist            → portrait-only, no privacy keys needed
│   └── Assets.xcassets       → AccentColor + AppIcon placeholders
└── Training/
    ├── train.swift           → Create ML script that generates both datasets and trains both models
    ├── expenses.json         → 840 synthetic expense notes (generated)
    └── forecast.csv          → 1,200 synthetic monthly-spend rows (generated)
```

---

## 🛠️ Step-by-Step Xcode Setup

The project is already set up. These are the steps to recreate it from scratch.

### Step 1 — Create the iOS App project
File → New → Project → iOS → App. Product Name `Tally`, Interface **SwiftUI**, Language **Swift**.
Save it so the `.xcodeproj` sits at `CoreML/Tally/`.

### Step 2 — Add the source files and models
Replace the generated `ContentView.swift` and `TallyApp.swift`, and drop the remaining files and the
`Models/` folder into the `Tally/` folder. The project uses Xcode 16+ synchronised folder groups, so
each `.mlmodel` is picked up automatically. Xcode compiles it to `.mlmodelc` in the app bundle and
generates the `ExpenseTagger` / `SpendForecaster` Swift classes (plus their `…Input` / `…Output`
classes) at build time. No generated file is checked in.

To look at a model, click the `.mlmodel` in the navigator. The **General** tab shows its inputs,
outputs and metadata. **Preview** lets you type a note and see the predicted label. **Performance**
generates a report on a connected device.

### Step 3 — Target settings
- Deployment target: **iOS 26.1** (the async `prediction(input:)` needs iOS 17, and nothing here
  needs more than 18, but this repo targets the current SDK)
- Targeted device family: **iPhone only**
- Bundle identifier: `com.hari.Tally`
- Signing: Automatic, a personal (free) team is fine. No capabilities or entitlements are needed.
- Build settings kept from the template: `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, so the
  generated model classes are main-actor isolated too. That's fine here because Core ML's async
  prediction does its work off the main thread internally.

### Step 4 — No Info.plist keys
Core ML runs on-device and needs no permission. The `Info.plist` only sets portrait orientation.

### Step 5 — (Optional) Retrain the models
Training runs on the Mac, not in the app:

```
cd CoreML/Tally/Training
swift train.swift
```

The script uses the Create ML framework (macOS only). It regenerates `expenses.json` and
`forecast.csv` from hand-written phrase lists with a fixed seed, trains both models, writes them
into `Tally/Models/` with author/version metadata, and prints accuracy and error figures. The whole
run takes about 5 seconds. Last run:

```
ExpenseTagger: 840 rows, trained in 0.055 seconds
  validation accuracy: 100.0%
  test accuracy:       98.2%
  hand-written held-out accuracy: 15/28
SpendForecaster: 1200 rows, trained in 0.11 seconds
  test RMSE:   1011
  naive last-month RMSE: 1259
```

The 15/28 line is the honest one. The random test split shares merchants with the training data;
the 28 held-out notes in the script use merchants and words the generator never produces.

---

## ▶️ Build & Run

- **Simulator:** pick any iPhone simulator and Run. Everything works there; both models are tiny
  and run on the CPU, so the simulator behaves like a device for this app.
- **Device:** select your iPhone, let automatic signing create a profile for `com.hari.Tally`, and
  Run. On a free team the first launch needs *Settings → General → VPN & Device Management → trust
  the developer*.
- **Command line (build only):**
  ```
  xcodebuild -project Tally.xcodeproj -scheme Tally -destination 'generic/platform=iOS Simulator' build
  ```

### Things to try
1. **Tag** → tap "Swiggy biryani", "uber to office", then "zzzz". The last one shows every category
   at 14% and an orange warning, while Core ML's own output still names a category.
2. **Tag** → type something the model has never seen ("Hathway internet") and compare.
3. **Forecast** → run both buttons and compare the timings. Batch and one-by-one are close because
   a tree ensemble on the CPU has almost no per-call overhead.
4. **Models** → switch compute units. Both models reload; prediction speed doesn't change, because
   neither model is a neural network.
5. **Models** → "Break it on purpose". All three bad inputs return `com.apple.CoreML` code 0 with a
   message about a pipeline stage rather than the input you got wrong.

---

## 🔍 What This Demonstrates

| Feature | Where |
|---|---|
| Async model loading via the generated `load(configuration:)`, both models in parallel | `ModelStore.swift` → `load()` |
| `MLModelConfiguration` with `computeUnits` and `modelDisplayName`; reload on change | `ModelStore.swift` → `computeUnits` / `load()` |
| Wrapping a Core ML text classifier in `NLModel(mlModel:)` to get class probabilities | `ModelStore.swift` → `load()` |
| Typed input/output classes + async `prediction(input:)` | `TagView.swift` → `tag()` |
| Detecting a tie-break "guess" from flat probabilities | `TagView.swift` → `tag()` (`isGuess`) |
| `MLDictionaryFeatureProvider` built from a Swift struct | `ForecastView.swift` → `CategoryHistory.featureProvider()` |
| `MLArrayBatchProvider` + `MLModel.predictions(from:options:)` batch call | `ForecastView.swift` → `forecastBatch()` |
| Typed async predictions in a loop, timed against the batch | `ForecastView.swift` → `forecastOneByOne()` |
| `MLModelDescription`: inputs, outputs, `classLabels`, `predictedProbabilitiesName`, metadata | `ModelInfoView.swift` → `DescriptionSection` |
| `MLModel.availableComputeDevices` and the `MLComputeDevice` enum | `ModelInfoView.swift` → `describe(_:)` |
| `MLModelError` from unknown categories, wrong types and missing features | `ModelInfoView.swift` → `breakIt(_:)` |
| Training a text classifier and a boosted tree regressor with Create ML, with metadata | `Training/train.swift` |

---

## 🧯 Troubleshooting

| Problem | Fix |
|---|---|
| `Cannot find 'ExpenseTagger' in scope` | The `.mlmodel` isn't in the target. Check it's inside the `Tally/` folder (synchronised group) and that its Target Membership box is ticked. Build once; the class is generated at build time. |
| Generated class missing after renaming the model | The class name comes from the file name. Rename the file, clean the build folder (⇧⌘K), and build. |
| Every note gets the same category | Expected for words the model never saw: all seven classes score 1/7 and the label is a tie-break. Retrain with more varied phrases in `train.swift`. |
| `Failed to evaluate model 0 in pipeline` | The forecaster got a category it wasn't trained on. Only the seven category names in `CategoryHistory.sample` are valid. |
| `Failed to evaluate model 1 in pipeline` | A numeric input is missing or isn't a number. Check names and types against the Models tab. |
| `swift train.swift` fails with `no such module 'CreateML'` | Create ML is macOS-only. Run the script on a Mac with Xcode installed, not in an iOS target. |
| Device build: "No profiles for 'com.hari.Tally' were found" | Open the project in Xcode once with your iPhone selected so automatic signing can create the profile, or change the bundle identifier to something unique to your team. |
| "Untrusted Developer" on launch | Settings → General → VPN & Device Management → trust your Apple ID. |

---

_This pairs with the Medium article "Core ML From the Model File Up: What Happens Between a .mlmodel
and a Prediction"._
