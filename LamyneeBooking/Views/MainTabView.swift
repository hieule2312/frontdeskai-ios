import SwiftUI
import UIKit

struct MainTabView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @StateObject private var notificationService = PushNotificationService.shared
    @State private var selectedTab = 0

    init() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(Color.appCard)

        // Unselected
        appearance.stackedLayoutAppearance.normal.iconColor = UIColor(Color.slate400)
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = [
            .foregroundColor: UIColor(Color.slate400),
            .font: UIFont.systemFont(ofSize: 10, weight: .semibold)
        ]
        // Selected — Rosewood primary
        appearance.stackedLayoutAppearance.selected.iconColor = UIColor(Color.appPrimary)
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [
            .foregroundColor: UIColor(Color.appPrimary),
            .font: UIFont.systemFont(ofSize: 10, weight: .bold)
        ]
        // Top separator line — brand border
        appearance.shadowColor = UIColor(Color.appBorder)

        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }

    var body: some View {
        TabView(selection: $selectedTab) {

            // ── Tab 0: Calendar ────────────────────────────────────────────────
            NavigationView {
                DashboardView()
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("Calendar", systemImage: "calendar")
            }
            .tag(0)

            // ── Tab 1: Inbox ───────────────────────────────────────────────────
            NavigationView {
                ConversationListView()
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("Inbox", systemImage: "bubble.left.and.bubble.right.fill")
            }
            .badge(notificationService.unreadCount > 0 ? notificationService.unreadCount : 0)
            .tag(1)

            // ── Tab 2: Customers ───────────────────────────────────────────────
            NavigationView {
                CustomerListView()
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("Customers", systemImage: "person.2.fill")
            }
            .tag(2)

            // ── Tab 3: Analytics ───────────────────────────────────────────────
            NavigationView {
                AnalyticsView()
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("Analytics", systemImage: "chart.bar.fill")
            }
            .tag(3)

            // ── Tab 4: Settings ────────────────────────────────────────────────
            NavigationView {
                SettingsView()
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("Settings", systemImage: "gearshape.fill")
            }
            .tag(4)
        }
        .accentColor(.appPrimary)
        .onAppear {
            if let salonId = authViewModel.selectedSalon?.id {
                notificationService.startPolling(salonId: salonId)
            }
        }
        .onDisappear {
            notificationService.stopPolling()
        }
    }
}

// MARK: - Settings View
struct SettingsView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @ObservedObject private var localizationManager = LocalizationManager.shared
    @StateObject private var notificationService = PushNotificationService.shared
    @State private var showCalendarConfig = false

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {

                    // ── Profile header ─────────────────────────────────────────
                    VStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(Color.appPrimary)
                                .frame(width: 72, height: 72)
                                .shadow(color: Color.appPrimary.opacity(0.3), radius: 12, x: 0, y: 6)
                            Text(avatarLetter)
                                .font(.system(size: 28, weight: .black))
                                .foregroundColor(.white)
                        }

                        if let salon = authViewModel.selectedSalon {
                            Text(salon.name)
                                .font(.system(size: 20, weight: .black))
                                .foregroundColor(.appForeground)
                        }

                        HStack(spacing: 4) {
                            Image(systemName: "shield.fill")
                                .font(.system(size: 10))
                            Text((authViewModel.userRole ?? "member").uppercased())
                                .font(.system(size: 10, weight: .bold))
                                .tracking(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Color.appMuted)
                        .foregroundColor(.appPrimary)
                        .clipShape(Capsule())
                    }
                    .padding(.top, 32)
                    .padding(.bottom, 28)

                    // ── Section: Management ────────────────────────────────────
                    if authViewModel.userRole == "owner" || authViewModel.userRole == "admin" {
                        SettingsSectionHeader(title: "Management")
                        VStack(spacing: 0) {
                            NavigationLink(destination: ServicesView()) {
                                SettingsRow(icon: "scissors", label: "services.title".localized, tint: Color(hex: "7A9E87"))
                            }
                            Divider().padding(.leading, 56).background(Color.appBorder)
                            NavigationLink(destination: TeamView()) {
                                SettingsRow(icon: "person.2.fill", label: "team.title".localized, tint: Color(hex: "9B7EA6"))
                            }
                            Divider().padding(.leading, 56).background(Color.appBorder)
                            Button {
                                showCalendarConfig = true
                            } label: {
                                SettingsRow(icon: "calendar.badge.clock", label: "settings.calendarConfig".localized, tint: Color(hex: "6A9DA0"))
                            }
                            .buttonStyle(.plain)
                        }
                        .background(Color.appCard)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                    }

                    // ── Section: Preferences ───────────────────────────────────
                    SettingsSectionHeader(title: "Preferences")
                    VStack(spacing: 0) {
                        // Language picker
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(hex: "6A9DA0").opacity(0.12))
                                    .frame(width: 32, height: 32)
                                Image(systemName: "globe")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(Color(hex: "6A9DA0"))
                            }
                            Text("settings.language".localized)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.appForeground)
                            Spacer()
                            HStack(spacing: 6) {
                                ForEach(LocalizationManager.AppLanguage.allCases) { lang in
                                    Button {
                                        localizationManager.currentLanguage = lang
                                    } label: {
                                        Text("\(lang.flag) \(lang.rawValue.uppercased())")
                                            .font(.system(size: 11, weight: .bold))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(localizationManager.currentLanguage == lang ? Color.appPrimary : Color.appMuted)
                                            .foregroundColor(localizationManager.currentLanguage == lang ? .white : Color.slate500)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        
                        Divider().padding(.leading, 56).background(Color.appBorder)
                        
                        // Notifications
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(hex: "E8A838").opacity(0.12))
                                    .frame(width: 32, height: 32)
                                Image(systemName: "bell.fill")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(Color(hex: "E8A838"))
                            }
                            Text("settings.notifications".localized)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.appForeground)
                            Spacer()
                            if notificationService.unreadCount > 0 {
                                Text("\(notificationService.unreadCount)")
                                    .font(.system(size: 11, weight: .bold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.badgeRoseBg)
                                    .foregroundColor(.badgeRoseText)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                    }
                    .background(Color.appCard)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)

                    // ── Section: Account ───────────────────────────────────────
                    SettingsSectionHeader(title: "Account")
                    VStack(spacing: 0) {
                        if let salon = authViewModel.selectedSalon {
                            HStack(spacing: 14) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.appMuted)
                                        .frame(width: 32, height: 32)
                                    Image(systemName: "house.fill")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.appPrimary)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Active Salon")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(Color.slate400)
                                    Text(salon.name)
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundColor(.appForeground)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            Divider().padding(.leading, 56).background(Color.appBorder)
                        }

                        Button {
                            authViewModel.logOut()
                        } label: {
                            HStack(spacing: 14) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.badgeRoseBg)
                                        .frame(width: 32, height: 32)
                                    Image(systemName: "arrow.right.square.fill")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.badgeRoseText)
                                }
                                Text("auth.signOut".localized)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.badgeRoseText)
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                        }
                        .buttonStyle(.plain)
                    }
                    .background(Color.appCard)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 40)
                }
            }
        }
        .navigationTitle("settings.title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showCalendarConfig) {
            CalendarConfigView()
                .environmentObject(authViewModel)
        }
        .onAppear {
            if let salonId = authViewModel.selectedSalon?.id {
                notificationService.startPolling(salonId: salonId)
            }
        }
    }

    private var avatarLetter: String {
        (authViewModel.selectedSalon?.name.first.map(String.init) ?? "L").uppercased()
    }
}

// MARK: - Settings helpers
struct SettingsSectionHeader: View {
    let title: String
    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(Color.slate400)
            .tracking(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.bottom, 6)
            .padding(.top, 4)
    }
}

struct SettingsRow: View {
    let icon: String
    let label: String
    let tint: Color

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(tint.opacity(0.12))
                    .frame(width: 32, height: 32)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(tint)
            }
            Text(label)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.appForeground)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.slate300)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

#Preview {
    MainTabView()
        .environmentObject(AuthViewModel())
}
