import CoreImage
import Observation
import Photos
import PhotosUI
import SwiftUI

/// The picked photo, shared by the Edit and Detect tabs.
@Observable
final class PhotoModel {
    /// Full resolution, used only when exporting.
    private(set) var original: CIImage?
    /// About 1600 px on the long side; every slider move re-renders this one.
    private(set) var preview: CIImage?
    private(set) var previewSource: CGImage?

    var settings = EditSettings() { didSet { renderPreview() } }
    private(set) var rendered: CGImage?
    private(set) var status: String?

    var pickerItem: PhotosPickerItem? {
        didSet { Task { await load(pickerItem) } }
    }

    private func load(_ item: PhotosPickerItem?) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self) else { return }
        // Photos stores most pictures sideways plus an EXIF orientation tag. Without this
        // option the CIImage keeps the raw sensor orientation and the photo shows up rotated.
        guard let image = CIImage(data: data, options: [.applyOrientationProperty: true]) else {
            status = "Core Image could not decode that file."
            return
        }
        original = image
        preview = Renderer.downsampled(image, maxSide: 1600)
        previewSource = preview.flatMap(Renderer.cgImage)
        status = nil
        renderPreview()
    }

    private func renderPreview() {
        guard let preview else { return }
        rendered = Renderer.cgImage(FilterPipeline.apply(settings, to: preview))
    }

    /// Runs the same recipe on the full-resolution image and writes HEIF data to Photos.
    func save() async {
        guard let original else { return }
        guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else {
            status = "Allow \"Add Photos Only\" access in Settings to save."
            return
        }
        let output = FilterPipeline.apply(settings, to: original)
        let colorSpace = original.colorSpace ?? CGColorSpace(name: CGColorSpace.displayP3)!
        guard let heif = Renderer.context.heifRepresentation(of: output, format: .RGBA8,
                                                             colorSpace: colorSpace) else {
            status = "Rendering the full-size image failed."
            return
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: heif, options: nil)
            }
            status = "Saved \(Int(output.extent.width))×\(Int(output.extent.height)) HEIF to Photos."
        } catch {
            status = "Save failed: \(error.localizedDescription)"
        }
    }
}
