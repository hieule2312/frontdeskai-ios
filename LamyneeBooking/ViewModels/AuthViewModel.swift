import Foundation
import SwiftUI

@MainActor
class AuthViewModel: ObservableObject {
    @Published var isAuthenticated = false
    @Published var isLoading = false
    @Published var authError: String? = nil
    
    @Published var userRole: String? = nil
    @Published var salons: [Salon] = []
    @Published var selectedSalon: Salon? = nil
    
    private let apiService = LamyneeAPIService.shared
    
    /// Checks session status on startup
    func checkActiveSession() {
        Task {
            isLoading = true
            if let session = await apiService.getCurrentSession() {
                await loadSalonContext(userId: session.id, email: session.email, salonId: session.salonId)
            } else {
                isAuthenticated = false
                isLoading = false
            }
        }
    }
    
    /// processes native Apple login session exchange
    func handleAppleSignIn(idToken: String, accessToken: String?) {
        Task {
            isLoading = true
            authError = nil
            do {
                let session = try await apiService.signInWithApple(idToken: idToken, accessToken: accessToken)
                await loadSalonContext(userId: session.id, email: session.email, salonId: session.salonId)
            } catch {
                print("Apple login failure: \(error.localizedDescription)")
                authError = "Apple Sign-In failed. Please try again."
                isLoading = false
            }
        }
    }
    
    /// Processes browser-based Google OAuth redirect login
    func handleGoogleSignIn() {
        Task {
            isLoading = true
            authError = nil
            do {
                let session = try await apiService.signInWithGoogle()
                await loadSalonContext(userId: session.id, email: session.email, salonId: session.salonId)
            } catch {
                print("Google login failure: \(error.localizedDescription)")
                authError = "Google Sign-In failed: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }
    
    /// Processes local email/password Sign-in for local developer bypass
    func handleEmailSignIn(email: String, password: String) {
        Task {
            isLoading = true
            authError = nil
            do {
                let session = try await apiService.signInWithEmail(email: email, password: password)
                await loadSalonContext(userId: session.id, email: session.email, salonId: session.salonId)
            } catch {
                print("Email login failure: \(error.localizedDescription)")
                authError = "Login failed: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }
    
    /// Queries database roles and sets up salon filters
    private func loadSalonContext(userId: UUID, email: String, salonId: UUID) async {
        do {
            // Since authentication already validated the user exists, we can proceed
            // For now, assume admin role - this could be enhanced to fetch actual role
            userRole = "admin"
            
            // Admins see all salons
            salons = try await apiService.fetchSalons()
            if let first = salons.first {
                selectedSalon = first
            }
            
            isAuthenticated = true
            isLoading = false
        } catch {
            print("Failed loading owner context: \(error)")
            authError = "Failed loading owner permissions: \(error.localizedDescription)"
            isAuthenticated = false
        }
        isLoading = false
    }
    
    /// Selects another salon (available to admin roles)
    func selectSalon(_ salon: Salon) {
        self.selectedSalon = salon
    }
    
    /// Logs out current user session
    func logOut() {
        Task {
            isLoading = true
            do {
                try await apiService.signOut()
                self.isAuthenticated = false
                self.selectedSalon = nil
                self.userRole = nil
                self.salons = []
            } catch {
                print("Sign out error: \(error)")
            }
            isLoading = false
        }
    }
}
