import Foundation

struct Message: Identifiable, Codable, Equatable {
    let id: UUID
    let customerId: UUID
    let content: String
    let direction: MessageDirection
    let status: String
    let createdAt: Date
    let senderType: SenderType
    let salonId: UUID?
    let whatsappMessageId: String?
    
    enum CodingKeys: String, CodingKey {
        case id
        case customerId = "customer_id"
        case content
        case direction
        case status
        case createdAt = "created_at"
        case senderType = "sender_type"
        case salonId = "salon_id"
        case whatsappMessageId = "whatsapp_message_id"
    }
}

enum MessageDirection: String, Codable {
    case inbound
    case outbound
}

enum SenderType: String, Codable {
    case customer
    case bot
    case owner
}
