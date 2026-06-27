import Foundation

struct Service: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    let salonId: UUID
    let category: String
    let name: String
    let price: Double
    let salePrice: Double?
    let durationMinutes: Int
    let description: String?
    let employeeIds: [UUID]?
    let createdAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id
        case salonId = "salon_id"
        case category
        case name
        case price
        case salePrice = "sale_price"
        case durationMinutes = "duration_minutes"
        case description
        case employeeIds = "employee_ids"
        case createdAt = "created_at"
    }
    
    var effectivePrice: Double {
        salePrice ?? price
    }
    
    var isOnSale: Bool {
        salePrice != nil && salePrice! < price
    }
}
