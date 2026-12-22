import CoreML
import SwiftUI

/// What a loaded model says about itself (`MLModelDescription`), which compute units it was
/// configured with, and what Core ML errors look like when the input is wrong.
struct ModelInfoView: View {
    @Environment(ModelStore.self) private var store
    @State private var errorReport: String?

    var body: some View {
        @Bindable var store = store

        Form {
            Section {
                Picker("Compute units", selection: $store.computeUnits) {
                    ForEach(MLComputeUnits.choices, id: \.self) { units in
                        Text(units.label).tag(units)
                    }
                }
                if let loadTime = store.loadTime {
                    LabeledContent("Load time (both models)", value: loadTime.milliseconds)
                }
                if let loadError = store.loadError {
                    Text(loadError).foregroundStyle(.red)
                }
            } header: {
                Text("Configuration")
            } footer: {
                Text("Changing this reloads both models. Neither one is a neural network, so Core ML runs them on the CPU whatever you pick.")
            }

            Section("Devices on this iPhone") {
                ForEach(Array(MLModel.availableComputeDevices.enumerated()), id: \.offset) { _, device in
                    Text(describe(device))
                }
            }

            if let model = store.tagger?.model {
                DescriptionSection(title: "ExpenseTagger", description: model.modelDescription)
            }
            if let model = store.forecaster?.model {
                DescriptionSection(title: "SpendForecaster", description: model.modelDescription)
            }

            Section {
                Button("Category the model never saw") {
                    Task { await breakIt(["category": "Pets", "threeMonthsAgo": 900.0, "twoMonthsAgo": 1_100.0, "lastMonth": 1_000.0, "transactions": 4]) }
                }
                Button("Text where a number goes") {
                    Task { await breakIt(["category": "Dining", "threeMonthsAgo": "lots", "twoMonthsAgo": 6_500.0, "lastMonth": 7_200.0, "transactions": 20]) }
                }
                Button("Missing inputs") {
                    Task { await breakIt(["category": "Dining"]) }
                }
                if let errorReport {
                    Text(errorReport)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                }
            } header: {
                Text("Break it on purpose")
            } footer: {
                Text("All three come back as MLModelError code 0 (generic), with a message about the pipeline rather than the input you got wrong.")
            }
        }
        .navigationTitle("Models")
    }

    private func breakIt(_ dictionary: [String: Any]) async {
        guard let model = store.forecaster?.model else { return }
        do {
            let input = try MLDictionaryFeatureProvider(dictionary: dictionary)
            let output = try await model.prediction(from: input)
            errorReport = "No error. nextMonth = \(output.featureValue(for: "nextMonth")?.doubleValue ?? .nan)"
        } catch let error as NSError {
            errorReport = "\(error.domain) code \(error.code)\n\(error.localizedDescription)"
        }
    }

    private func describe(_ device: MLComputeDevice) -> String {
        switch device {
        case .cpu: "CPU"
        case .gpu(let gpu): "GPU: \(gpu.metalDevice.name)"
        case .neuralEngine(let ane): "Neural Engine: \(ane.totalCoreCount) cores"
        @unknown default: "Unknown device"
        }
    }
}

private struct DescriptionSection: View {
    let title: String
    let description: MLModelDescription

    var body: some View {
        Section(title) {
            if let summary = description.metadata[.description] as? String {
                Text(summary).font(.callout)
            }
            ForEach(description.inputDescriptionsByName.keys.sorted(), id: \.self) { name in
                LabeledContent("in: \(name)", value: typeName(description.inputDescriptionsByName[name]?.type))
            }
            ForEach(description.outputDescriptionsByName.keys.sorted(), id: \.self) { name in
                LabeledContent("out: \(name)", value: typeName(description.outputDescriptionsByName[name]?.type))
            }
            if let labels = description.classLabels as? [String] {
                LabeledContent("Class labels", value: labels.sorted().joined(separator: ", "))
            }
            LabeledContent("Probabilities output", value: description.predictedProbabilitiesName ?? "none")
            if let version = description.metadata[.versionString] as? String {
                LabeledContent("Version", value: version)
            }
            if let author = description.metadata[.author] as? String {
                LabeledContent("Author", value: author)
            }
            if let extra = description.metadata[.creatorDefinedKey] as? [String: String] {
                ForEach(extra.keys.sorted(), id: \.self) { key in
                    LabeledContent(key, value: extra[key] ?? "")
                }
            }
        }
    }

    private func typeName(_ type: MLFeatureType?) -> String {
        switch type {
        case .int64: "Int64"
        case .double: "Double"
        case .string: "String"
        case .image: "Image"
        case .multiArray: "MultiArray"
        case .dictionary: "Dictionary"
        case .sequence: "Sequence"
        case .state: "State"
        default: "Invalid"
        }
    }
}
