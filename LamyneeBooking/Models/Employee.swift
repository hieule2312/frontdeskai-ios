import Foundation

struct Employee: Identifiable, Codable, Equatable {
    let id: UUID
    let userId: UUID?
    let salonId: UUID
    let name: String
    let email: String?
    let role: String
    let workingHours: [String: OpeningPeriod]?
    var specialHours: [SpecialHoursOverride]? = nil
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
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        userId = try container.decodeIfPresent(UUID.self, forKey: .userId)
        salonId = try container.decode(UUID.self, forKey: .salonId)
        name = try container.decode(String.self, forKey: .name)
        email = try container.decodeIfPresent(String.self, forKey: .email)
        role = try container.decode(String.self, forKey: .role)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        
        // Backend stores working hours as { day: { starttime, endtime } }.
        // iOS UI uses { day: { open, close, closed } }.
        workingHours = try Self.decodeHours(from: container, forKey: .workingHours)
        specialHours = try container.decodeIfPresent([SpecialHoursOverride].self, forKey: .specialHours)
    }
    
    private static func decodeHours(from container: KeyedDecodingContainer<CodingKeys>, forKey key: CodingKeys) throws -> [String: OpeningPeriod]? {
        guard container.contains(key) else { return nil }
        // Try iOS format first
        if let value = try? container.decode([String: OpeningPeriod].self, forKey: key),
           value.values.contains(where: { $0.open != nil || $0.close != nil || $0.closed != nil }) {
            return value
        }
        // Try backend format { day: { starttime, endtime } }
        struct BackendPeriod: Decodable {
            let starttime: String?
            let endtime: String?
        }
        if let backendMap = try? container.decode([String: BackendPeriod].self, forKey: key) {
            var result: [String: OpeningPeriod] = [:]
            for (day, period) in backendMap {
                let isClosed = (period.starttime?.isEmpty ?? true) || (period.endtime?.isEmpty ?? true)
                result[day] = OpeningPeriod(open: period.starttime, close: period.endtime, closed: isClosed)
            }
            return result.isEmpty ? nil : result
        }
        return nil
    }
}
