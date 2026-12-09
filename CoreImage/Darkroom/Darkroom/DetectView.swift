import CoreImage
import PhotosUI
import SwiftUI

/// CIDetector on the photo picked in the Edit tab: faces and rectangles.
struct DetectView: View {
    @Environment(PhotoModel.self) private var model
    @State private var detector = DetectorKind.face

    enum DetectorKind: String, CaseIterable, Identifiable {
        case face = "Faces", rectangle = "Rectangles"
        var id: String { rawValue }
        var type: String { self == .face ? CIDetectorTypeFace : CIDetectorTypeRectangle }
    }

    struct Hit: Identifiable {
        let id = UUID()
        let bounds: CGRect   // Core Image coordinates: origin bottom-left
        let note: String
    }

    var body: some View {
        @Bindable var model = model
        let hits = detect()

        NavigationStack {
            Form {
                Section {
                    overlay(hits: hits)
                } footer: {
                    Text(hits.isEmpty ? "No features found." : hits.map(\.note).joined(separator: "\n"))
                }
                Section {
                    Picker("Detector", selection: $detector) {
                        ForEach(DetectorKind.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text("Feature bounds come back with a bottom-left origin and are flipped before drawing.")
                }
            }
            .navigationTitle("Detect")
            .toolbar {
                PhotosPicker(selection: $model.pickerItem, matching: .images) {
                    Label("Pick photo", systemImage: "photo.badge.plus")
                }
            }
        }
    }

    private func detect() -> [Hit] {
        guard let image = model.preview,
              let detector = CIDetector(ofType: detector.type, context: Renderer.context,
                                        options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
        else { return [] }

        let features = detector.features(in: image, options: [CIDetectorSmile: true,
                                                              CIDetectorEyeBlink: true])
        return features.enumerated().map { index, feature in
            if let face = feature as? CIFaceFeature {
                var parts = ["Face \(index + 1)"]
                if face.hasSmile { parts.append("smiling") }
                if face.leftEyeClosed || face.rightEyeClosed { parts.append("blinking") }
                return Hit(bounds: face.bounds, note: parts.joined(separator: ", "))
            }
            return Hit(bounds: feature.bounds, note: "Rectangle \(index + 1)")
        }
    }

    @ViewBuilder
    private func overlay(hits: [Hit]) -> some View {
        if let source = model.previewSource, let extent = model.preview?.extent {
            Image(decorative: source, scale: 1)
                .resizable()
                .scaledToFit()
                .overlay {
                    GeometryReader { proxy in
                        let scale = proxy.size.width / extent.width
                        ForEach(hits) { hit in
                            // Flip y: Core Image measures from the bottom, SwiftUI from the top.
                            let flipped = CGRect(x: hit.bounds.minX * scale,
                                                 y: (extent.height - hit.bounds.maxY) * scale,
                                                 width: hit.bounds.width * scale,
                                                 height: hit.bounds.height * scale)
                            Rectangle()
                                .stroke(.yellow, lineWidth: 3)
                                .frame(width: flipped.width, height: flipped.height)
                                .position(x: flipped.midX, y: flipped.midY)
                        }
                    }
                }
        } else {
            RenderedImage(image: nil)
        }
    }
}
