import XCTest
@testable import LamyneeBooking

final class ConversationCategorizerTests: XCTestCase {
    private func message(sender: SenderType, content: String = "Hello") -> Message {
        Message(id: UUID(), customerId: UUID(), content: content, direction: sender == .customer ? .inbound : .outbound, status: "sent", createdAt: Date(), senderType: sender, salonId: nil, whatsappMessageId: nil)
    }

    func testEmptyThreadIsNotAutomated() {
        XCTAssertFalse(ConversationCategorizer.isAutomatedOnly([]))
        XCTAssertTrue(ConversationCategorizer.includes([], scope: .aiChats))
        XCTAssertFalse(ConversationCategorizer.includes([], scope: .automated))
    }

    func testOutboundOnlyThreadIsAutomatedLikeWeb() {
        let messages = [message(sender: .bot), message(sender: .owner)]
        XCTAssertTrue(ConversationCategorizer.isAutomatedOnly(messages))
        XCTAssertTrue(ConversationCategorizer.includes(messages, scope: .automated))
        XCTAssertFalse(ConversationCategorizer.includes(messages, scope: .aiChats))
    }

    func testCustomerReplyMakesThreadInteractive() {
        let messages = [message(sender: .bot), message(sender: .customer)]
        XCTAssertFalse(ConversationCategorizer.isAutomatedOnly(messages))
        XCTAssertTrue(ConversationCategorizer.includes(messages, scope: .aiChats))
        XCTAssertTrue(ConversationCategorizer.includes(messages, scope: .all))
    }

    func testTemplateRecognitionIsAnchored() {
        XCTAssertEqual(TemplateMessageBubble.templateName("[Template: confirm]"), "confirm")
        XCTAssertEqual(TemplateMessageBubble.templateName("[Template: cancel]"), "cancel")
        XCTAssertNil(TemplateMessageBubble.templateName("Please use [Template: confirm]"))
        XCTAssertNil(TemplateMessageBubble.templateName("Hello"))
    }

    func testNonceIsRandomAndHasExpectedDigest() throws {
        let first = try AuthenticationNonce.generate()
        XCTAssertEqual(first.count, 64)
        XCTAssertNotEqual(first, try AuthenticationNonce.generate())
        XCTAssertEqual(AuthenticationNonce.hash("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }
}
