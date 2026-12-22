import CoreML
import NaturalLanguage
import SwiftUI

/// Typed prediction path: the Xcode-generated `ExpenseTaggerInput` / `ExpenseTaggerOutput`
/// classes, called through the async `prediction(input:)` overload.
struct TagView: View {
    @Environment(ModelStore.self) private var store

    @State private var note = ""
    @State private var result: TagResult?
    @State private var errorText: String?

    private let samples = [
        "Swiggy biryani", "uber to office", "Airtel postpaid", "BigBasket veggies",
        "Apollo Pharmacy", "PVR movie tickets", "Uniqlo jacket", "zzzz",
    ]

    var body: some View {
        Form {
            Section {
                TextField("What did you spend on?", text: $note)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { Task { await tag() } }
                Button("Tag it") { Task { await tag() } }
                    .disabled(note.trimmingCharacters(in: .whitespaces).isEmpty || store.tagger == nil)
            } footer: {
                Text("Runs ExpenseTagger, a 7.5 KB text classifier trained with Create ML.")
            }

            Section("Try one") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(samples, id: \.self) { sample in
                            Button(sample) {
                                note = sample
                                Task { await tag() }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }

            if let result {
                Section("Core ML says") {
                    LabeledContent("Category", value: result.label)
                    LabeledContent("Prediction time", value: result.time.milliseconds)
                }

                Section {
                    ForEach(result.hypotheses, id: \.label) { hypothesis in
                        LabeledContent(hypothesis.label) {
                            Text(hypothesis.probability, format: .percent.precision(.fractionLength(0)))
                                .monospacedDigit()
                        }
                    }
                } header: {
                    Text("What the label hides")
                } footer: {
                    if result.isGuess {
                        Text("Every category scored the same. None of these words were in the training data, so the label above is a tie-break, not a prediction.")
                            .foregroundStyle(.orange)
                    } else {
                        Text("Probabilities come from NLModel wrapping the same compiled model. The Core ML output only carries the winning label.")
                    }
                }
            }

            if let errorText {
                Section("Error") { Text(errorText).foregroundStyle(.red) }
            }
        }
        .navigationTitle("Tag an expense")
    }

    private func tag() async {
        let text = note.trimmingCharacters(in: .whitespaces)
        guard let tagger = store.tagger, !text.isEmpty else { return }

        let clock = ContinuousClock()
        let start = clock.now
        do {
            let output = try await tagger.prediction(input: ExpenseTaggerInput(text: text))
            let elapsed = clock.now - start

            let scores = store.taggerHypotheses?
                .predictedLabelHypotheses(for: text, maximumCount: 7) ?? [:]
            let hypotheses = scores
                .map { Hypothesis(label: $0.key, probability: $0.value) }
                .sorted { $0.probability > $1.probability }
            let spread = (hypotheses.first?.probability ?? 0) - (hypotheses.last?.probability ?? 0)

            result = TagResult(
                label: output.label,
                time: elapsed,
                hypotheses: Array(hypotheses.prefix(3)),
                isGuess: hypotheses.count > 1 && spread < 0.01)
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}

private struct Hypothesis {
    let label: String
    let probability: Double
}

private struct TagResult {
    let label: String
    let time: Duration
    let hypotheses: [Hypothesis]
    let isGuess: Bool
}
