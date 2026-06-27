import Foundation
import SwiftUI
import AuthenticationServices

@MainActor
class AuthViewModel: ObservableObject {
    @Published var isAuthenticated = false
    @Published var isLoading = false
    @Published var authError: String? = nil
    
    @Published var userRole: String? = nil
    @Published var salons: [Salon] = []
    @Published var selectedSalon: Salon? = nil
    
    // Session persistence
    private let sessionEmailKey = "lamynee_session_email"
    private let sessionSalonIdKey = "lamynee_session_salon_id"
    private let sessionRoleKey = "lamynee_session_role"
    
    private let apiService = LamyneeAPIService.shared
    
    /// Checks session status on startup from persisted credentials
    func checkActiveSession() {
        guard let email = UserDefaults.standard.string(forKey: sessionEmailKey),
              !email.isEmpty else {
            isAuthenticated = false
            return
        }
        
        // Restore session from persisted state
        Task {
            isLoading = true
            do {
                let salons = try await apiService.fetchSalons()
                self.salons = salons
                self.userRole = UserDefaults.standard.string(forKey: sessionRoleKey) ?? "admin"
                
                if let savedSalonId = UserDefaults.standard.string(forKey: sessionSalonIdKey),
                   let salonUUID = UUID(uuidString: savedSalonId),
                   let salon = salons.first(where: { $0.id == salonUUID }) {
                    self.selectedSalon = salon
                } else if let first = salons.first {
                    self.selectedSalon = first
                }
                
                self.isAuthenticated = true
            } catch {
                // Session expired or invalid — clear persisted data
                clearPersistedSession()
                self.isAuthenticated = false
            }
            isLoading = false
        }
    }
    
    /// Processes native Apple login
    func handleAppleSignIn(idToken: String, accessToken: String?) {
        Task {
            isLoading = true
            authError = nil
            do {
                let session = try await apiService.signInWithApple(idToken: idToken, accessToken: accessToken)
                await loadSalonContext(session: session)
            } catch {
                authError = "Apple Sign-In failed: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }
    
    /// Processes Google OAuth login with ID token
    func handleGoogleSignIn(idToken: String) {
        Task {
            isLoading = true
            authError = nil
            do {
                let session = try await apiService.signInWithGoogle(idToken: idToken)
                await loadSalonContext(session: session)
            } catch {
                authError = "Google Sign-In failed: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }
    
    /// Initiates Google Sign-In by opening the web-based OAuth flow
    func handleGoogleSignIn() {
        guard let adminURL = Bundle.main.object(forInfoDictionaryKey: "AdminAPIURL") as? String else {
            authError = "Configuration error: Admin API URL not set"
            return
        }
        
        let callbackScheme = "lamyneebooking"
        let authURL = "\(adminURL)/api/auth/google?redirect_uri=\(callbackScheme)://auth/callback"
        
        if let url = URL(string: authURL) {
            UIApplication.shared.open(url)
        }
    }
    
    /// Processes local email/password Sign-in
    func handleEmailSignIn(email: String, password: String) {
        Task {
            isLoading = true
            authError = nil
            do {
                let session = try await apiService.signInWithEmail(email: email, password: password)
                await loadSalonContext(session: session)
            } catch {
                authError = "Login failed: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }
    
    /// Loads salon context after successful authentication
    private func loadSalonContext(session: AuthSession) async {
        do {
            userRole = session.role ?? "admin"
            salons = try await apiService.fetchSalons()
            
            if let salon = salons.first(where: { $0.id == session.salonId }) {
                selectedSalon = salon
            } else if let first = salons.first {
                selectedSalon = first
            }
            
            // Persist session
            persistSession(email: session.email, salonId: selectedSalon?.id, role: userRole)
            
            isAuthenticated = true
        } catch {
            authError = "Failed loading salon data: \(error.localizedDescription)"
            isAuthenticated = false
        }
        isLoading = false
    }
    
    /// Selects another salon (available to admin roles)
    func selectSalon(_ salon: Salon) {
        self.selectedSalon = salon
        UserDefaults.standard.set(salon.id.uuidString, forKey: sessionSalonIdKey)
    }
    
    /// Logs out current user session
    func logOut() {
        Task {
            isLoading = true
            try? await apiService.signOut()
            clearPersistedSession()
            self.isAuthenticated = false
            self.selectedSalon = nil
            self.userRole = nil
            self.salons = []
            isLoading = false
        }
    }
    
    // MARK: - Session Persistence Helpers
    
    private func persistSession(email: String, salonId: UUID?, role: String?) {
        UserDefaults.standard.set(email, forKey: sessionEmailKey)
        UserDefaults.standard.set(salonId?.uuidString ?? "", forKey: sessionSalonIdKey)
        UserDefaults.standard.set(role ?? "admin", forKey: sessionRoleKey)
    }
    
    private func clearPersistedSession() {
        UserDefaults.standard.removeObject(forKey: sessionEmailKey)
        UserDefaults.standard.removeObject(forKey: sessionSalonIdKey)
        UserDefaults.standard.removeObject(forKey: sessionRoleKey)
    }
}
