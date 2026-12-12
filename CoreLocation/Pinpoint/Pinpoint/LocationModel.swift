import CoreLocation
import Observation

/// Everything the UI shows about location lives here.
///
/// There is no CLLocationManagerDelegate. The manager is only used to read
/// `authorizationStatus` / `accuracyAuthorization` and to ask for temporary
/// full accuracy. Locations arrive through `CLLocationUpdate.liveUpdates()`,
/// and authorization changes show up as flags on those updates.
@Observable
final class LocationModel {
    enum Mode: Equatable {
        case idle
        case oneShot
        case tracking
    }

    private(set) var mode: Mode = .idle
    private(set) var authorization: CLAuthorizationStatus
    private(set) var accuracy: CLAccuracyAuthorization

    /// The latest location from either flow.
    private(set) var latest: CLLocation?
    /// Plain-language notes built from the flags on the last CLLocationUpdate.
    private(set) var notes: [String] = []
    private(set) var updateCount = 0
    private(set) var walkedMetres: CLLocationDistance = 0
    private(set) var lastError: String?

    private let manager = CLLocationManager()
    private var updatesTask: Task<Void, Never>?
    private var session: CLServiceSession?
    private var lastCounted: CLLocation?

    /// Fixes worse than this don't count towards distance. GPS jitter of
    /// ±30 m while standing still would otherwise add up quickly.
    private let distanceAccuracyCutoff: CLLocationAccuracy = 25

    init() {
        authorization = manager.authorizationStatus
        accuracy = manager.accuracyAuthorization
    }

    // MARK: - Flows

    /// Called from LocationButton. The button has already granted one-time
    /// authorization by the time this runs, so the first update should carry
    /// a location. Take one good fix and stop.
    func fetchOnce() {
        guard mode != .tracking else { return }
        start(.oneShot, configuration: .default)
    }

    /// Continuous updates for measuring a walk. Holding a CLServiceSession
    /// makes the when-in-use requirement explicit, and the purpose key asks
    /// for temporary precise location if the user chose approximate.
    func startTracking() {
        session = CLServiceSession(authorization: .whenInUse, fullAccuracyPurposeKey: "RouteTracking")
        walkedMetres = 0
        lastCounted = nil
        updateCount = 0
        start(.tracking, configuration: .fitness)
    }

    func stop() {
        updatesTask?.cancel()
        updatesTask = nil
        session?.invalidate()
        session = nil
        mode = .idle
        refreshAuthorization()
    }

    /// Asks for precise location for this app session only. The string
    /// shown in the alert comes from NSLocationTemporaryUsageDescriptionDictionary.
    func requestPreciseOnce() async {
        do {
            try await manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "PreciseFix")
        } catch {
            lastError = error.localizedDescription
        }
        refreshAuthorization()
    }

    func refreshAuthorization() {
        authorization = manager.authorizationStatus
        accuracy = manager.accuracyAuthorization
    }

    // MARK: - Private

    private func start(_ newMode: Mode, configuration: CLLocationUpdate.LiveConfiguration) {
        updatesTask?.cancel()
        mode = newMode
        lastError = nil

        updatesTask = Task { [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates(configuration) {
                    guard let self, !Task.isCancelled else { return }
                    let finished = self.handle(update)
                    if finished { break }
                }
            } catch {
                self?.lastError = error.localizedDescription
            }
            self?.finishStream()
        }
    }

    /// Returns true when the stream should end.
    private func handle(_ update: CLLocationUpdate) -> Bool {
        refreshAuthorization()
        notes = Self.describe(update)

        // A denial won't fix itself while the stream is open. Stop and let the
        // UI point at Settings.
        if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted {
            return true
        }

        guard let location = update.location else { return false }
        latest = location
        updateCount += 1

        if mode == .tracking {
            accumulateDistance(to: location)
            return false
        }

        // One-shot: the first fix is often a coarse, cached one. Wait for
        // something reasonable, but don't wait forever.
        return location.horizontalAccuracy <= 100 || updateCount >= 5
    }

    private func accumulateDistance(to location: CLLocation) {
        guard location.horizontalAccuracy >= 0,
              location.horizontalAccuracy <= distanceAccuracyCutoff else { return }
        if let previous = lastCounted {
            walkedMetres += location.distance(from: previous)
        }
        lastCounted = location
    }

    private func finishStream() {
        if mode == .oneShot {
            mode = .idle
        }
        if mode == .tracking, updatesTask?.isCancelled == false {
            // Stream ended on its own (denial). Release the session too.
            stop()
        }
    }

    private static func describe(_ update: CLLocationUpdate) -> [String] {
        var out: [String] = []
        if update.authorizationRequestInProgress { out.append("Waiting for you to answer the permission prompt") }
        if update.authorizationDenied { out.append("Location access denied for Pinpoint") }
        if update.authorizationDeniedGlobally { out.append("Location Services are off for the whole device") }
        if update.authorizationRestricted { out.append("Location is restricted (Screen Time or device management)") }
        if update.insufficientlyInUse { out.append("Pinpoint isn't in use, so updates are paused") }
        if update.accuracyLimited { out.append("Approximate location only: updates are slower and coarse") }
        if update.locationUnavailable { out.append("No fix available right now") }
        if update.stationary { out.append("You're stationary; Core Location is holding updates back") }
        if update.serviceSessionRequired { out.append("A CLServiceSession is required before updates flow") }
        return out
    }
}

extension CLAuthorizationStatus {
    var label: String {
        switch self {
        case .notDetermined: "Not asked yet"
        case .restricted: "Restricted"
        case .denied: "Denied"
        case .authorizedAlways: "Always"
        case .authorizedWhenInUse: "While using the app"
        @unknown default: "Unknown"
        }
    }
}

extension CLAccuracyAuthorization {
    var label: String {
        switch self {
        case .fullAccuracy: "Precise"
        case .reducedAccuracy: "Approximate"
        @unknown default: "Unknown"
        }
    }
}
