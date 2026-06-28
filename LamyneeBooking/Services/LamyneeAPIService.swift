import Foundation

class LamyneeAPIService: ObservableObject {
    static let shared = LamyneeAPIService()
    
    private let adminAPIURL: String
    private let iosAppKey: String
    private let session: URLSession
    
    private let isoDecoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let str = try container.decode(String.self)
            // Try ISO8601 with fractional seconds first
            let fmtFrac = ISO8601DateFormatter()
            fmtFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = fmtFrac.date(from: str) { return date }
            // Try without fractional seconds
            let fmt = ISO8601DateFormatter()
            fmt.formatOptions = [.withInternetDateTime]
            if let date = fmt.date(from: str) { return date }
            // Try date-only
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd"
            if let date = df.date(from: str) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Cannot decode date: \(str)")
        }
        return d
    }()
    
    private let isoEncoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            let fmt = ISO8601DateFormatter()
            fmt.formatOptions = [.withInternetDateTime]
            try container.encode(fmt.string(from: date))
        }
        return e
    }()
    
    private init() {
        self.adminAPIURL = Bundle.main.object(forInfoDictionaryKey: "AdminAPIURL") as? String ?? "http://localhost:3001"
        let bundleKey = Bundle.main.object(forInfoDictionaryKey: "IOSAppKey") as? String ?? ""
        self.iosAppKey = bundleKey
        
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)
    }
    
    // MARK: - iOS App Authentication Headers
    
    private func makeIOSAppHeaders() -> [String: String] {
        return [
            "Content-Type": "application/json",
            "x-ios-app-key": iosAppKey,
            "User-Agent": "Lamynee-iOS/1.0"
        ]
    }
    
    private func makeRequest(url: URL, method: String = "GET", body: Data? = nil) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        for (key, value) in makeIOSAppHeaders() {
            request.setValue(value, forHTTPHeaderField: key)
        }
        request.httpBody = body
        return request
    }
    
    private func performRequest<T: Decodable>(_ request: URLRequest, as type: T.Type) async throws -> T {
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            if httpResponse.statusCode == 401 {
                throw APIError.unauthorized
            }
            let body = String(data: data, encoding: .utf8) ?? "Unknown"
            throw APIError.serverError("HTTP \(httpResponse.statusCode): \(body)")
        }
        return try isoDecoder.decode(T.self, from: data)
    }
    
    private func performRequestRaw(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            if httpResponse.statusCode == 401 {
                throw APIError.unauthorized
            }
            let body = String(data: data, encoding: .utf8) ?? "Unknown"
            throw APIError.serverError("HTTP \(httpResponse.statusCode): \(body)")
        }
        return (data, httpResponse)
    }
    
    // MARK: - Authentication
    
    func signInWithApple(idToken: String, accessToken: String?) async throws -> AuthSession {
        let url = URL(string: "\(adminAPIURL)/api/ios/auth/signin")!
        let body: [String: Any] = [
            "provider": "apple",
            "id_token": idToken,
            "access_token": accessToken ?? ""
        ]
        let bodyData = try JSONSerialization.data(withJSONObject: body)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        let result = try await performRequest(request, as: SignInResponse.self)
        return AuthSession(
            id: result.session.id,
            email: result.session.email,
            name: result.session.name,
            role: result.session.role,
            salonId: result.session.salonId
        )
    }
    
    func signInWithGoogle(idToken: String) async throws -> AuthSession {
        let url = URL(string: "\(adminAPIURL)/api/ios/auth/signin")!
        let body: [String: Any] = [
            "provider": "google",
            "id_token": idToken
        ]
        let bodyData = try JSONSerialization.data(withJSONObject: body)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        let result = try await performRequest(request, as: SignInResponse.self)
        return AuthSession(
            id: result.session.id,
            email: result.session.email,
            name: result.session.name,
            role: result.session.role,
            salonId: result.session.salonId
        )
    }
    
    func signInWithEmail(email: String, password: String) async throws -> AuthSession {
        let url = URL(string: "\(adminAPIURL)/api/ios/auth/signin")!
        let body = ["email": email, "password": password]
        let bodyData = try isoEncoder.encode(body)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        let result = try await performRequest(request, as: SignInResponse.self)
        return AuthSession(
            id: result.session.id,
            email: result.session.email,
            name: result.session.name,
            role: result.session.role,
            salonId: result.session.salonId
        )
    }
    
    func signOut() async throws {
        let url = URL(string: "\(adminAPIURL)/api/ios/auth/signout")!
        let request = makeRequest(url: url, method: "POST")
        _ = try? await performRequestRaw(request)
    }
    
    // MARK: - Salon Data
    
    func fetchSalons() async throws -> [Salon] {
        let url = URL(string: "\(adminAPIURL)/api/ios/salons")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        let apiResponse = try isoDecoder.decode(APIResponse<Salon>.self, from: data)
        return apiResponse.data ?? []
    }
    
    func fetchSalon(id: UUID) async throws -> Salon {
        let url = URL(string: "\(adminAPIURL)/api/ios/salons/\(id.uuidString)")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        let response = try isoDecoder.decode(SingleResponse<Salon>.self, from: data)
        guard let salon = response.data else {
            throw APIError.serverError("Salon not found in response")
        }
        return salon
    }
    
    func updateSalon(id: UUID, updates: [String: Any]) async throws -> Salon {
        let url = URL(string: "\(adminAPIURL)/api/ios/salons/\(id.uuidString)")!
        let bodyData = try JSONSerialization.data(withJSONObject: updates)
        let request = makeRequest(url: url, method: "PATCH", body: bodyData)
        let (data, _) = try await performRequestRaw(request)
        let response = try isoDecoder.decode(SingleResponse<Salon>.self, from: data)
        guard let salon = response.data else {
            throw APIError.serverError("Salon not found in response")
        }
        return salon
    }
    
    // MARK: - Appointments
    
    func fetchAppointments(salonId: UUID, date: Date) async throws -> [Appointment] {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let dateString = formatter.string(from: date)
        let url = URL(string: "\(adminAPIURL)/api/ios/appointments?salon_id=\(salonId.uuidString)&date=\(dateString)")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        let apiResponse = try isoDecoder.decode(APIResponse<Appointment>.self, from: data)
        return apiResponse.data ?? []
    }
    
    func createAppointment(_ payload: CreateAppointmentPayload) async throws -> Appointment {
        let url = URL(string: "\(adminAPIURL)/api/ios/appointments")!
        let bodyData = try isoEncoder.encode(payload)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        return try await performRequest(request, as: Appointment.self)
    }
    
    func updateAppointmentStatus(id: UUID, status: AppointmentStatus) async throws -> Appointment {
        let url = URL(string: "\(adminAPIURL)/api/ios/appointments/\(id.uuidString)")!
        let body = ["status": status.rawValue]
        let bodyData = try isoEncoder.encode(body)
        let request = makeRequest(url: url, method: "PATCH", body: bodyData)
        return try await performRequest(request, as: Appointment.self)
    }
    
    func deleteAppointment(id: UUID) async throws {
        let url = URL(string: "\(adminAPIURL)/api/ios/appointments/\(id.uuidString)")!
        let request = makeRequest(url: url, method: "DELETE")
        _ = try await performRequestRaw(request)
    }
    
    // MARK: - Blocked Slots
    
    func fetchBlockedSlots(salonId: UUID, date: Date) async throws -> [BlockedSlot] {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let dateString = formatter.string(from: date)
        let url = URL(string: "\(adminAPIURL)/api/ios/blocked-slots?salon_id=\(salonId.uuidString)&date=\(dateString)")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        let apiResponse = try isoDecoder.decode(APIResponse<BlockedSlot>.self, from: data)
        return apiResponse.data ?? []
    }
    
    func createBlockedSlot(_ payload: CreateBlockedSlotPayload) async throws -> BlockedSlot {
        let url = URL(string: "\(adminAPIURL)/api/ios/blocked-slots")!
        let bodyData = try isoEncoder.encode(payload)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        return try await performRequest(request, as: BlockedSlot.self)
    }
    
    func deleteBlockedSlot(id: UUID) async throws {
        let url = URL(string: "\(adminAPIURL)/api/ios/blocked-slots/\(id.uuidString)")!
        let request = makeRequest(url: url, method: "DELETE")
        _ = try await performRequestRaw(request)
    }
    
    // MARK: - Customers
    
    func fetchCustomers(salonId: UUID) async throws -> [Customer] {
        let url = URL(string: "\(adminAPIURL)/api/customers?salon_id=\(salonId.uuidString)")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        // Existing /api/customers endpoint wraps the list under `customers`, not `data`.
        let response = try isoDecoder.decode(CustomersListResponse.self, from: data)
        return response.customers ?? []
    }
    
    func fetchCustomerDetail(id: UUID) async throws -> CustomerDetailResponse {
        let url = URL(string: "\(adminAPIURL)/api/customers/\(id.uuidString)")!
        let request = makeRequest(url: url)
        return try await performRequest(request, as: CustomerDetailResponse.self)
    }
    
    func createCustomer(_ customer: CreateCustomerPayload) async throws -> Customer {
        let url = URL(string: "\(adminAPIURL)/api/customers")!
        let bodyData = try isoEncoder.encode(customer)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        return try await performRequest(request, as: Customer.self)
    }
    
    func updateCustomer(id: UUID, fields: [String: Any]) async throws -> Customer {
        let url = URL(string: "\(adminAPIURL)/api/customers/\(id.uuidString)")!
        let bodyData = try JSONSerialization.data(withJSONObject: fields)
        let request = makeRequest(url: url, method: "PATCH", body: bodyData)
        let response = try await performRequest(request, as: CustomerUpdateResponse.self)
        return response.customer
    }
    
    // MARK: - Messages (WhatsApp)
    
    func fetchMessages(customerId: UUID) async throws -> [Message] {
        let url = URL(string: "\(adminAPIURL)/api/agent/messages?customer_id=\(customerId.uuidString)")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        // Try APIResponse wrapper first, then direct array
        if let apiResponse = try? isoDecoder.decode(APIResponse<Message>.self, from: data) {
            return apiResponse.data ?? []
        }
        let agentResponse = try isoDecoder.decode(AgentMessagesResponse.self, from: data)
        return agentResponse.messages ?? []
    }
    
    func sendMessage(customerId: UUID, content: String, salonId: UUID) async throws -> Message {
        let url = URL(string: "\(adminAPIURL)/api/send")!
        let body: [String: String] = [
            "customerId": customerId.uuidString,
            "content": content,
            "salonId": salonId.uuidString
        ]
        let bodyData = try isoEncoder.encode(body)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        return try await performRequest(request, as: Message.self)
    }
    
    func toggleHandoffMode(customerId: UUID, mode: AIHandoffMode) async throws {
        let url = URL(string: "\(adminAPIURL)/api/agent/handoff")!
        let body = ["customerId": customerId.uuidString, "mode": mode.rawValue]
        let bodyData = try isoEncoder.encode(body)
        let request = makeRequest(url: url, method: "PATCH", body: bodyData)
        _ = try await performRequestRaw(request)
    }
    
    // MARK: - Services
    
    func fetchServices(salonId: UUID) async throws -> [Service] {
        let url = URL(string: "\(adminAPIURL)/api/ios/services?salon_id=\(salonId.uuidString)")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        let apiResponse = try isoDecoder.decode(APIResponse<Service>.self, from: data)
        return apiResponse.data ?? []
    }
    
    func createService(_ payload: CreateServicePayload) async throws -> Service {
        let url = URL(string: "\(adminAPIURL)/api/ios/services")!
        let bodyData = try isoEncoder.encode(payload)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        return try await performRequest(request, as: Service.self)
    }
    
    func updateService(id: UUID, payload: CreateServicePayload) async throws -> Service {
        let url = URL(string: "\(adminAPIURL)/api/ios/services/\(id.uuidString)")!
        let bodyData = try isoEncoder.encode(payload)
        let request = makeRequest(url: url, method: "PATCH", body: bodyData)
        return try await performRequest(request, as: Service.self)
    }
    
    func deleteService(id: UUID) async throws {
        let url = URL(string: "\(adminAPIURL)/api/ios/services/\(id.uuidString)")!
        let request = makeRequest(url: url, method: "DELETE")
        _ = try await performRequestRaw(request)
    }
    
    // MARK: - Employees
    
    func fetchEmployees(salonId: UUID) async throws -> [Employee] {
        let url = URL(string: "\(adminAPIURL)/api/ios/employees?salon_id=\(salonId.uuidString)")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        let apiResponse = try isoDecoder.decode(APIResponse<Employee>.self, from: data)
        return apiResponse.data ?? []
    }
    
    func createEmployee(_ payload: CreateEmployeePayload) async throws -> Employee {
        let url = URL(string: "\(adminAPIURL)/api/ios/employees")!
        let bodyData = try isoEncoder.encode(payload)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        return try await performRequest(request, as: Employee.self)
    }
    
    func updateEmployee(id: UUID, payload: CreateEmployeePayload) async throws -> Employee {
        let url = URL(string: "\(adminAPIURL)/api/ios/employees/\(id.uuidString)")!
        let bodyData = try isoEncoder.encode(payload)
        let request = makeRequest(url: url, method: "PATCH", body: bodyData)
        return try await performRequest(request, as: Employee.self)
    }
    
    func deleteEmployee(id: UUID) async throws {
        let url = URL(string: "\(adminAPIURL)/api/ios/employees/\(id.uuidString)")!
        let request = makeRequest(url: url, method: "DELETE")
        _ = try await performRequestRaw(request)
    }
    
    // MARK: - Analytics
    
    func fetchAnalytics(salonId: UUID, from: Date, to: Date) async throws -> AnalyticsResponse {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let fromStr = formatter.string(from: from)
        let toStr = formatter.string(from: to)
        let url = URL(string: "\(adminAPIURL)/api/analytics?salonId=\(salonId.uuidString)&from=\(fromStr)&to=\(toStr)")!
        let request = makeRequest(url: url)
        return try await performRequest(request, as: AnalyticsResponse.self)
    }
    
    // MARK: - Notifications
    
    func fetchNotifications(salonId: UUID) async throws -> [AppNotification] {
        let url = URL(string: "\(adminAPIURL)/api/notifications?salon_id=\(salonId.uuidString)")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        let apiResponse = try isoDecoder.decode(APIResponse<AppNotification>.self, from: data)
        return apiResponse.data ?? []
    }
    
    func markNotificationsRead(ids: [UUID]) async throws {
        let url = URL(string: "\(adminAPIURL)/api/notifications/read")!
        let body = ["ids": ids.map { $0.uuidString }]
        let bodyData = try isoEncoder.encode(body)
        let request = makeRequest(url: url, method: "PATCH", body: bodyData)
        _ = try await performRequestRaw(request)
    }
    
    // MARK: - Salon Config (Multi-Employee, Lead Time, etc.)
    
    func fetchSalonConfig(salonId: UUID) async throws -> SalonConfig {
        let url = URL(string: "\(adminAPIURL)/api/salon/multi-employee-config?salonId=\(salonId.uuidString)")!
        let request = makeRequest(url: url)
        return try await performRequest(request, as: SalonConfig.self)
    }
    
    func updateSalonConfig(salonId: UUID, config: SalonConfig) async throws -> SalonConfig {
        let url = URL(string: "\(adminAPIURL)/api/salon/multi-employee-config")!
        var payload = config
        let bodyData = try isoEncoder.encode(payload)
        let request = makeRequest(url: url, method: "PUT", body: bodyData)
        return try await performRequest(request, as: SalonConfig.self)
    }
}

// MARK: - Request Payloads

struct CreateAppointmentPayload: Codable {
    let salonId: UUID
    let customerId: UUID
    let employeeId: UUID?
    let startTime: Date
    let endTime: Date
    let status: String
    let totalPrice: Double
    let bookingSource: String
    let serviceIds: [UUID]?
    let notes: String?
    
    enum CodingKeys: String, CodingKey {
        case salonId = "salon_id"
        case customerId = "customer_id"
        case employeeId = "employee_id"
        case startTime = "start_time"
        case endTime = "end_time"
        case status
        case totalPrice = "total_price"
        case bookingSource = "booking_source"
        case serviceIds = "service_ids"
        case notes
    }
}

struct CreateBlockedSlotPayload: Codable {
    let salonId: UUID
    let employeeId: UUID?
    let startTime: Date
    let endTime: Date
    let reason: String?
    
    enum CodingKeys: String, CodingKey {
        case salonId = "salon_id"
        case employeeId = "employee_id"
        case startTime = "start_time"
        case endTime = "end_time"
        case reason
    }
}

struct CreateCustomerPayload: Codable {
    let salonId: UUID
    let name: String?
    let phoneNumber: String
    let email: String?
    
    enum CodingKeys: String, CodingKey {
        case salonId = "salon_id"
        case name
        case phoneNumber = "phone_number"
        case email
    }
}

struct CreateServicePayload: Codable {
    let salonId: UUID
    let name: String
    let category: String
    let price: Double
    let salePrice: Double?
    let durationMinutes: Int
    let description: String?
    let employeeIds: [UUID]?
    
    enum CodingKeys: String, CodingKey {
        case salonId = "salon_id"
        case name
        case category
        case price
        case salePrice = "sale_price"
        case durationMinutes = "duration_minutes"
        case description
        case employeeIds = "employee_ids"
    }
}

struct CreateEmployeePayload: Codable {
    let salonId: UUID
    let name: String
    let email: String?
    let role: String
    let workingHours: [String: OpeningPeriod]?
    
    enum CodingKeys: String, CodingKey {
        case salonId = "salon_id"
        case name
        case email
        case role
        case workingHours = "working_hours"
    }
}

// MARK: - Response Types

struct AuthSession: Codable {
    let id: UUID
    let email: String
    let name: String?
    let role: String?
    let salonId: UUID
    
    enum CodingKeys: String, CodingKey {
        case id, email, name, role
        case salonId = "salon_id"
    }
}

struct SignInResponse: Codable {
    let session: SessionInfo
}

struct SessionInfo: Codable {
    let id: UUID
    let email: String
    let name: String?
    let role: String?
    let salonId: UUID
    
    enum CodingKeys: String, CodingKey {
        case id, email, name, role
        case salonId = "salon_id"
    }
}

struct APIResponse<T: Codable>: Codable {
    let data: [T]?
    let error: String?
    let status: Int?
}

struct SingleResponse<T: Codable>: Codable {
    let data: T?
    let error: String?
    let status: Int?
}

struct AgentMessagesResponse: Codable {
    let messages: [Message]?
    let history: [Message]?
}

struct CustomerUpdateResponse: Codable {
    let customer: Customer
}

struct CustomerDetailResponse: Codable {
    let customer: Customer
    let analytics: CustomerAnalytics
    let appointments: [CustomerAppointmentRecord]
}

struct CustomersListResponse: Codable {
    let customers: [Customer]?
}

struct CustomerAnalytics: Codable {
    let totalVisits: Int
    let totalSpend: Double
    let avgSpend: Double
    let noShowRate: Int
    let cancellationRate: Int
    let visitFrequencyDays: Int?
    let daysSinceLastVisit: Int?
    let churnRisk: String
    let preferredService: String?
    let completedCount: Int
    let cancelledCount: Int
    let noShowCount: Int
}

struct CustomerAppointmentRecord: Codable, Identifiable {
    let id: UUID
    let startTime: String
    let endTime: String
    let status: String
    let totalPrice: Double
    let bookingSource: String?
    let employee: AppointmentEmployee?
    let services: [AppointmentServiceInfo]
    
    enum CodingKeys: String, CodingKey {
        case id
        case startTime = "start_time"
        case endTime = "end_time"
        case status
        case totalPrice = "total_price"
        case bookingSource = "booking_source"
        case employee
        case services
    }
}

struct AppointmentEmployee: Codable {
    let id: UUID
    let name: String
}

struct AppointmentServiceInfo: Codable {
    let id: UUID
    let name: String
    let price: Double
}

struct AnalyticsResponse: Codable {
    let totalRevenue: Double?
    let totalAppointments: Int?
    let completedCount: Int?
    let cancelledCount: Int?
    let noShowCount: Int?
    let completionRate: Double?
    let newCustomers: Int?
    let returningRate: Double?
    let avgServiceValue: Double?
    let lostRevenue: Double?
    let dailyStats: [AnalyticsDailyStat]?
    let employeeStats: [AnalyticsEmployeeStat]?
    let serviceStats: [AnalyticsServiceStat]?
    let heatmap: [AnalyticsHeatCell]?
}

struct AnalyticsDailyStat: Codable {
    let date: String
    let revenue: Double
    let appointments: Int
    let newCustomers: Int?
}

struct AnalyticsEmployeeStat: Codable {
    let id: UUID
    let name: String
    let appointments: Int
    let revenue: Double
    let completionRate: Double?
}

struct AnalyticsServiceStat: Codable {
    let id: UUID
    let name: String
    let category: String?
    let count: Int
    let revenue: Double
}

struct AnalyticsHeatCell: Codable {
    let day: Int
    let hour: Int
    let count: Int
}

struct AppNotification: Identifiable, Codable {
    let id: UUID
    let salonId: UUID
    let type: String
    let title: String
    let body: String?
    let readAt: Date?
    let createdAt: Date
    let metadata: [String: String]?
    
    enum CodingKeys: String, CodingKey {
        case id
        case salonId = "salon_id"
        case type
        case title
        case body
        case readAt = "read_at"
        case createdAt = "created_at"
        case metadata
    }
}

struct SalonConfig: Codable {
    var salonId: UUID?
    var multiEmployeeEnabled: Bool?
    var maxEmployeesPerBooking: Int?
    var bufferTimeMinutes: Int?
    var minBookingLeadTimeHours: Int?
    var maxBookingAdvanceDays: Int?
    
    enum CodingKeys: String, CodingKey {
        case salonId = "salon_id"
        case multiEmployeeEnabled = "multi_employee_enabled"
        case maxEmployeesPerBooking = "max_employees_per_booking"
        case bufferTimeMinutes = "buffer_time_minutes"
        case minBookingLeadTimeHours = "min_booking_lead_time_hours"
        case maxBookingAdvanceDays = "max_booking_advance_days"
    }
}

// MARK: - Error Types

enum APIError: Error, LocalizedError {
    case invalidResponse
    case unauthorized
    case serverError(String)
    case networkError(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from server"
        case .unauthorized:
            return "Authentication failed. Please sign in again."
        case .serverError(let message):
            return "Server error: \(message)"
        case .networkError(let message):
            return "Network error: \(message)"
        }
    }
}
