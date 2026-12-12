import CoreLocation
import CoreLocationUI
import SwiftUI

struct ContentView: View {
    @Environment(LocationModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            List {
                permissionSection
                actionSection
                if let location = model.latest {
                    ReadoutSection(location: location, model: model)
                }
                if !model.notes.isEmpty {
                    Section("What the last update said") {
                        ForEach(model.notes, id: \.self) { Text($0) }
                    }
                }
                if let error = model.lastError {
                    Section("Error") {
                        Text(error).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Pinpoint")
        }
        // Authorization can change in Settings while the app is in the
        // background. Re-read it whenever we come back.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refreshAuthorization() }
        }
    }

    private var permissionSection: some View {
        Section("Permission") {
            LabeledContent("Access", value: model.authorization.label)
            LabeledContent("Accuracy", value: model.accuracy.label)

            if model.authorization == .denied || model.authorization == .restricted {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            } else if model.accuracy == .reducedAccuracy,
                      model.authorization == .authorizedWhenInUse || model.authorization == .authorizedAlways {
                Button("Use precise location once") {
                    Task { await model.requestPreciseOnce() }
                }
            }
        }
    }

    private var actionSection: some View {
        Section {
            // The one-time button. It only grants permission; the action
            // closure is where we fetch the location ourselves.
            LocationButton(.currentLocation) {
                model.fetchOnce()
            }
            .symbolVariant(.fill)
            .labelStyle(.titleAndIcon)
            .foregroundStyle(.white)
            .tint(.blue)
            .clipShape(.capsule)
            .frame(maxWidth: .infinity)
            .disabled(model.mode == .tracking)
            .listRowBackground(Color.clear)

            switch model.mode {
            case .tracking:
                Button("Stop tracking", role: .destructive) { model.stop() }
            case .oneShot:
                HStack {
                    ProgressView()
                    Text("Getting a fix…")
                }
            case .idle:
                Button("Start tracking a walk") { model.startTracking() }
            }
        } footer: {
            Text("The location button gives one-time access that ends when you leave the app. Tracking asks for regular \"While Using\" permission the first time.")
        }
    }
}

private struct ReadoutSection: View {
    let location: CLLocation
    let model: LocationModel

    var body: some View {
        Section("Latest fix") {
            LabeledContent("Latitude", value: location.coordinate.latitude.formatted(.number.precision(.fractionLength(6))))
            LabeledContent("Longitude", value: location.coordinate.longitude.formatted(.number.precision(.fractionLength(6))))
            LabeledContent("Horizontal accuracy", value: metres(location.horizontalAccuracy))
            LabeledContent("Altitude", value: location.verticalAccuracy < 0 ? "Unknown" : metres(location.altitude))
            LabeledContent("Speed", value: location.speed < 0 ? "Unknown" : speed(location.speed))
            LabeledContent("Course", value: location.course < 0 ? "Unknown" : "\(Int(location.course))°")
            LabeledContent("Timestamp", value: location.timestamp.formatted(date: .omitted, time: .standard))
            if location.sourceInformation?.isSimulatedBySoftware == true {
                Label("Simulated location", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
        }
        if model.mode == .tracking || model.walkedMetres > 0 {
            Section("Walk") {
                LabeledContent("Updates received", value: "\(model.updateCount)")
                LabeledContent("Distance", value: metres(model.walkedMetres))
            }
        }
    }

    private func metres(_ value: CLLocationDistance) -> String {
        Measurement(value: value, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road))
    }

    private func speed(_ value: CLLocationSpeed) -> String {
        Measurement(value: value, unit: UnitSpeed.metersPerSecond)
            .formatted(.measurement(width: .abbreviated, usage: .general))
    }
}

#Preview {
    ContentView()
        .environment(LocationModel())
}
