import Foundation

struct BlockedSlot: Identifiable, Codable, Equatable {
    let id: UUID
    let salonId: UUID
    let employeeId: UUID?
    let startTime: Date
    let endTime: Date
    let reason: String?
    let createdAt: Date
    
    // Relational helper loaded from nested join
    let employeeName: String?
    
    enum CodingKeys: String, CodingKey {
        case id
        case salonId = "salon_id"
        case employeeId = "employee_id"
        case startTime = "start_time"
        case endTime = "end_time"
        case reason
        case createdAt = "created_at"
        case employee = "employees"
    }
    
    init(id: UUID, salonId: UUID, employeeId: UUID?, startTime: Date, endTime: Date, reason: String?, createdAt: Date, employeeName: String? = nil) {
        self.id = id
        self.salonId = salonId
        self.employeeId = employeeId
        self.startTime = startTime
        self.endTime = endTime
        self.reason = reason
        self.createdAt = createdAt
        self.employeeName = employeeName
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        salonId = try container.decode(UUID.self, forKey: .salonId)
        employeeId = try container.decodeIfPresent(UUID.self, forKey: .employeeId)
        startTime = try container.decode(Date.self, forKey: .startTime)
        endTime = try container.decode(Date.self, forKey: .endTime)
        reason = try container.decodeIfPresent(String.self, forKey: .reason)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        
        if let employeeObj = try? container.decode(NestedEmployee.self, forKey: .employee) {
            employeeName = employeeObj.name
        } else {
            employeeName = nil
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(salonId, forKey: .salonId)
        try container.encode(employeeId, forKey: .employeeId)
        try container.encode(startTime, forKey: .startTime)
        try container.encode(endTime, forKey: .endTime)
        try container.encode(reason, forKey: .reason)
        try container.encode(createdAt, forKey: .createdAt)
    }
}

private struct NestedEmployee: Codable {
    let name: String
}
