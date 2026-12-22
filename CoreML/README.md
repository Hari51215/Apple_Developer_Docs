# Core ML

Medium article: [Core ML From the Model File Up: What Happens Between a .mlmodel and a Prediction](https://hari51215.medium.com/core-ml-from-the-model-file-up-what-happens-between-a-mlmodel-and-a-prediction-794aeb8c8eb0)

Sample app: [`Tally/`](./Tally/). It's a three-tab SwiftUI app (Tag, Forecast, Models) around two
models trained with Create ML for this topic: a MaxEnt text classifier that tags expense notes and a
boosted-tree regressor that forecasts next month's spend. It covers the core prediction path
(generated classes, configuration and compute units, async load and prediction, feature providers,
batch prediction, model descriptions, errors). The article covers the rest of the framework in prose:
`MLMultiArray` / `MLShapedArray` / `MLTensor`, image inputs and Vision, `MLState`, multi-function
models and `MLModelAsset`, `MLComputePlan` and `MLModelStructure`, `MLUpdateTask`, custom layers and
models, compression, encryption, runtime compilation, the retired `MLModelCollection`, and
`MLModelError`. The training script and generated datasets are in `Tally/Training/`.

Verification notes: API claims were checked against the iOS 26.1 SDK (all Core ML headers,
`CoreML.apinotes` and the Swift interface) on Xcode 26.1 (17B55), and against Apple's documentation
JSON. All seven iOS Swift listings typecheck under `-swift-version 6` for `arm64-apple-ios26.1`, and
the Create ML listing typechecks for macOS. Behavioural numbers come from short Swift programs run
against Core ML and Create ML on macOS 26.7.1 (M2 Pro):

- MaxEnt tagger: 840 synthetic notes, trained in 55 ms, 7.5 KB. 100% validation and 98.2% test
  accuracy, but 15/28 on hand-written notes with unseen merchants (16/28 for the exported Core ML
  file, four of them tie-breaks). BERT transfer learning: 40 s, 10/28. Dynamic embedding: 23 s, 12/28.
- Unknown input ("zzzz", "", "Uniqlo jacket") scores 1/7 = 0.14 for every class through `NLModel`.
  Core ML's output has only `label`; `predictedProbabilitiesName` is nil.
- Boosted tree regressor: 1,200 rows, test RMSE ₹1,011 vs ₹1,259 for "next month = last month".
  Exported as a three-model pipeline (`model0`–`model2` in the `.mlmodelc`).
- Compile times 14 ms / 9 ms; loads 0.8–2 ms; predictions 0.02–0.04 ms, with no difference across
  compute units. A batch of 7 took 0.15 ms vs 0.16 ms for 7 single calls.
- `MLComputePlan` fails for both models ("model is not supported"). `MLModelStructure` reports the
  tagger as `.unsupported` and the forecaster as `.pipeline` with 3 sub-models.
- Unknown category, wrong-typed and missing inputs all return `MLModelError` code 0 with "Failed to
  evaluate model N in pipeline". Ints passed for Double inputs are accepted.
- `MLDictionaryFeatureProvider` accepts a raw `MLShapedArray` without throwing and stores it as
  feature type 0 (invalid). Wrapping it in `MLFeatureValue(shapedArray:)` gives type 5 (multi-array).
- `MLModelAsset(specification:)` loads from in-memory bytes; `functionNames` is `[]` for a
  single-function model. Cancelling a task looping on async predictions threw Swift's
  `CancellationError`, not `MLModelError.predictionCancelled`.

Findings from comparing headers against documentation: iOS 26's Core ML additions are only the Int8
`MLMultiArray`/`MLShapedArray` scalar type and four scalar overloads of `pointwiseMin`/`pointwiseMax`.
The `pointwiseMax` doc abstract says "minimum". The header deprecates `MLMultiArray.dataPointer`,
while the Swift overlay's deprecation message on `UnsafeMutableBufferPointer(_:)` points back to
`.dataPointer`. `MLModelCollection` is deprecated at iOS 17.4 and its Swift wrappers are unavailable
on every platform. `newState` is Swift-unavailable in favour of `makeState()`. `compileModel` is
unavailable on watchOS. `MLUpdateTask` has no watchOS availability at class level although two
initializers claim watchOS 7. `MLModelError` has no code 2. The "Downloading and Compiling" article
still uses the to-be-deprecated synchronous `compileModel(at:)` and fuses two lines into
`lastPathComponentlet`; the sequence-inputs article misspells `lstm_c_out` as `lsth_c_out`.

Build: Tally builds for `generic/platform=iOS Simulator` and `generic/platform=iOS` (unsigned) with
zero Swift warnings. It hasn't been run here; test it on the iPhone.

Style pass: 3,896 words, ~14.7 minutes at 265 wpm (inside the 7–15 minute window). 15 H2 sections,
0 em-dashes, 0 counted intensifiers, no tables, subtitle 136 characters.
