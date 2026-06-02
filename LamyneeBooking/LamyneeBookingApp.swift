import SwiftUI

@main
struct LamyneeBookingApp: App {
    // Shared state managers
    @StateObject private var authViewModel = AuthViewModel()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authViewModel)
                .preferredColorScheme(.light) // Elegant champagne theme optimized for light mode first
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    
    var body: some View {
        Group {
            if authViewModel.isAuthenticated {
                if let _ = authViewModel.selectedSalon {
                    // Navigate to Main Tab Navigation once authenticated and salon is selected
                    MainTabView()
                } else {
                    // Show Salon selector if user governs multiple salons
                    SalonSelectorView()
                }
            } else {
                // Show gorgeous Login Interface
                LoginView()
            }
        }
        .animation(.default, value: authViewModel.isAuthenticated)
        .onAppear {
            authViewModel.checkActiveSession()
        }
    }
}
