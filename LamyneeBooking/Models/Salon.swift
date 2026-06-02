import Foundation

struct Salon: Identifiable, Codable, Equatable {
    let id: UUID
    let ownerId: UUID?
    let name: String
    let address: String?
    let phoneNumber: String?
    let bufferTimeMinutes: Int
    let minBookingLeadTimeHours: Int
    let maxBookingAdvanceDays: Int
    let maxActiveBookingsPerCustomer: Int
    let slug: String
    let googleReviewUrl: String?
    
    // Decoded configurations from opening_hours JSONB
    let openingHours: [String: OpeningPeriod]?
    
    enum CodingKeys: String, CodingKey {
        case id
        case ownerId = "owner_id"
        case name
        case address
        case phoneNumber = "phone_number"
        case bufferTimeMinutes = "buffer_time_minutes"
        case minBookingLeadTimeHours = "min_booking_lead_time_hours"
        case maxBookingAdvanceDays = "max_booking_advance_days"
        case maxActiveBookingsPerCustomer = "max_active_bookings_per_customer"
        case slug
        case googleReviewUrl = "google_review_url"
        case openingHours = "opening_hours"
    }
}

struct OpeningPeriod: Codable, Equatable {
    let open: String
    let close: String
    let closed: Bool?
}
