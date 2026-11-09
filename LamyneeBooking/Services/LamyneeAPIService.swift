import Foundation

class LamyneeAPIService: ObservableObject {
    static let shared = LamyneeAPIService()
    
    private let configuredAPIURL: String
    private var isLocalDevelopment: Bool {
        #if DEBUG
        return LocalDevelopmentSession.shared.isEnabled
        #else
        return false
        #endif
    }
    private var adminAPIURL: String {
        #if DEBUG
        if isLocalDevelopment { return LocalDevelopmentSession.baseURL }
        #endif
        return configuredAPIURL
    }
    private let session: URLSession
    private let refreshCoordinator = SessionRefreshCoordinator()
    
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
        self.configuredAPIURL = Bundle.main.object(forInfoDictionaryKey: "AdminAPIURL") as? String ?? "http://localhost:3001"
        
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)
    }
    
    // MARK: - iOS App Authentication Headers
    
    private func makeIOSAppHeaders(authenticated: AuthSession?) -> [String: String] {
        var headers = ["Content-Type": "application/json", "User-Agent": "Lamynee-iOS/1.0"]
        #if DEBUG
        if isLocalDevelopment {
            headers["x-lamynee-local-user"] = LocalDevelopmentSession.userID
            headers["x-lamynee-local-mode"] = "ui-preview"
            return headers
        }
        #endif
        if let token = authenticated?.accessToken { headers["Authorization"] = "Bearer \(token)" }
        return headers
    }
    
    private func makeRequest(url: URL, method: String = "GET", body: Data? = nil) -> URLRequest {
        let authenticated = isLocalDevelopment ? nil : SessionVault.shared.load()
        let request = NSMutableURLRequest(url: url)
        request.httpMethod = method
        for (key, value) in makeIOSAppHeaders(authenticated: authenticated) {
            request.setValue(value, forHTTPHeaderField: key)
        }
        if let authenticated { URLProtocol.setProperty(authenticated.id.uuidString, forKey: "LamyneeSessionUser", in: request) }
        request.httpBody = body
        return request as URLRequest
    }
    
    private func performRequest<T: Decodable>(_ request: URLRequest, as type: T.Type) async throws -> T {
        let (data, _) = try await performRequestRaw(request)
        return try isoDecoder.decode(T.self, from: data)
    }
    
    private func performRequestRaw(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var current = request
        for attempt in 0...1 {
            let (data, response) = try await session.data(for: current)
            guard let response = response as? HTTPURLResponse else { throw APIError.invalidResponse }
            let path = current.url?.path ?? ""
            let canRefresh = !isLocalDevelopment && (!path.contains("/auth/") || path.hasSuffix("/session") || path.hasSuffix("/signout"))
            if response.statusCode == 401, attempt == 0, canRefresh, SessionVault.shared.load()?.refreshToken != nil {
                guard let expected = URLProtocol.property(forKey: "LamyneeSessionUser", in: request) as? String,
                      SessionVault.shared.load()?.id.uuidString == expected else { throw APIError.unauthorized }
                let latest = SessionVault.shared.load()?.accessToken
                if request.value(forHTTPHeaderField: "Authorization") == latest.map({ "Bearer \($0)" }) {
                    _ = try await refreshCoordinator.refresh { try await self.refreshSession() }
                }
                guard let renewed = SessionVault.shared.load(), renewed.id.uuidString == expected, let token = renewed.accessToken else { throw APIError.unauthorized }
                current.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                continue
            }
            guard (200...299).contains(response.statusCode) else {
                if response.statusCode == 401 { throw APIError.unauthorized }
                struct Failure: Decodable { let error: String }
                let message = (try? JSONDecoder().decode(Failure.self, from: data).error).map { String($0.prefix(500)) } ?? "HTTP \(response.statusCode)"
                throw APIError.serverError(message)
            }
            return (data, response)
        }
        throw APIError.unauthorized
    }
    
    // MARK: - Authentication
    
    func signInWithApple(idToken: String, accessToken: String?, nonce: String? = nil) async throws -> AuthSession {
        let url = URL(string: "\(adminAPIURL)/api/ios/auth/signin")!
        var body: [String: Any] = [
            "provider": "apple",
            "id_token": idToken,
            "access_token": accessToken ?? ""
        ]
        if let nonce { body["nonce"] = nonce }
        let bodyData = try JSONSerialization.data(withJSONObject: body)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        let result = try await performRequest(request, as: SignInResponse.self)
        let authenticated = AuthSession(
            id: result.session.id,
            email: result.session.email,
            name: result.session.name,
            role: result.session.role,
            salonId: result.session.salonId,
            accessToken: result.session.accessToken,
            refreshToken: result.session.refreshToken,
            expiresAt: result.session.expiresAt
        )
        guard authenticated.accessToken != nil, authenticated.refreshToken != nil else { throw APIError.invalidResponse }
        try SessionVault.shared.save(authenticated)
        return authenticated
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
        let authenticated = AuthSession(
            id: result.session.id,
            email: result.session.email,
            name: result.session.name,
            role: result.session.role,
            salonId: result.session.salonId,
            accessToken: result.session.accessToken,
            refreshToken: result.session.refreshToken,
            expiresAt: result.session.expiresAt
        )
        guard authenticated.accessToken != nil, authenticated.refreshToken != nil else { throw APIError.invalidResponse }
        try SessionVault.shared.save(authenticated)
        return authenticated
    }
    
    func signInWithEmail(email: String, password: String) async throws -> AuthSession {
        let url = URL(string: "\(adminAPIURL)/api/ios/auth/signin")!
        let body = ["email": email, "password": password]
        let bodyData = try isoEncoder.encode(body)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        let result = try await performRequest(request, as: SignInResponse.self)
        let authenticated = AuthSession(
            id: result.session.id,
            email: result.session.email,
            name: result.session.name,
            role: result.session.role,
            salonId: result.session.salonId,
            accessToken: result.session.accessToken,
            refreshToken: result.session.refreshToken,
            expiresAt: result.session.expiresAt
        )
        guard authenticated.accessToken != nil, authenticated.refreshToken != nil else { throw APIError.invalidResponse }
        try SessionVault.shared.save(authenticated)
        return authenticated
    }
    
    private func refreshSession() async throws -> AuthSession {
        guard let token = SessionVault.shared.load()?.refreshToken else { throw APIError.unauthorized }
        let url = URL(string: "\(adminAPIURL)/api/ios/auth/refresh")!
        let request = makeRequest(url: url, method: "POST", body: try JSONEncoder().encode(["refresh_token": token]))
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        if response.statusCode == 401 { SessionVault.shared.clear(matchingRefreshToken: token); throw APIError.unauthorized }
        guard (200...299).contains(response.statusCode) else { throw APIError.serverError("Unable to renew your session. Please try again.") }
        let renewed = try isoDecoder.decode(SignInResponse.self, from: data).session
        guard renewed.accessToken != nil, renewed.refreshToken != nil else { throw APIError.invalidResponse }
        guard try SessionVault.shared.replace(renewed, matchingRefreshToken: token) else { throw APIError.unauthorized }
        return renewed
    }

    func restoredSession() async throws -> AuthSession {
        guard SessionVault.shared.load() != nil else { throw APIError.unauthorized }
        let url = URL(string: "\(adminAPIURL)/api/ios/auth/session")!
        var identity = try await performRequest(makeRequest(url: url), as: SignInResponse.self).session
        guard let stored = SessionVault.shared.load(), stored.id == identity.id else { throw APIError.unauthorized }
        identity.accessToken = stored.accessToken
        identity.refreshToken = stored.refreshToken
        identity.expiresAt = stored.expiresAt
        return identity
    }

    func googleAuthorizationURL(challenge: String) async throws -> URL {
        var components = URLComponents(string: "\(adminAPIURL)/api/ios/auth/authorize")!
        components.queryItems = [URLQueryItem(name: "code_challenge", value: challenge)]
        struct Authorization: Decodable { let url: URL }
        return try await performRequest(makeRequest(url: components.url!), as: Authorization.self).url
    }

    func exchangeGoogleCode(_ code: String, verifier: String) async throws -> AuthSession {
        let url = URL(string: "\(adminAPIURL)/api/ios/auth/exchange")!
        let body = try JSONEncoder().encode(["code": code, "code_verifier": verifier])
        let authenticated = try await performRequest(makeRequest(url: url, method: "POST", body: body), as: SignInResponse.self).session
        guard authenticated.accessToken != nil, authenticated.refreshToken != nil else { throw APIError.invalidResponse }
        try SessionVault.shared.save(authenticated)
        return authenticated
    }

    #if DEBUG
    func localDevelopmentIdentity() async throws -> AuthSession {
        let url = URL(string: "\(adminAPIURL)/api/ios/auth/session")!
        let identity = try await performRequest(makeRequest(url: url), as: SignInResponse.self).session
        guard identity.id.uuidString.lowercased() == LocalDevelopmentSession.userID else { throw APIError.invalidResponse }
        return identity
    }
    #endif

    func signOut() {
        #if DEBUG
        if isLocalDevelopment { LocalDevelopmentSession.shared.setEnabled(false); return }
        #endif
        let url = URL(string: "\(adminAPIURL)/api/ios/auth/signout")!
        let request = makeRequest(url: url, method: "POST")
        SessionVault.shared.clear()
        Task { _ = try? await session.data(for: request) }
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
    
    func updateAppointment(id: UUID, fields: [String: Any]) async throws -> Appointment {
        let url = URL(string: "\(adminAPIURL)/api/ios/appointments/\(id.uuidString)")!
        let data = try JSONSerialization.data(withJSONObject: fields)
        return try await performRequest(makeRequest(url: url, method: "PATCH", body: data), as: Appointment.self)
    }

    func updateBlockedSlot(id: UUID, payload: CreateBlockedSlotPayload) async throws -> BlockedSlot {
        let url = URL(string: "\(adminAPIURL)/api/ios/blocked-slots/\(id.uuidString)")!
        guard var fields = try JSONSerialization.jsonObject(with: isoEncoder.encode(payload)) as? [String: Any] else { throw APIError.invalidResponse }
        fields["employee_id"] = payload.employeeId?.uuidString ?? NSNull()
        fields["reason"] = payload.reason ?? NSNull()
        let data = try JSONSerialization.data(withJSONObject: fields)
        return try await performRequest(makeRequest(url: url, method: "PATCH", body: data), as: BlockedSlot.self)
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
        let url = URL(string: "\(adminAPIURL)/api/ios/customers?salon_id=\(salonId.uuidString)")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        // Existing /api/ios/customers endpoint wraps the list under `customers`, not `data`.
        let response = try isoDecoder.decode(CustomersListResponse.self, from: data)
        return response.customers ?? []
    }
    
    func fetchCustomerDetail(id: UUID) async throws -> CustomerDetailResponse {
        let url = URL(string: "\(adminAPIURL)/api/ios/customers/\(id.uuidString)")!
        let request = makeRequest(url: url)
        return try await performRequest(request, as: CustomerDetailResponse.self)
    }
    
    func createCustomer(_ customer: CreateCustomerPayload) async throws -> Customer {
        let url = URL(string: "\(adminAPIURL)/api/ios/customers")!
        let bodyData = try isoEncoder.encode(customer)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        return try await performRequest(request, as: Customer.self)
    }
    
    func updateCustomer(id: UUID, fields: [String: Any]) async throws -> Customer {
        let url = URL(string: "\(adminAPIURL)/api/ios/customers/\(id.uuidString)")!
        let bodyData = try JSONSerialization.data(withJSONObject: fields)
        let request = makeRequest(url: url, method: "PATCH", body: bodyData)
        let response = try await performRequest(request, as: CustomerUpdateResponse.self)
        return response.customer
    }
    
    // MARK: - Messages (WhatsApp)
    
    func fetchInbox(salonId: UUID) async throws -> [CustomerWithLastMessage] {
        let url = URL(string: "\(adminAPIURL)/api/ios/inbox?salon_id=\(salonId.uuidString)")!
        struct Response: Decodable { let data: [InboxThreadResponse] }
        let response = try await performRequest(makeRequest(url: url), as: Response.self)
        return response.data.map { thread in
            CustomerWithLastMessage(customer: thread.customer,
                lastMessageAt: thread.lastMessage?.createdAt ?? thread.customer.createdAt,
                lastMessageContent: thread.lastMessage?.content ?? "inbox.noMessages".localized,
                lastMessageDirection: thread.lastMessage?.direction ?? .inbound,
                messages: thread.lastMessage.map { [$0] } ?? [], hasCustomerInteraction: thread.hasCustomerInteraction)
        }
    }

    func fetchMessages(customerId: UUID) async throws -> [Message] {
        let url = URL(string: "\(adminAPIURL)/api/ios/messages?customer_id=\(customerId.uuidString)")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        // Try APIResponse wrapper first, then direct array
        if let apiResponse = try? isoDecoder.decode(APIResponse<Message>.self, from: data) {
            return apiResponse.data ?? []
        }
        let agentResponse = try isoDecoder.decode(AgentMessagesResponse.self, from: data)
        return agentResponse.messages ?? []
    }
    
    func sendMessage(customerId: UUID, content: String, salonId: UUID, requestId: UUID = UUID()) async throws -> Message {
        let url = URL(string: "\(adminAPIURL)/api/ios/send")!
        let body: [String: String] = [
            "customer_id": customerId.uuidString,
            "content": content,
            "salon_id": salonId.uuidString,
            "request_id": requestId.uuidString
        ]
        let bodyData = try isoEncoder.encode(body)
        let request = makeRequest(url: url, method: "POST", body: bodyData)
        return try await performRequest(request, as: Message.self)
    }
    
    func toggleHandoffMode(customerId: UUID, mode: AIHandoffMode) async throws {
        let url = URL(string: "\(adminAPIURL)/api/ios/customers/\(customerId.uuidString)")!
        let body = ["ai_handoff_mode": mode.rawValue]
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
        let url = URL(string: "\(adminAPIURL)/api/ios/analytics?salon_id=\(salonId.uuidString)&from=\(fromStr)&to=\(toStr)")!
        let request = makeRequest(url: url)
        return try await performRequest(request, as: AnalyticsResponse.self)
    }
    
    // MARK: - Notifications
    
    func fetchNotifications(salonId: UUID) async throws -> [AppNotification] {
        let url = URL(string: "\(adminAPIURL)/api/ios/notifications?salon_id=\(salonId.uuidString)")!
        let request = makeRequest(url: url)
        let (data, _) = try await performRequestRaw(request)
        let apiResponse = try isoDecoder.decode(APIResponse<AppNotification>.self, from: data)
        return apiResponse.data ?? []
    }
    
    func markNotificationsRead(ids: [UUID]) async throws {
        let url = URL(string: "\(adminAPIURL)/api/ios/notifications/read")!
        let body = ["ids": ids.map { $0.uuidString }]
        let bodyData = try isoEncoder.encode(body)
        let request = makeRequest(url: url, method: "PATCH", body: bodyData)
        _ = try await performRequestRaw(request)
    }
    
    // MARK: - Salon Config (Multi-Employee, Lead Time, etc.)
    
    func fetchSalonConfig(salonId: UUID) async throws -> SalonConfig {
        let url = URL(string: "\(adminAPIURL)/api/ios/config?salon_id=\(salonId.uuidString)")!
        let request = makeRequest(url: url)
        return try await performRequest(request, as: SalonConfig.self)
    }
    
    func updateSalonConfig(salonId: UUID, config: SalonConfig) async throws -> SalonConfig {
        let url = URL(string: "\(adminAPIURL)/api/ios/config")!
        let payload = config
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
    var id: UUID? = nil
    
    enum CodingKeys: String, CodingKey {
        case id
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
    var id: UUID? = nil
    
    enum CodingKeys: String, CodingKey {
        case id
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
    var id: UUID? = nil
    
    enum CodingKeys: String, CodingKey {
        case id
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

struct InboxThreadResponse: Codable {
    let customer: Customer
    let lastMessage: Message?
    let hasCustomerInteraction: Bool
    enum CodingKeys: String, CodingKey {
        case customer
        case lastMessage = "last_message"
        case hasCustomerInteraction = "has_customer_interaction"
    }
}

struct AuthSession: Codable {
    let id: UUID
    let email: String
    let name: String?
    let role: String?
    let salonId: UUID
    var accessToken: String? = nil
    var refreshToken: String? = nil
    var expiresAt: Double? = nil
    
    enum CodingKeys: String, CodingKey {
        case id, email, name, role
        case salonId = "salon_id"
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresAt = "expires_at"
    }
}

struct SignInResponse: Codable {
    let session: SessionInfo
}

typealias SessionInfo = AuthSession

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
    var readAt: Date?
    let createdAt: Date
    let metadata: [String: String]?
    var customerId: UUID? = nil
    var appointmentDate: Date? = nil
    
    enum CodingKeys: String, CodingKey {
        case id
        case salonId = "salon_id"
        case type, title, body, metadata
        case readAt = "read_at"
        case createdAt = "created_at"
        case eventType = "event_type"
        case occurredAt = "occurred_at"
        case customerId = "customer_id"
        case newStartTime = "new_start_time"
        case oldStartTime = "old_start_time"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        salonId = try container.decode(UUID.self, forKey: .salonId)
        type = try container.decodeIfPresent(String.self, forKey: .type) ?? container.decode(String.self, forKey: .eventType)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? type.replacingOccurrences(of: "_", with: " ").capitalized
        body = try container.decodeIfPresent(String.self, forKey: .body)
        readAt = try container.decodeIfPresent(Date.self, forKey: .readAt)
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? container.decode(Date.self, forKey: .occurredAt)
        metadata = try? container.decode([String: String].self, forKey: .metadata)
        customerId = try container.decodeIfPresent(UUID.self, forKey: .customerId)
        appointmentDate = try container.decodeIfPresent(Date.self, forKey: .newStartTime) ?? container.decodeIfPresent(Date.self, forKey: .oldStartTime)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(salonId, forKey: .salonId)
        try container.encode(type, forKey: .type)
        try container.encode(title, forKey: .title)
        try container.encodeIfPresent(body, forKey: .body)
        try container.encodeIfPresent(readAt, forKey: .readAt)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encodeIfPresent(metadata, forKey: .metadata)
        try container.encodeIfPresent(customerId, forKey: .customerId)
        try container.encodeIfPresent(appointmentDate, forKey: .newStartTime)
    }
}

struct SalonConfig: Codable {
    var salonId: UUID?
    var multiEmployeeEnabled: Bool?
    var categoryBufferMinutes: Int?
    var bufferTimeMinutes: Int?
    var minBookingLeadTimeHours: Int?
    var maxBookingAdvanceDays: Int?
    
    enum CodingKeys: String, CodingKey {
        case salonId = "salon_id"
        case multiEmployeeEnabled = "multi_employee_enabled"
        case categoryBufferMinutes = "category_buffer_minutes"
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
