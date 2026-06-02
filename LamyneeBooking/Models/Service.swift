import Foundation

struct Service: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    let salonId: UUID
    let category: String
    let name: String
    let price: Double
    let durationMinutes: Int
    let description: String?
    let createdAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id
        case salonId = "salon_id"
        case category
        case name
        case price
        case durationMinutes = "duration_minutes"
        case description
        case createdAt = "created_at"
    }
}
