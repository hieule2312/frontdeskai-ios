import SwiftUI
import UIKit

struct MainTabView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var selectedTab = 0
    
    // Champagne-Rose Gold styling tokens
    init() {
        // Customize native UIKit tab bar elements to align with rose gold palette
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(Color(hex: "F7F3F0").opacity(0.95))
        
        // Unselected items tint
        appearance.stackedLayoutAppearance.normal.iconColor = UIColor(Color(hex: "94A3B8"))
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = [.foregroundColor: UIColor(Color(hex: "94A3B8"))]
        
        // Active items tint (Rose Gold)
        appearance.stackedLayoutAppearance.selected.iconColor = UIColor(Color(hex: "D18A90"))
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [.foregroundColor: UIColor(Color(hex: "D18A90"))]
        
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Tab 1: Calendar Scheduling Dashboard
            NavigationView {
                DashboardView()
            }
            .tabItem {
                Label("Calendar", systemImage: "calendar")
            }
            .tag(0)
            
            // Tab 2: WhatsApp Live Chat Inbox
            NavigationView {
                ConversationListView()
            }
            .tabItem {
                Label("Inbox", systemImage: "bubble.left.and.bubble.right.fill")
            }
            .tag(1)
            
            // Tab 3: Settings & Salon profile
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "person.crop.circle.fill")
                }
                .tag(2)
        }
        .accentColor(Color(hex: "D18A90"))
    }
}





struct SettingsView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var selectedLanguage = "en"
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Active Session")) {
                    if let salon = authViewModel.selectedSalon {
                        HStack {
                            Text("Active Salon")
                            Spacer()
                            Text(salon.name)
                                .foregroundColor(.gray)
                        }
                    }
                    HStack {
                        Text("User Role")
                        Spacer()
                        Text(authViewModel.userRole?.uppercased() ?? "MEMBER")
                            .foregroundColor(.gray)
                            .font(.system(size: 14, weight: .bold))
                    }
                }
                
                Section(header: Text("Localization")) {
                    Picker("Language", selection: $selectedLanguage) {
                        Text("English").tag("en")
                        Text("Deutsch").tag("de")
                        Text("Tiếng Việt").tag("vi")
                    }
                    .pickerStyle(.segmented)
                }
                
                Section {
                    Button(role: .destructive) {
                        authViewModel.logOut()
                    } label: {
                        HStack {
                            Spacer()
                            Text("Sign Out")
                                .bold()
                            Spacer()
                        }
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }
}

#Preview {
    MainTabView()
        .environmentObject(AuthViewModel())
}
