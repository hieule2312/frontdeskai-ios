import Foundation

struct Employee: Identifiable, Codable, Equatable {
    let id: UUID
    let userId: UUID?
    let salonId: UUID
    let name: String
    let email: String?
    let role: String
    let workingHours: [String: OpeningPeriod]?
    let specialHours: [String: OpeningPeriod]?
    let createdAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case salonId = "salon_id"
        case name
        case email
        case role
        case workingHours = "working_hours"
        case specialHours = "special_hours"
        case createdAt = "created_at"
    }
}
