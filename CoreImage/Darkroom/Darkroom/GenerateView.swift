import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

/// Generator filters: they take no input image and produce one from parameters alone.
struct GenerateView: View {
    enum Kind: String, CaseIterable, Identifiable {
        case qr = "QR", roundedQR = "Rounded QR", aztec = "Aztec", code128 = "Code 128"
        var id: String { rawValue }
    }

    @State private var kind = Kind.qr
    @State private var message = "https://developer.apple.com/documentation/coreimage"
    @State private var correction = "M"
    @State private var nearest = true

    var body: some View {
        let symbol = generate()
        NavigationStack {
            Form {
                Section {
                    RenderedImage(image: symbol.flatMap { Renderer.cgImage(scaled($0)) },
                                  placeholder: "Nothing to encode")
                        .frame(maxWidth: .infinity, minHeight: 220)
                        .padding(.vertical)
                } footer: {
                    if let symbol {
                        Text("The generator's native output is \(Int(symbol.extent.width))×\(Int(symbol.extent.height)) pixels: one pixel per module.")
                    }
                }

                Section("Symbol") {
                    Picker("Type", selection: $kind) {
                        ForEach(Kind.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField("Message", text: $message, axis: .vertical)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if kind == .qr || kind == .roundedQR {
                        Picker("Error correction", selection: $correction) {
                            ForEach(["L", "M", "Q", "H"], id: \.self) { Text($0) }
                        }
                    }
                }

                Section {
                    Toggle("Nearest-neighbour scaling", isOn: $nearest)
                } footer: {
                    Text("Off, the default bilinear sampling smears every module edge when the tiny symbol is enlarged.")
                }
            }
            .navigationTitle("Generate")
        }
    }

    private func generate() -> CIImage? {
        guard !message.isEmpty else { return nil }
        let data = Data(message.utf8)
        switch kind {
        case .qr:
            let filter = CIFilter.qrCodeGenerator()
            filter.message = data
            filter.correctionLevel = correction
            return filter.outputImage
        case .roundedQR:
            let filter = CIFilter.roundedQRCodeGenerator()
            filter.message = data
            filter.correctionLevel = correction
            filter.roundedMarkers = 2
            filter.roundedData = true
            filter.scale = 1
            return filter.outputImage
        case .aztec:
            let filter = CIFilter.aztecCodeGenerator()
            filter.message = data
            filter.correctionLevel = 23
            return filter.outputImage
        case .code128:
            let filter = CIFilter.code128BarcodeGenerator()
            // Code 128 only encodes ASCII; non-ASCII input makes the filter return nil.
            filter.message = Data(message.utf8)
            filter.quietSpace = 7
            filter.barcodeHeight = 32
            return filter.outputImage
        }
    }

    /// Enlarges the symbol to about 600 px wide.
    private func scaled(_ image: CIImage) -> CIImage {
        let factor = (600 / image.extent.width).rounded(.down)
        let sampled = nearest ? image.samplingNearest() : image.samplingLinear()
        return sampled.transformed(by: CGAffineTransform(scaleX: factor, y: factor))
    }
}
