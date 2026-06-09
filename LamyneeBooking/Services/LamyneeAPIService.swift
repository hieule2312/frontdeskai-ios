import Foundation

class LamyneeAPIService: ObservableObject {
    static let shared = LamyneeAPIService()
    
    private let adminAPIURL: String
    private let iosAppKey: String
    private let session: URLSession
    
    private init() {
        self.adminAPIURL = Bundle.main.object(forInfoDictionaryKey: "AdminAPIURL") as? String ?? "http://localhost:3001"
        let bundleKey = Bundle.main.object(forInfoDictionaryKey: "IOSAppKey") as? String ?? ""
        self.iosAppKey = bundleKey.isEmpty ? "7f8e9d0c1b2a3c4d5e6f78901234567890abcdef1234567890abcdef12345678" : bundleKey
        self.session = URLSession(configuration: .default)
        
        // Debug: Print the loaded values
        print("🔑 LamyneeAPIService Debug:")
        print("   AdminAPIURL: \(adminAPIURL)")
        print("   Bundle IOSAppKey: \(bundleKey.isEmpty ? "EMPTY" : bundleKey)")
        print("   Final IOSAppKey: \(iosAppKey)")
    }
    
    // MARK: - iOS App Authentication Headers
    
    private func makeIOSAppHeaders() -> [String: String] {
        let headers = [
            "Content-Type": "application/json",
            "x-ios-app-key": iosAppKey,
            "User-Agent": "Lamynee-iOS/1.0"
        ]
        print("🔑 Request Headers: \(headers)")
        return headers
    }
    
    // MARK: - Authentication
    
    func getCurrentSession() async -> Session? {
        // For now, return a mock session - this will be implemented based on backend auth
        return Session(id: UUID(), email: "user@example.com", salonId: UUID())
    }
    
    func signInWithApple(idToken: String, accessToken: String?) async throws -> Session {
        // For now, use email sign-in with a placeholder email
        // TODO: Implement proper Apple Sign-In with backend
        return try await signInWithEmail(email: "apple@user.com", password: "apple")
    }
    
    func signInWithGoogle() async throws -> Session {
        // For now, use email sign-in with a placeholder email
        // TODO: Implement proper Google Sign-In with backend
        return try await signInWithEmail(email: "google@user.com", password: "google")
    }
    
    func signInWithEmail(email: String, password: String) async throws -> Session {
        let url = URL(string: "\(adminAPIURL)/api/auth/signin")!
        var request = URLRequest(url: url, headers: makeIOSAppHeaders())
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let requestBody = ["email": email, "password": password]
        request.httpBody = try JSONEncoder().encode(requestBody)
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            let result = try JSONDecoder().decode(SignInResponse.self, from: data)
            return Session(id: result.session.id, email: result.session.email, salonId: result.session.salonId)
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService signInWithEmail error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    func signOut() async throws {
        // This will be implemented based on backend authentication endpoints
    }
    
    func fetchUserRole(email: String, userId: UUID) async throws -> (role: String, salonId: UUID)? {
        // For now, return admin role since we're using the authentication endpoint
        // that already validates the user exists in the employees table
        return ("admin", UUID())
    }
    
    // MARK: - Salon Data
    
    func fetchSalons() async throws -> [Salon] {
        let url = URL(string: "\(adminAPIURL)/api/salons")!
        let request = URLRequest(url: url, headers: makeIOSAppHeaders())
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            return try JSONDecoder().decode([Salon].self, from: data)
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService fetchSalons error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    func fetchSalon(id: UUID) async throws -> Salon {
        let url = URL(string: "\(adminAPIURL)/api/salons/\(id.uuidString)")!
        let request = URLRequest(url: url, headers: makeIOSAppHeaders())
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            return try JSONDecoder().decode(Salon.self, from: data)
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService fetchSalon error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    // MARK: - Appointments
    
    func fetchAppointments(salonId: UUID, date: Date) async throws -> [Appointment] {
        let formatter = ISO8601DateFormatter()
        let dateString = formatter.string(from: date)
        let url = URL(string: "\(adminAPIURL)/api/appointments?salon_id=\(salonId.uuidString)&date=\(dateString)")!
        let request = URLRequest(url: url, headers: makeIOSAppHeaders())
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            let apiResponse = try JSONDecoder().decode(APIResponse<Appointment>.self, from: data)
            return apiResponse.data ?? []
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService fetchAppointments error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    func createAppointment(_ appointment: Appointment) async throws -> Appointment {
        let url = URL(string: "\(adminAPIURL)/api/appointments")!
        var request = URLRequest(url: url, headers: makeIOSAppHeaders())
        request.httpMethod = "POST"
        
        do {
            request.httpBody = try JSONEncoder().encode(appointment)
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 || httpResponse.statusCode == 201 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            return try JSONDecoder().decode(Appointment.self, from: data)
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService createAppointment error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    func updateAppointmentStatus(_ appointment: Appointment, status: AppointmentStatus) async throws -> Appointment {
        let url = URL(string: "\(adminAPIURL)/api/appointments/\(appointment.id.uuidString)")!
        var request = URLRequest(url: url, headers: makeIOSAppHeaders())
        request.httpMethod = "PATCH"
        
        do {
            let updateData = ["status": status.rawValue]
            request.httpBody = try JSONEncoder().encode(updateData)
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            return try JSONDecoder().decode(Appointment.self, from: data)
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService updateAppointmentStatus error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    func deleteAppointment(id: UUID) async throws {
        let url = URL(string: "\(adminAPIURL)/api/appointments/\(id.uuidString)")!
        var request = URLRequest(url: url, headers: makeIOSAppHeaders())
        request.httpMethod = "DELETE"
        
        do {
            let (_, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 || httpResponse.statusCode == 204 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService deleteAppointment error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    // MARK: - Customers
    
    func fetchCustomers(salonId: UUID) async throws -> [Customer] {
        let url = URL(string: "\(adminAPIURL)/api/customers?salon_id=\(salonId.uuidString)")!
        let request = URLRequest(url: url, headers: makeIOSAppHeaders())
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            let apiResponse = try JSONDecoder().decode(APIResponse<Customer>.self, from: data)
            return apiResponse.data ?? []
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService fetchCustomers error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    func createCustomer(_ customer: Customer) async throws -> Customer {
        let url = URL(string: "\(adminAPIURL)/api/customers")!
        var request = URLRequest(url: url, headers: makeIOSAppHeaders())
        request.httpMethod = "POST"
        
        do {
            request.httpBody = try JSONEncoder().encode(customer)
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 || httpResponse.statusCode == 201 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            return try JSONDecoder().decode(Customer.self, from: data)
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService createCustomer error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    // MARK: - Messages (WhatsApp)
    
    func fetchMessages(customerId: UUID) async throws -> [Message] {
        let url = URL(string: "\(adminAPIURL)/api/messages?customer_id=\(customerId.uuidString)")!
        let request = URLRequest(url: url, headers: makeIOSAppHeaders())
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            let apiResponse = try JSONDecoder().decode(APIResponse<Message>.self, from: data)
            return apiResponse.data ?? []
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService fetchMessages error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    func sendMessage(customerId: UUID, content: String) async throws -> Message {
        let url = URL(string: "\(adminAPIURL)/api/send")!
        var request = URLRequest(url: url, headers: makeIOSAppHeaders())
        request.httpMethod = "POST"
        
        do {
            let body = ["customerId": customerId.uuidString, "content": content]
            request.httpBody = try JSONEncoder().encode(body)
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            return try JSONDecoder().decode(Message.self, from: data)
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService sendMessage error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    func toggleHandoffMode(customerId: UUID, mode: AIHandoffMode) async throws {
        let url = URL(string: "\(adminAPIURL)/api/agent/handoff")!
        var request = URLRequest(url: url, headers: makeIOSAppHeaders())
        request.httpMethod = "PATCH"
        
        do {
            let body = ["customerId": customerId.uuidString, "mode": mode.rawValue]
            request.httpBody = try JSONEncoder().encode(body)
            let (_, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService toggleHandoffMode error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    // MARK: - Services
    
    func fetchServices(salonId: UUID) async throws -> [Service] {
        let url = URL(string: "\(adminAPIURL)/api/services?salon_id=\(salonId.uuidString)")!
        let request = URLRequest(url: url, headers: makeIOSAppHeaders())
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            let apiResponse = try JSONDecoder().decode(APIResponse<Service>.self, from: data)
            return apiResponse.data ?? []
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService fetchServices error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
    
    // MARK: - Employees
    
    func fetchEmployees(salonId: UUID) async throws -> [Employee] {
        let url = URL(string: "\(adminAPIURL)/api/employees?salon_id=\(salonId.uuidString)")!
        let request = URLRequest(url: url, headers: makeIOSAppHeaders())
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw APIError.unauthorized
                }
                throw APIError.serverError("HTTP \(httpResponse.statusCode)")
            }
            
            let apiResponse = try JSONDecoder().decode(APIResponse<Employee>.self, from: data)
            return apiResponse.data ?? []
        } catch {
            if error is APIError {
                throw error
            }
            print("LamyneeAPIService fetchEmployees error: \(error)")
            throw APIError.networkError(error.localizedDescription)
        }
    }
}

// MARK: - Supporting Types

struct Session: Codable {
    let id: UUID
    let email: String
    let salonId: UUID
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
}

// Response models matching frontdeskai API patterns
struct APIResponse<T: Codable>: Codable {
    let data: [T]?
    let error: String?
    let status: Int?
}

struct AgentResponse<T: Codable>: Codable {
    let messages: [T]?
    let history: [T]?
    let customer: Customer?
    let lastMessageAt: String?
}

// Custom error types for better error handling
enum APIError: Error, LocalizedError {
    case invalidResponse
    case unauthorized
    case serverError(String)
    case networkError(String)
    case notImplemented
    
    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from server"
        case .unauthorized:
            return "Authentication failed. Please check your app configuration."
        case .serverError(let message):
            return "Server error: \(message)"
        case .networkError(let message):
            return "Network error: \(message)"
        case .notImplemented:
            return "This feature is not yet implemented."
        }
    }
}

extension URLRequest {
    init(url: URL, headers: [String: String]) {
        self.init(url: url)
        headers.forEach { setValue($0.value, forHTTPHeaderField: $0.key) }
    }
}
