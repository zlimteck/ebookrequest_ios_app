import Foundation
import Network
import Observation

/// App-wide network reachability, shared via a single `NWPathMonitor` rather than one per
/// screen — cheap to keep running for the app's lifetime, no reason to duplicate it. Used to
/// decide when a failed load should fall back to `OfflineCache` instead of just showing an
/// error banner.
@MainActor
@Observable
final class NetworkMonitor {
    static let shared = NetworkMonitor()

    private(set) var isConnected = true

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.ebookrequest.networkMonitor")

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            Task { @MainActor [weak self] in self?.isConnected = connected }
        }
        monitor.start(queue: queue)
    }
}
