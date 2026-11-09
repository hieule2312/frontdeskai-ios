import Foundation
import Security

final class SessionVault {
    static let shared = SessionVault(service: "com.lamynee.booking.auth-session")
    let service: String
    private let lock = NSLock()

    init(service: String) { self.service = service }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: "current-user"]
    }

    func load() -> AuthSession? {
        lock.lock()
        defer { lock.unlock() }
        return loadUnlocked()
    }

    private func loadUnlocked() -> AuthSession? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return try? JSONDecoder().decode(AuthSession.self, from: data)
    }

    func save(_ session: AuthSession) throws {
        lock.lock()
        defer { lock.unlock() }
        try saveUnlocked(session)
    }

    func replace(_ session: AuthSession, matchingRefreshToken token: String) throws -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard let current = loadUnlocked(), current.id == session.id, current.refreshToken == token else { return false }
        try saveUnlocked(session)
        return true
    }

    private func saveUnlocked(_ session: AuthSession) throws {
        let data = try JSONEncoder().encode(session)
        let attributes = [kSecValueData as String: data]
        let update = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if update == errSecSuccess { return }
        guard update == errSecItemNotFound else { throw SessionStorageError.unavailable(update) }
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let insert = SecItemAdd(item as CFDictionary, nil)
        guard insert == errSecSuccess else { throw SessionStorageError.unavailable(insert) }
    }

    func clear(matchingRefreshToken token: String? = nil) {
        lock.lock()
        defer { lock.unlock() }
        if let token, loadUnlocked()?.refreshToken != token { return }
        SecItemDelete(query as CFDictionary)
    }
}

enum SessionStorageError: LocalizedError {
    case unavailable(OSStatus)
    var errorDescription: String? {
        switch self {
        case .unavailable(let status): return "Your sign-in could not be stored securely (code \(status)). Please check this app's signing configuration."
        }
    }
}

actor SessionRefreshCoordinator {
    private var pending: Task<AuthSession, Error>?

    func refresh(using operation: @escaping @Sendable () async throws -> AuthSession) async throws -> AuthSession {
        if let pending { return try await pending.value }
        let task = Task { try await operation() }
        pending = task
        defer { pending = nil }
        return try await task.value
    }
}
