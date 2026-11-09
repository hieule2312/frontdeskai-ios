import XCTest
@testable import LamyneeBooking

final class NativeSessionTests: XCTestCase {
    private func session(token: String = "test-refresh") -> AuthSession {
        AuthSession(id: UUID(uuidString: "11111111-1111-4111-8111-111111111111")!, email: "test@example.invalid", name: "Test", role: "owner", salonId: UUID(uuidString: "22222222-2222-4222-8222-222222222222")!, accessToken: "test-access", refreshToken: token, expiresAt: 1800000000)
    }

    func testPKCEMatchesRFC7636Vector() {
        XCTAssertEqual(AuthenticationNonce.pkceChallenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"), "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    func testGeneratedVerifierHasURLSafeChallenge() throws {
        let challenge = AuthenticationNonce.pkceChallenge(try AuthenticationNonce.generate())
        XCTAssertEqual(challenge.count, 43)
        XCTAssertNotNil(challenge.range(of: "^[A-Za-z0-9_-]{43}$", options: .regularExpression))
    }

    func testKeychainRoundTripUsesIsolatedTestNamespace() throws {
        let vault = SessionVault(service: "com.lamynee.booking.tests.\(UUID().uuidString)")
        defer { vault.clear() }
        XCTAssertNil(vault.load())
        try vault.save(session())
        XCTAssertEqual(vault.load()?.refreshToken, "test-refresh")
        try vault.save(session(token: "rotated-refresh"))
        XCTAssertEqual(vault.load()?.refreshToken, "rotated-refresh")
        vault.clear()
        XCTAssertNil(vault.load())
    }

    func testLateRefreshCannotRestoreSignedOutSession() throws {
        let vault = SessionVault(service: "com.lamynee.booking.tests.\(UUID().uuidString)")
        defer { vault.clear() }
        try vault.save(session())
        vault.clear()
        XCTAssertFalse(try vault.replace(session(token: "rotated-refresh"), matchingRefreshToken: "test-refresh"))
        XCTAssertNil(vault.load())
    }

    func testOldRefreshCannotOverwriteNewLogin() throws {
        let vault = SessionVault(service: "com.lamynee.booking.tests.\(UUID().uuidString)")
        defer { vault.clear() }
        try vault.save(session(token: "new-login"))
        XCTAssertFalse(try vault.replace(session(token: "old-rotated"), matchingRefreshToken: "test-refresh"))
        vault.clear(matchingRefreshToken: "test-refresh")
        XCTAssertEqual(vault.load()?.refreshToken, "new-login")
    }

    func testSuccessfulRefreshReplacesOnlyItsOwnCredentials() throws {
        let vault = SessionVault(service: "com.lamynee.booking.tests.\(UUID().uuidString)")
        defer { vault.clear() }
        try vault.save(session())
        XCTAssertTrue(try vault.replace(session(token: "rotated-refresh"), matchingRefreshToken: "test-refresh"))
        XCTAssertEqual(vault.load()?.refreshToken, "rotated-refresh")
    }

    func testConcurrentRequestsShareOneRefresh() async throws {
        let coordinator = SessionRefreshCoordinator()
        let counter = RefreshCounter()
        let expected = session()
        try await withThrowingTaskGroup(of: AuthSession.self) { group in
            for _ in 0..<12 {
                group.addTask {
                    try await coordinator.refresh {
                        await counter.increment()
                        try await Task.sleep(nanoseconds: 100_000_000)
                        return expected
                    }
                }
            }
            for try await result in group { XCTAssertEqual(result.id, expected.id) }
        }
        let count = await counter.value
        XCTAssertEqual(count, 1)
    }

    func testBatchedInboxMetadataPreservesEarlierCustomerReplies() {
        let latest = Message(id: UUID(), customerId: UUID(), content: "Thanks", direction: .outbound, status: "sent", createdAt: Date(), senderType: .owner, salonId: nil, whatsappMessageId: nil)
        XCTAssertTrue(ConversationCategorizer.includes([latest], scope: .aiChats, hasCustomerInteraction: true))
        XCTAssertFalse(ConversationCategorizer.includes([latest], scope: .automated, hasCustomerInteraction: true))
        XCTAssertTrue(ConversationCategorizer.includes([latest], scope: .automated, hasCustomerInteraction: false))
    }
}

private actor RefreshCounter {
    private(set) var value = 0
    func increment() { value += 1 }
}
