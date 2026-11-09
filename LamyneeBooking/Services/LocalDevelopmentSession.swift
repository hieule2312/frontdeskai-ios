#if DEBUG
import Foundation

final class LocalDevelopmentSession {
    static let shared = LocalDevelopmentSession()
    static let userID = "0814272b-2e97-41cd-96f5-c9f865909179"
    static let baseURL = "http://localhost:3001"
    private let lock = NSLock()
    private var enabled = false

    var isEnabled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return enabled
    }
    func setEnabled(_ value: Bool) {
        lock.lock()
        defer { lock.unlock() }
        enabled = value
    }
}
#endif
