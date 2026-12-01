import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            List(Demo.allCases) { demo in
                NavigationLink(value: demo) {
                    HStack(spacing: 14) {
                        CGRenderView(demo: demo, side: 120)
                            .frame(width: 52, height: 52)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        Text(demo.title)
                    }
                    .padding(.vertical, 2)
                }
            }
            .navigationTitle("InkSlate")
            .navigationDestination(for: Demo.self) { DemoDetailView(demo: $0) }
        }
    }
}

struct DemoDetailView: View {
    let demo: Demo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CGRenderView(demo: demo)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(.quaternary, lineWidth: 1))

                Text(demo.caption)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .navigationTitle(demo.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    ContentView()
}
