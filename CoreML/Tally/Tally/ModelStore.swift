import CoreML
import NaturalLanguage
import Observation

/// Owns the two Core ML models for the whole app.
///
/// Loading is the expensive step (compiling for the device, allocating buffers), so it happens once
/// per configuration and every screen shares the same instances. Changing `computeUnits` builds a
/// new `MLModelConfiguration` and reloads, because a loaded model's configuration is fixed.
@Observable
final class ModelStore {
    private(set) var tagger: ExpenseTagger?
    private(set) var forecaster: SpendForecaster?

    /// The same compiled text classifier, opened through Natural Language. Core ML's output for
    /// this model is a bare label; `NLModel` can also report per-class probabilities.
    private(set) var taggerHypotheses: NLModel?

    private(set) var isLoading = false
    private(set) var loadTime: Duration?
    private(set) var loadError: String?

    var computeUnits: MLComputeUnits = .all {
        didSet {
            guard computeUnits != oldValue else { return }
            Task { await load() }
        }
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        let configuration = MLModelConfiguration()
        configuration.computeUnits = computeUnits
        configuration.modelDisplayName = "Tally"

        let clock = ContinuousClock()
        let start = clock.now
        do {
            // The Xcode-generated classes expose an async `load(configuration:)` that wraps
            // `MLModel.load(contentsOf:configuration:)` and the bundled `.mlmodelc` URL.
            async let tagger = ExpenseTagger.load(configuration: configuration)
            async let forecaster = SpendForecaster.load(configuration: configuration)
            let (loadedTagger, loadedForecaster) = try await (tagger, forecaster)

            self.tagger = loadedTagger
            self.forecaster = loadedForecaster
            self.taggerHypotheses = try NLModel(mlModel: loadedTagger.model)
            loadTime = clock.now - start
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }
}

extension MLComputeUnits {
    static let choices: [MLComputeUnits] = [.all, .cpuAndNeuralEngine, .cpuAndGPU, .cpuOnly]

    var label: String {
        switch self {
        case .all: "All"
        case .cpuAndNeuralEngine: "CPU + Neural Engine"
        case .cpuAndGPU: "CPU + GPU"
        case .cpuOnly: "CPU only"
        @unknown default: "Unknown"
        }
    }
}
