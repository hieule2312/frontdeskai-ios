import Foundation

struct Customer: Identifiable, Codable, Equatable {
    let id: UUID
    let phoneNumber: String
    let name: String?
    let email: String?
    let lastVisit: Date?
    let createdAt: Date
    let whatsappPhoneNumberId: String?
    let salonId: UUID?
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
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        phoneNumber = try container.decode(String.self, forKey: .phoneNumber)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        email = try container.decodeIfPresent(String.self, forKey: .email)
        lastVisit = try container.decodeIfPresent(Date.self, forKey: .lastVisit)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        whatsappPhoneNumberId = try container.decodeIfPresent(String.self, forKey: .whatsappPhoneNumberId)
        salonId = try container.decodeIfPresent(UUID.self, forKey: .salonId)
        language = try container.decodeIfPresent(String.self, forKey: .language)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        isBlacklisted = try container.decodeIfPresent(Bool.self, forKey: .isBlacklisted) ?? false
        birthday = try container.decodeIfPresent(String.self, forKey: .birthday)
        normalizedPhone = try container.decodeIfPresent(String.self, forKey: .normalizedPhone)
        aiHandoffMode = try container.decodeIfPresent(AIHandoffMode.self, forKey: .aiHandoffMode) ?? .auto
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
