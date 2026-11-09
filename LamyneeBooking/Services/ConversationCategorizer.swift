import Foundation

enum ConversationScope: String, CaseIterable, Identifiable {
    case all = "All"
    case aiChats = "AI Chats"
    case automated = "Automated"
    var id: Self { self }
}

enum ConversationCategorizer {
    static func isAutomatedOnly(_ messages: [Message]) -> Bool {
        !messages.isEmpty && !messages.contains { $0.senderType == .customer }
    }

    static func includes(_ messages: [Message], scope: ConversationScope, hasCustomerInteraction: Bool? = nil) -> Bool {
        let automated = !messages.isEmpty && !(hasCustomerInteraction ?? messages.contains { $0.senderType == .customer })
        switch scope {
        case .all: return true
        case .aiChats: return !automated
        case .automated: return automated
        }
    }
}
