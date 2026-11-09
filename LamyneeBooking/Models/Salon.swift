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
    var specialHours: [SpecialHoursOverride]? = nil
    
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
        case specialHours = "special_hours"
    }
}

struct OpeningPeriod: Codable, Equatable {
    let open: String?
    let close: String?
    let closed: Bool?
    
    init(open: String?, close: String?, closed: Bool?) {
        self.open = open
        self.close = close
        self.closed = closed
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        
        // 1. Try decoding as a String (e.g. "09:00-19:00" or "closed")
        if let stringValue = try? container.decode(String.self) {
            if stringValue.lowercased() == "closed" {
                self.open = nil
                self.close = nil
                self.closed = true
            } else {
                let parts = stringValue.components(separatedBy: "-")
                if parts.count == 2 {
                    self.open = parts[0]
                    self.close = parts[1]
                    self.closed = false
                } else {
                    self.open = nil
                    self.close = nil
                    self.closed = nil
                }
            }
            return
        }
        
        // 2. Try decoding as an Object
        let objectContainer = try decoder.container(keyedBy: CodingKeys.self)
        self.open = try objectContainer.decodeIfPresent(String.self, forKey: .open)
        self.close = try objectContainer.decodeIfPresent(String.self, forKey: .close)
        self.closed = try objectContainer.decodeIfPresent(Bool.self, forKey: .closed)
    }
    
    enum CodingKeys: String, CodingKey {
        case open
        case close
        case closed
    }
}
