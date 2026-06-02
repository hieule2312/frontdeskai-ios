import Foundation
import SwiftUI
import Supabase

@MainActor
class AuthViewModel: ObservableObject {
    @Published var isAuthenticated = false
    @Published var isLoading = false
    @Published var authError: String? = nil
    
    @Published var userRole: String? = nil
    @Published var salons: [Salon] = []
    @Published var selectedSalon: Salon? = nil
    
    private let supabase = SupabaseService.shared
    
    /// Checks session status on startup
    func checkActiveSession() {
        Task {
            isLoading = true
            if let session = await supabase.getCurrentSession() {
                let user = session.user
                await loadSalonContext(userId: user.id, email: user.email ?? "")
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
                let response = try await supabase.signInWithApple(idToken: idToken, accessToken: accessToken)
                let user = response.user
                await loadSalonContext(userId: user.id, email: user.email ?? "")
            } catch {
                print("Apple login failure: \(error.localizedDescription)")
                authError = "Apple Sign-In failed. Please try again."
                isLoading = false
            }
        }
    }
    
    /// Processes native Google login session exchange
    func handleGoogleSignIn(idToken: String, accessToken: String?) {
        Task {
            isLoading = true
            authError = nil
            do {
                let response = try await supabase.signInWithGoogle(idToken: idToken, accessToken: accessToken)
                let user = response.user
                await loadSalonContext(userId: user.id, email: user.email ?? "")
            } catch {
                print("Google login failure: \(error.localizedDescription)")
                authError = "Google Sign-In failed. Please try again."
                isLoading = false
            }
        }
    }
    
    /// Queries database roles and sets up salon filters
    private func loadSalonContext(userId: UUID, email: String) async {
        do {
            guard let staffInfo = try await supabase.fetchUserRole(email: email, userId: userId) else {
                // Not found in employees table - reject access!
                try await supabase.signOut()
                authError = "Access Denied: You are not authorized to access this salon manager portal. Contact your salon administrator."
                isAuthenticated = false
                isLoading = false
                return
            }
            
            userRole = staffInfo.role
            
            if staffInfo.role == "admin" {
                // Admins see all salons
                salons = try await supabase.fetchSalons()
                if let first = salons.first {
                    selectedSalon = first
                }
            } else {
                // Owner/Employee is locked to their specific salon
                let salon = try await supabase.fetchSalon(id: staffInfo.salonId)
                salons = [salon]
                selectedSalon = salon
            }
            
            isAuthenticated = true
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
                try await supabase.signOut()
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
