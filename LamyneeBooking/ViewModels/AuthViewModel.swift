import Foundation
import SwiftUI
import AuthenticationServices

@MainActor
class AuthViewModel: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    private var webAuthentication: ASWebAuthenticationSession?
    private var googleVerifier: String?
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

    var isOwnerOrAdmin: Bool { userRole == "owner" || userRole == "admin" }
    var sessionEmail: String { UserDefaults.standard.string(forKey: sessionEmailKey) ?? "" }
    
    /// Checks session status on startup from persisted credentials
    func checkActiveSession() {
        #if DEBUG
        if !ProcessInfo.processInfo.arguments.contains("--disable-local-dev") {
            if !isAuthenticated { startLocalDevelopment() }
            return
        }
        #endif
        guard SessionVault.shared.load() != nil else {
            isAuthenticated = false
            return
        }
        
        // Restore session from persisted state
        Task {
            isLoading = true
            do {
                let identity = try await apiService.restoredSession()
                let salons = try await apiService.fetchSalons()
                self.salons = salons
                self.userRole = identity.role ?? "employee"
                UserDefaults.standard.set(identity.email, forKey: sessionEmailKey)
                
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
    
    #if DEBUG
    func startLocalDevelopment() {
        guard !isLoading else { return }
        isLoading = true
        authError = nil
        LocalDevelopmentSession.shared.setEnabled(true)
        Task {
            do {
                let identity = try await apiService.localDevelopmentIdentity()
                await loadSalonContext(session: identity)
            } catch {
                LocalDevelopmentSession.shared.setEnabled(false)
                authError = "Local backend: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }
    #endif

    /// Processes native Apple login
    func handleAppleSignIn(idToken: String, accessToken: String?, nonce: String? = nil) {
        Task {
            isLoading = true
            authError = nil
            do {
                let session = try await apiService.signInWithApple(idToken: idToken, accessToken: accessToken, nonce: nonce)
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
        guard !isLoading else { return }
        isLoading = true
        authError = nil
        Task {
            do {
                let verifier = try AuthenticationNonce.generate()
                googleVerifier = verifier
                let url = try await apiService.googleAuthorizationURL(challenge: AuthenticationNonce.pkceChallenge(verifier))
                let browser = ASWebAuthenticationSession(url: url, callbackURLScheme: "lamyneebooking") { [weak self] callback, error in
                    Task { @MainActor in
                        guard let self else { return }
                        if let callback { self.handleOAuthCallback(callback) }
                        else {
                            self.googleVerifier = nil
                            self.webAuthentication = nil
                            self.isLoading = false
                            if (error as? ASWebAuthenticationSessionError)?.code != .canceledLogin { self.authError = error?.localizedDescription ?? "Google sign-in could not be completed." }
                        }
                    }
                }
                browser.presentationContextProvider = self
                webAuthentication = browser
                guard browser.start() else { throw APIError.serverError("Unable to open secure Google sign-in.") }
            } catch {
                googleVerifier = nil
                webAuthentication = nil
                isLoading = false
                authError = error.localizedDescription
            }
        }
    }

    func handleOAuthCallback(_ url: URL) {
        guard url.scheme == "lamyneebooking", url.host == "auth", url.path == "/callback",
              let verifier = googleVerifier else { return }
        googleVerifier = nil
        webAuthentication = nil
        let parameters = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard let code = parameters.first(where: { $0.name == "code" })?.value else {
            isLoading = false
            authError = "Google sign-in was not completed. Please try again."
            return
        }
        Task {
            do {
                let authenticated = try await apiService.exchangeGoogleCode(code, verifier: verifier)
                await loadSalonContext(session: authenticated)
            } catch { isLoading = false; authError = error.localizedDescription }
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow) ?? ASPresentationAnchor()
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
            userRole = session.role ?? "employee"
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
            apiService.signOut()
            PushNotificationService.shared.reset()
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
        UserDefaults.standard.set(role ?? "employee", forKey: sessionRoleKey)
    }
    
    private func clearPersistedSession() {
        UserDefaults.standard.removeObject(forKey: sessionEmailKey)
        UserDefaults.standard.removeObject(forKey: sessionSalonIdKey)
        UserDefaults.standard.removeObject(forKey: sessionRoleKey)
    }
}
