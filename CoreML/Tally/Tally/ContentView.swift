import SwiftUI

struct ContentView: View {
    @Environment(ModelStore.self) private var store

    var body: some View {
        TabView {
            Tab("Tag", systemImage: "tag") {
                NavigationStack { TagView() }
            }
            Tab("Forecast", systemImage: "chart.line.uptrend.xyaxis") {
                NavigationStack { ForecastView() }
            }
            Tab("Models", systemImage: "cpu") {
                NavigationStack { ModelInfoView() }
            }
        }
        .overlay {
            if store.isLoading {
                ProgressView("Loading models…")
                    .padding()
                    .background(.regularMaterial, in: .rect(cornerRadius: 12))
            }
        }
    }
}

/// Formats a `Duration` as milliseconds with two decimals, which is the scale every timing in
/// this app lives at.
extension Duration {
    var milliseconds: String {
        let ms = Double(components.seconds) * 1_000 + Double(components.attoseconds) / 1e15
        return String(format: "%.2f ms", ms)
    }
}

#Preview {
    ContentView().environment(ModelStore())
}
