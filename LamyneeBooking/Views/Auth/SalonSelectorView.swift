import SwiftUI

struct SalonSelectorView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: "F7F3F0")
                    .ignoresSafeArea()
                
                VStack(spacing: 24) {
                    // Header Description
                    VStack(spacing: 8) {
                        Text("Select Salon")
                            .font(.system(size: 28, weight: .black))
                            .foregroundColor(Color(hex: "1E293B"))
                        
                        Text("Choose which salon location you want to manage today.")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Color(hex: "64748B"))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                    .padding(.top, 24)
                    
                    // Salon list
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(authViewModel.salons) { salon in
                                Button {
                                    withAnimation {
                                        authViewModel.selectSalon(salon)
                                    }
                                } label: {
                                    HStack(spacing: 16) {
                                        // Salon Avatar Box
                                        ZStack {
                                            Circle()
                                                .fill(Color(hex: "D18A90").opacity(0.1))
                                                .frame(width: 48, height: 48)
                                            
                                            Image(systemName: "house.fill")
                                                .foregroundColor(Color(hex: "D18A90"))
                                                .font(.system(size: 18))
                                        }
                                        
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(salon.name)
                                                .font(.system(size: 16, weight: .bold))
                                                .foregroundColor(Color(hex: "1E293B"))
                                            
                                            if let address = salon.address {
                                                Text(address)
                                                    .font(.system(size: 12, weight: .medium))
                                                    .foregroundColor(Color(hex: "64748B"))
                                                    .lineLimit(1)
                                            }
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .foregroundColor(Color(hex: "94A3B8"))
                                            .font(.system(size: 14, weight: .semibold))
                                    }
                                    .padding(20)
                                    .background(Color.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .shadow(color: Color.black.opacity(0.02), radius: 10, x: 0, y: 5)
                                }
                                .buttonStyle(ScaleButtonStyle())
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)
                    }
                    
                    // Logout safety trigger
                    Button {
                        authViewModel.logOut()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.left.square")
                            Text("Cancel & Log Out")
                        }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Color(hex: "D18A90"))
                        .padding(.vertical, 12)
                        .padding(.horizontal, 24)
                        .background(Color(hex: "D18A90").opacity(0.08))
                        .cornerRadius(12)
                    }
                    .padding(.bottom, 20)
                }
            }
            .navigationBarHidden(true)
        }
    }
}

// Interactive scale button style helper
struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .opacity(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

#Preview {
    SalonSelectorView()
        .environmentObject(AuthViewModel())
}
