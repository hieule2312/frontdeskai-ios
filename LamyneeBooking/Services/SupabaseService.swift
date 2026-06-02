import Foundation
import Supabase

class SupabaseService: ObservableObject {
    static let shared = SupabaseService()
    
    let client: SupabaseClient
    
    // Read keys (prefilled with local developer defaults from the web env)
    private static let defaultURL = "http://127.0.0.1:54321"
    private static let defaultAnonKey = "sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH"
    
    private init() {
        // Retrieve values from Info.plist or config files if available, otherwise use defaults
        let urlString = Bundle.main.object(forInfoDictionaryKey: "SupabaseURL") as? String ?? Self.defaultURL
        let anonKey = Bundle.main.object(forInfoDictionaryKey: "SupabaseAnonKey") as? String ?? Self.defaultAnonKey
        
        guard let url = URL(string: urlString) else {
            fatalError("Invalid Supabase URL: \(urlString)")
        }
        
        self.client = SupabaseClient(
            supabaseURL: url,
            supabaseKey: anonKey
        )
    }
    
    // MARK: - Auth Actions
    
    /// Checks if a session is currently active and valid.
    func getCurrentSession() async -> Session? {
        do {
            return try await client.auth.session
        } catch {
            print("Supabase Session fetch error: \(error)")
            return nil
        }
    }
    
    /// native Apple Login token exchange with Supabase
    func signInWithApple(idToken: String, accessToken: String?) async throws -> Session {
        // Exchange Apple credentials via OIDC Identity Provider
        return try await client.auth.signInWithIdToken(
            credentials: .init(
                provider: .apple,
                idToken: idToken,
                accessToken: accessToken
            )
        )
    }
    
    /// Native Google Login OAuth flow with web redirection callback
    func signInWithGoogle() async throws {
        // Trigger secure browser-based OAuth session redirects
        try await client.auth.signInWithOAuth(
            provider: .google,
            redirectTo: URL(string: "com.lamynee.LamyneeBooking://login-callback")!
        )
    }
    
    /// Email and password Sign-in for local developer bypass
    func signInWithEmail(email: String, password: String) async throws -> Session {
        return try await client.auth.signIn(
            email: email,
            password: password
        )
    }
    
    /// Sign out the current user session
    func signOut() async throws {
        try await client.auth.signOut()
    }
    
    // MARK: - Database Guards & Role Checks
    
    /// Queries the employees table to fetch the role associated with the logged-in user email.
    /// If user is not listed or is not an 'owner' or 'admin', access will be denied.
    func fetchUserRole(email: String, userId: UUID) async throws -> (role: String, salonId: UUID)? {
        // 1. Attempt checking by user_id
        let employees: [EmployeeRecord] = try await client
            .from("employees")
            .select("role, salon_id")
            .eq("user_id", value: userId.uuidString)
            .execute()
            .value
        
        if let first = employees.first, let salonId = first.salonId {
            return (first.role, salonId)
        }
        
        // 2. Fallback check by email (in case auth signup succeeded but user_id was not yet backfilled)
        let fallbackEmployees: [EmployeeRecord] = try await client
            .from("employees")
            .select("role, salon_id")
            .eq("email", value: email)
            .execute()
            .value
            
        if let first = fallbackEmployees.first, let salonId = first.salonId {
            return (first.role, salonId)
        }
        
        return nil
    }
    
    /// Fetches all salons available (for admins) or a specific salon.
    func fetchSalons() async throws -> [Salon] {
        return try await client
            .from("salons")
            .select()
            .order("name")
            .execute()
            .value
    }
    
    func fetchSalon(id: UUID) async throws -> Salon {
        return try await client
            .from("salons")
            .select()
            .eq("id", value: id.uuidString)
            .single()
            .execute()
            .value
    }
}

// Private Decodable struct to parse employee roles quickly in the service check
struct EmployeeRecord: Codable {
    let role: String
    let salonId: UUID?
    
    enum CodingKeys: String, CodingKey {
        case role
        case salonId = "salon_id"
    }
}
