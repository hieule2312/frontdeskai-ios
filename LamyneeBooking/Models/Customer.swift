import Foundation

struct Customer: Identifiable, Codable, Equatable {
    let id: UUID
    let phoneNumber: String
    let name: String?
    let email: String?
    let lastVisit: Date?
    let createdAt: Date
    let whatsappPhoneNumberId: String?
    let salonId: UUID
    let language: String?
    let notes: String?
    let isBlacklisted: Bool
    let birthday: String? // date format (yyyy-MM-dd)
    let normalizedPhone: String?
    var aiHandoffMode: AIHandoffMode
    
    enum CodingKeys: String, CodingKey {
        case id
        case phoneNumber = "phone_number"
        case name
        case email
        case lastVisit = "last_visit"
        case createdAt = "created_at"
        case whatsappPhoneNumberId = "whatsapp_phone_number_id"
        case salonId = "salon_id"
        case language
        case notes
        case isBlacklisted = "is_blacklisted"
        case birthday
        case normalizedPhone = "normalized_phone"
        case aiHandoffMode = "ai_handoff_mode"
    }
}

enum AIHandoffMode: String, Codable, CaseIterable {
    case auto
    case manual
    
    var label: String {
        switch self {
        case .auto: return "Auto (Bot)"
        case .manual: return "Manual (Owner)"
        }
    }
}
