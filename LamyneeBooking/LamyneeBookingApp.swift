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
        .onOpenURL { url in
            Task {
                do {
                    // Note: OAuth deep link handling will need to be implemented in LamyneeAPIService
                    print("OAuth deep link handling not yet implemented in LamyneeAPIService")
                    authViewModel.checkActiveSession()
                } catch {
                    print("Failed handling OAuth deep link callback: \(error)")
                }
            }
        }
    }
}
