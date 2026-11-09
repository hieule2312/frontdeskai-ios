import SwiftUI
import AuthenticationServices

struct LoginView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var email = ""
    @State private var password = ""
    @State private var showBypass = false
    @State private var rawNonce: String?
    
    var body: some View {
        ZStack {
            // Elegant background champagne mesh
            Color.slate50
                .ignoresSafeArea()
            
            // Decorative background lights
            VStack {
                HStack {
                    Circle()
                        .fill(Color.appPrimary.opacity(0.05))
                        .frame(width: 320, height: 320)
                        .blur(radius: 80)
                        .offset(x: -80, y: -80)
                    Spacer()
                }
                Spacer()
                HStack {
                    Spacer()
                    Circle()
                        .fill(Color.blue.opacity(0.05))
                        .frame(width: 320, height: 320)
                        .blur(radius: 80)
                        .offset(x: 80, y: 80)
                }
            }
            .ignoresSafeArea()
            
            ScrollView {
            VStack(spacing: 32) {
                Spacer()
                
                // Branding Header
                VStack(spacing: 16) {
                    // Logo Box — bg-appPrimary matching web
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.appPrimary)
                            .frame(width: 64, height: 64)
                            .shadow(color: Color.appPrimary.opacity(0.3), radius: 15, x: 0, y: 10)
                        
                        Text("L")
                            .font(.system(size: 40, weight: .black))
                            .foregroundColor(.white)
                    }
                    
                    (Text("Lamynee ").foregroundColor(.slate900) + Text("Booking").foregroundColor(.appPrimary))
                        .font(.system(size: 30, weight: .black))
                        .tracking(-0.5)
                    
                    Text("Salon Owner Portal")
                        .font(.body.weight(.medium))
                        .foregroundColor(Color.slate500)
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
                        guard let nonce = try? AuthenticationNonce.generate() else {
                            authViewModel.authError = "Unable to start secure sign-in. Please try again."
                            rawNonce = nil
                            return
                        }
                        rawNonce = nonce
                        request.nonce = AuthenticationNonce.hash(nonce)
                    } onCompletion: { result in
                        switch result {
                        case .success(let authorization):
                            if let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential,
                               let identityTokenData = appleIDCredential.identityToken,
                               let identityTokenString = String(data: identityTokenData, encoding: .utf8) {
                                
                                let authorizationCode = appleIDCredential.authorizationCode != nil ? String(data: appleIDCredential.authorizationCode!, encoding: .utf8) : nil
                                guard let nonce = rawNonce else { return }
                                rawNonce = nil
                                authViewModel.handleAppleSignIn(idToken: identityTokenString, accessToken: authorizationCode, nonce: nonce)
                            }
                        case .failure(let error):
                            print("Apple authorization failed: \(error.localizedDescription)")
                        }
                    }
                    .frame(height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .signInWithAppleButtonStyle(.black)
                    
                    // Custom Google Sign-In Button — bg-appPrimary matching web
                    Button {
                        authViewModel.handleGoogleSignIn()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "g.circle.fill")
                                .font(.system(size: 22))
                            Text("Continue with Google")
                                .font(.system(size: 16, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.appPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(color: Color.appPrimary.opacity(0.25), radius: 8, x: 0, y: 4)
                    }
                    
                    #if DEBUG
                    Button("Open local backend · real data") { authViewModel.startLocalDevelopment() }
                        .font(.subheadline.weight(.semibold))
                        .disabled(authViewModel.isLoading)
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
                    #endif
                }
                .padding(32)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.slate100))
                .shadow(color: Color.black.opacity(0.05), radius: 25, x: 0, y: 20)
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
            
            }
            .scrollDismissesKeyboard(.interactively)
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

// Color(hex:) is defined in Color+Theme.swift
#Preview {
    LoginView()
        .environmentObject(AuthViewModel())
}
