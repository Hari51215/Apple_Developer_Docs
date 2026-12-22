import CoreML
import SwiftUI

/// One category's recent history, in rupees.
struct CategoryHistory: Identifiable {
    let category: String
    var threeMonthsAgo: Double
    var twoMonthsAgo: Double
    var lastMonth: Double
    var transactions: Int

    var id: String { category }

    static let sample: [CategoryHistory] = [
        .init(category: "Groceries", threeMonthsAgo: 8_400, twoMonthsAgo: 9_100, lastMonth: 9_600, transactions: 19),
        .init(category: "Dining", threeMonthsAgo: 5_200, twoMonthsAgo: 6_900, lastMonth: 7_800, transactions: 24),
        .init(category: "Transport", threeMonthsAgo: 3_900, twoMonthsAgo: 4_100, lastMonth: 3_700, transactions: 31),
        .init(category: "Bills", threeMonthsAgo: 12_300, twoMonthsAgo: 12_300, lastMonth: 12_650, transactions: 6),
        .init(category: "Shopping", threeMonthsAgo: 2_100, twoMonthsAgo: 11_800, lastMonth: 4_300, transactions: 5),
        .init(category: "Health", threeMonthsAgo: 900, twoMonthsAgo: 4_500, lastMonth: 1_200, transactions: 3),
        .init(category: "Entertainment", threeMonthsAgo: 1_500, twoMonthsAgo: 1_650, lastMonth: 2_400, transactions: 6),
    ]

    /// The untyped form of the same row: a dictionary-backed `MLFeatureProvider`, keyed by the
    /// model's input names. Swift numbers bridge to `NSNumber`, which Core ML converts to the
    /// declared feature type (Double or Int64).
    func featureProvider() throws -> MLDictionaryFeatureProvider {
        try MLDictionaryFeatureProvider(dictionary: [
            "category": category,
            "threeMonthsAgo": threeMonthsAgo,
            "twoMonthsAgo": twoMonthsAgo,
            "lastMonth": lastMonth,
            "transactions": transactions,
        ])
    }
}

/// Batch prediction through the generic `MLModel` API: an `MLArrayBatchProvider` in, an
/// `MLBatchProvider` out, with outputs read back by feature name.
struct ForecastView: View {
    @Environment(ModelStore.self) private var store

    @State private var history = CategoryHistory.sample
    @State private var forecasts: [String: Double] = [:]
    @State private var batchTime: Duration?
    @State private var loopTime: Duration?
    @State private var errorText: String?

    var body: some View {
        List {
            Section {
                ForEach(history) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(row.category).font(.headline)
                            Spacer()
                            if let next = forecasts[row.category] {
                                Text(next, format: .currency(code: "INR").precision(.fractionLength(0)))
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(next > row.lastMonth ? .red : .green)
                            }
                        }
                        Text("\(rupees(row.threeMonthsAgo)) → \(rupees(row.twoMonthsAgo)) → \(rupees(row.lastMonth)) · \(row.transactions) txns")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("Red means the model expects more than last month. The data it learned from is synthetic.")
            }

            Section {
                Button("Forecast all 7 (one batch call)") { forecastBatch() }
                Button("Forecast all 7 (seven async calls)") { Task { await forecastOneByOne() } }
                Button("Shuffle history") { shuffle() }
            }
            .disabled(store.forecaster == nil)

            Section("Timing") {
                if let batchTime { LabeledContent("Batch", value: batchTime.milliseconds) }
                if let loopTime { LabeledContent("One by one", value: loopTime.milliseconds) }
            }

            if let errorText {
                Section("Error") { Text(errorText).foregroundStyle(.red) }
            }
        }
        .navigationTitle("Next month")
    }

    private func forecastBatch() {
        guard let model = store.forecaster?.model else { return }
        let clock = ContinuousClock()
        let start = clock.now
        do {
            let inputs = try history.map { try $0.featureProvider() }
            let batch = MLArrayBatchProvider(array: inputs)
            let outputs = try model.predictions(from: batch, options: MLPredictionOptions())

            var result: [String: Double] = [:]
            for index in 0..<outputs.count {
                let value = outputs.features(at: index).featureValue(for: "nextMonth")?.doubleValue
                result[history[index].category] = value
            }
            batchTime = clock.now - start
            forecasts = result
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func forecastOneByOne() async {
        guard let forecaster = store.forecaster else { return }
        let clock = ContinuousClock()
        let start = clock.now
        do {
            var result: [String: Double] = [:]
            for row in history {
                // The typed path again, for contrast with the dictionary provider above.
                let input = SpendForecasterInput(
                    category: row.category,
                    threeMonthsAgo: row.threeMonthsAgo,
                    twoMonthsAgo: row.twoMonthsAgo,
                    lastMonth: row.lastMonth,
                    transactions: Int64(row.transactions))
                result[row.category] = try await forecaster.prediction(input: input).nextMonth
            }
            loopTime = clock.now - start
            forecasts = result
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func shuffle() {
        history = history.map { row in
            var row = row
            let scale = Double.random(in: 0.6...1.5)
            row.threeMonthsAgo = (row.threeMonthsAgo * scale * .random(in: 0.8...1.2)).rounded()
            row.twoMonthsAgo = (row.twoMonthsAgo * scale * .random(in: 0.8...1.2)).rounded()
            row.lastMonth = (row.lastMonth * scale * .random(in: 0.8...1.2)).rounded()
            row.transactions = max(1, Int(Double(row.transactions) * scale))
            return row
        }
        forecasts = [:]
    }

    private func rupees(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0)))
    }
}
