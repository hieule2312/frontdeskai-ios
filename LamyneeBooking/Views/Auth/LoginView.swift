import SwiftUI
import AuthenticationServices

struct LoginView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var email = ""
    @State private var password = ""
    @State private var showBypass = false
    
    var body: some View {
        ZStack {
            // Elegant background champagne mesh
            Color(hex: "F7F3F0")
                .ignoresSafeArea()
            
            // Decorative background lights
            VStack {
                HStack {
                    Circle()
                        .fill(Color(hex: "D18A90").opacity(0.12))
                        .frame(width: 320, height: 320)
                        .blur(radius: 80)
                        .offset(x: -80, y: -80)
                    Spacer()
                }
                Spacer()
                HStack {
                    Spacer()
                    Circle()
                        .fill(Color(hex: "D4A5C9").opacity(0.1))
                        .frame(width: 320, height: 320)
                        .blur(radius: 80)
                        .offset(x: 80, y: 80)
                }
            }
            .ignoresSafeArea()
            
            VStack(spacing: 32) {
                Spacer()
                
                // Branding Header
                VStack(spacing: 16) {
                    // Logo Box
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(Color(hex: "D18A90"))
                            .frame(width: 80, height: 80)
                            .shadow(color: Color(hex: "D18A90").opacity(0.3), radius: 15, x: 0, y: 10)
                        
                        Text("L")
                            .font(.system(size: 40, weight: .black))
                            .foregroundColor(.white)
                    }
                    
                    Text("Lamynee Booking")
                        .font(.system(size: 32, weight: .black))
                        .foregroundColor(Color(hex: "1E293B"))
                        .tracking(-0.5)
                    
                    Text("Salon Owner Portal")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Color(hex: "64748B"))
                        .tracking(1.5)
                        .textCase(.uppercase)
                }
                .padding(.top, 40)
                
                Spacer()
                
                // Form & Login Buttons Block
                VStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Welcome Back")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(Color(hex: "1E293B"))
                        
                        Text("Sign in to manage appointments, configure team shifts, and reply to client inquiries.")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(Color(hex: "64748B"))
                            .lineSpacing(4)
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 12)
                    
                    // Native Apple Sign-In Button
                    SignInWithAppleButton(.signIn) { request in
                        request.requestedScopes = [.email, .fullName]
                        // Store random nonce value in request (required by Supabase)
                        // In actual application, retrieve/store a cryptographic nonce
                        let nonce = "secure-random-nonce-key-placeholder"
                        request.nonce = nonce
                    } onCompletion: { result in
                        switch result {
                        case .success(let authorization):
                            if let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential,
                               let identityTokenData = appleIDCredential.identityToken,
                               let identityTokenString = String(data: identityTokenData, encoding: .utf8) {
                                
                                let authorizationCode = appleIDCredential.authorizationCode != nil ? String(data: appleIDCredential.authorizationCode!, encoding: .utf8) : nil
                                authViewModel.handleAppleSignIn(idToken: identityTokenString, accessToken: authorizationCode)
                            }
                        case .failure(let error):
                            print("Apple authorization failed: \(error.localizedDescription)")
                        }
                    }
                    .frame(height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .signInWithAppleButtonStyle(.black)
                    
                    // Custom Google Sign-In Button
                    Button {
                        authViewModel.handleGoogleSignIn()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "g.circle.fill") // Placeholder for Google Icon
                                .font(.system(size: 22))
                            Text("Continue with Google")
                                .font(.system(size: 16, weight: .bold))
                        }
                        .foregroundColor(Color(hex: "1E293B"))
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color(hex: "E2E8F0"), lineWidth: 1)
                        )
                    }
                    
                    // Local Developer Bypass Panel
                    VStack(spacing: 12) {
                        Button {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                showBypass.toggle()
                            }
                        } label: {
                            HStack {
                                Image(systemName: "ladybug.fill")
                                    .foregroundColor(.orange)
                                Text(showBypass ? "Hide Local Developer Bypass" : "Show Local Developer Bypass")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Color(hex: "64748B"))
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(Color(hex: "94A3B8"))
                                    .rotationEffect(.degrees(showBypass ? 90 : 0))
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 4)
                        }
                        
                        if showBypass {
                            VStack(spacing: 12) {
                                TextField("Developer Email", text: $email)
                                    .keyboardType(.emailAddress)
                                    .autocapitalization(.none)
                                    .disableAutocorrection(true)
                                    .padding()
                                    .background(Color(hex: "F8FAFC"))
                                    .cornerRadius(12)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color(hex: "E2E8F0"), lineWidth: 1)
                                    )
                                
                                SecureField("Password", text: $password)
                                    .padding()
                                    .background(Color(hex: "F8FAFC"))
                                    .cornerRadius(12)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color(hex: "E2E8F0"), lineWidth: 1)
                                    )
                                
                                Button {
                                    authViewModel.handleEmailSignIn(email: email, password: password)
                                } label: {
                                    Text("Sign In with Email")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 48)
                                        .background(Color(hex: "D18A90"))
                                        .cornerRadius(12)
                                }
                                .disabled(email.isEmpty || password.isEmpty)
                                .opacity(email.isEmpty || password.isEmpty ? 0.6 : 1.0)
                            }
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(.top, 6)
                }
                .padding(28)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                .shadow(color: Color.black.opacity(0.04), radius: 25, x: 0, y: 15)
                .padding(.horizontal, 20)
                
                // Role Guard Error Display
                if let error = authViewModel.authError {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.red)
                            .font(.system(size: 16))
                        Text(error)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.red)
                            .multilineTextAlignment(.leading)
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(Color.red.opacity(0.08))
                    .cornerRadius(16)
                    .padding(.horizontal, 24)
                    .transition(.opacity.combined(with: .scale))
                }
                
                Spacer()
                
                // Legal Disclaimer Footer
                VStack(spacing: 8) {
                    Text("Secure access and strict salon-tenant boundaries apply.")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Color(hex: "94A3B8"))
                    
                    Text("Lamynee Beauty · All rights reserved 2026")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color(hex: "CBD5E1"))
                        .tracking(1)
                }
                .padding(.bottom, 20)
            }
            
            // Loading Overlay
            if authViewModel.isLoading {
                ZStack {
                    Color.black.opacity(0.2)
                        .ignoresSafeArea()
                    
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.3)
                            .tint(Color(hex: "D18A90"))
                        Text("Verifying Permissions…")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Color(hex: "64748B"))
                    }
                    .padding(28)
                    .background(Color.white)
                    .cornerRadius(24)
                    .shadow(radius: 20)
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: authViewModel.authError)
    }
}

// SwiftUI hex color extension helper
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
#Preview {
    LoginView()
        .environmentObject(AuthViewModel())
}
