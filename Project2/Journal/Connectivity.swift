import Foundation
import Network
import Observation

/// Whether the device can reach the internet. Saving a Recording needs it
/// (the audio must upload); tests use a fake.
protocol Connectivity: AnyObject {
    var isOnline: Bool { get }
}

/// Follows the device's network path.
@Observable
final class NetworkMonitor: Connectivity {
    static let shared = NetworkMonitor()

    private(set) var isOnline = true
    @ObservationIgnored private let monitor = NWPathMonitor()

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.isOnline = online }
        }
        monitor.start(queue: DispatchQueue(label: "NetworkMonitor"))
    }
}
