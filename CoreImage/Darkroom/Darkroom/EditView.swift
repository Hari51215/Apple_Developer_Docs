import PhotosUI
import SwiftUI

struct EditView: View {
    @Environment(PhotoModel.self) private var model
    @State private var showOriginal = false

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            Form {
                Section {
                    RenderedImage(image: showOriginal ? model.previewSource : model.rendered)
                        .frame(maxWidth: .infinity, minHeight: 240)
                        .background(Color(white: 0.5))
                        .onLongPressGesture(minimumDuration: 0.05, perform: {}) { pressing in
                            showOriginal = pressing
                        }
                } footer: {
                    Text(model.status ?? "Press and hold the photo to see the original. The grey backdrop shows where the image is transparent.")
                }

                Section("Global adjustments") {
                    Toggle("Auto enhance", isOn: $model.settings.autoEnhance)
                    slider("Exposure", value: $model.settings.exposure, in: -2...2)
                    slider("Vibrance", value: $model.settings.vibrance, in: -1...1)
                    Picker("Look", selection: $model.settings.look) {
                        ForEach(EditSettings.Look.allCases) { Text($0.rawValue).tag($0) }
                    }
                }

                Section {
                    slider("Duotone", value: $model.settings.duotone, in: 0...1)
                } header: {
                    Text("Custom Metal kernel")
                } footer: {
                    Text("A [[stitchable]] color kernel wrapped in a CIFilter subclass.")
                }

                Section {
                    slider("Blur radius", value: $model.settings.blurRadius, in: 0...40)
                    Toggle("Clamp edges before blurring", isOn: $model.settings.clampBeforeBlur)
                    slider("Vignette", value: $model.settings.vignette, in: 0...2)
                } header: {
                    Text("Neighbourhood filters")
                } footer: {
                    Text("Turn clamping off with a large radius to watch the edges fade into the grey.")
                }

                Section {
                    Button("Reset") { model.settings = EditSettings() }
                    Button("Save full size to Photos") { Task { await model.save() } }
                        .disabled(model.preview == nil)
                }
            }
            .navigationTitle("Darkroom")
            .toolbar {
                PhotosPicker(selection: $model.pickerItem, matching: .images) {
                    Label("Pick photo", systemImage: "photo.badge.plus")
                }
            }
        }
    }

    private func slider(_ title: String, value: Binding<Float>, in range: ClosedRange<Float>) -> some View {
        VStack(alignment: .leading) {
            LabeledContent(title, value: value.wrappedValue, format: .number.precision(.fractionLength(2)))
            Slider(value: value, in: range)
        }
    }
}
