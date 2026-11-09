import Foundation

struct Appointment: Identifiable, Codable, Equatable {
    let id: UUID
    let salonId: UUID
    let customerId: UUID
    let employeeId: UUID?
    let startTime: Date
    let endTime: Date
    var status: AppointmentStatus
    let totalPrice: Double?
    let createdAt: Date
    let reminderSentAt: Date?
    let bookingSource: BookingSource?
    
    // Relational values loaded from nested select queries
    let customerName: String?
    let customerPhone: String?
    let services: [String]? // Custom decoder extracts this from appointment_services
    let serviceIds: [UUID]?
    var bookingGroupId: UUID? = nil
    var customerIsBlacklisted = false
    var serviceCategories: [String] = []
    var decodedCustomerNotes: String? = nil
    
    enum CodingKeys: String, CodingKey {
        case id
        case salonId = "salon_id"
        case customerId = "customer_id"
        case employeeId = "employee_id"
        case startTime = "start_time"
        case endTime = "end_time"
        case status
        case totalPrice = "total_price"
        case createdAt = "created_at"
        case reminderSentAt = "reminder_sent_at"
        case bookingSource = "booking_source"
        case bookingGroupId = "booking_group_id"
        
        // Aliased nested decoding keys
        case customer = "customers"
        case appointmentServices = "appointment_services"
    }
    
    init(id: UUID, salonId: UUID, customerId: UUID, employeeId: UUID?, startTime: Date, endTime: Date, status: AppointmentStatus, totalPrice: Double?, createdAt: Date, reminderSentAt: Date?, bookingSource: BookingSource?, customerName: String? = nil, customerPhone: String? = nil, services: [String]? = nil, serviceIds: [UUID]? = nil) {
        self.id = id
        self.salonId = salonId
        self.customerId = customerId
        self.employeeId = employeeId
        self.startTime = startTime
        self.endTime = endTime
        self.status = status
        self.totalPrice = totalPrice
        self.createdAt = createdAt
        self.reminderSentAt = reminderSentAt
        self.bookingSource = bookingSource
        self.customerName = customerName
        self.customerPhone = customerPhone
        self.services = services
        self.serviceIds = serviceIds
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        salonId = try container.decode(UUID.self, forKey: .salonId)
        customerId = try container.decode(UUID.self, forKey: .customerId)
        employeeId = try container.decodeIfPresent(UUID.self, forKey: .employeeId)
        startTime = try container.decode(Date.self, forKey: .startTime)
        endTime = try container.decode(Date.self, forKey: .endTime)
        status = try container.decode(AppointmentStatus.self, forKey: .status)
        totalPrice = try container.decodeIfPresent(Double.self, forKey: .totalPrice)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        reminderSentAt = try container.decodeIfPresent(Date.self, forKey: .reminderSentAt)
        bookingSource = try container.decodeIfPresent(BookingSource.self, forKey: .bookingSource)
        bookingGroupId = try container.decodeIfPresent(UUID.self, forKey: .bookingGroupId)
        
        // Decode nested customer info
        if let customerObj = try? container.decode(NestedCustomer.self, forKey: .customer) {
            customerName = customerObj.name
            customerPhone = customerObj.phoneNumber
            customerIsBlacklisted = customerObj.isBlacklisted ?? false
            decodedCustomerNotes = customerObj.notes
        } else {
            customerName = nil
            customerPhone = nil
        }
        
        // Decode list of service names and ids
        if let servicesList = try? container.decode([NestedAppointmentService].self, forKey: .appointmentServices) {
            services = servicesList.compactMap { $0.service?.name }
            serviceIds = servicesList.compactMap { $0.serviceId }
            serviceCategories = servicesList.compactMap { $0.service }.map { $0.category ?? "" }
        } else {
            services = nil
            serviceIds = nil
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(salonId, forKey: .salonId)
        try container.encode(customerId, forKey: .customerId)
        try container.encode(employeeId, forKey: .employeeId)
        try container.encode(startTime, forKey: .startTime)
        try container.encode(endTime, forKey: .endTime)
        try container.encode(status, forKey: .status)
        try container.encode(totalPrice, forKey: .totalPrice)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(reminderSentAt, forKey: .reminderSentAt)
        try container.encode(bookingSource, forKey: .bookingSource)
    }
}

enum AppointmentStatus: String, Codable, CaseIterable {
    case pending
    case confirmed
    case cancelled
    case completed
    case noShow = "no_show"
    
    var colorName: String {
        switch self {
        case .pending: return "amber"
        case .confirmed: return "emerald"
        case .cancelled: return "rose"
        case .completed: return "blue"
        case .noShow: return "slate"
        }
    }
}

enum BookingSource: String, Codable {
    case ai
    case customerBooking = "customer_booking"
    case owner
}

// Private helper structs for nested JSON decoding from Supabase queries
private struct NestedCustomer: Codable {
    let name: String?
    let phoneNumber: String
    let isBlacklisted: Bool?
    let notes: String?
    
    enum CodingKeys: String, CodingKey {
        case name, notes
        case phoneNumber = "phone_number"
        case isBlacklisted = "is_blacklisted"
    }
}

private struct NestedAppointmentService: Codable {
    let serviceId: UUID?
    let service: NestedService?
    
    enum CodingKeys: String, CodingKey {
        case serviceId = "service_id"
        case service = "services"
    }
}

private struct NestedService: Codable {
    let name: String
    let category: String?
}
