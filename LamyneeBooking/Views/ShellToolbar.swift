import SwiftUI

struct ShellToolbar: ToolbarContent {
    @EnvironmentObject private var auth: AuthViewModel
    @ObservedObject private var notifications = PushNotificationService.shared
    @ObservedObject private var localization = LocalizationManager.shared
    @State private var showNotifications = false
    @State private var showProfile = false
    @State private var showSignOut = false

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if auth.isOwnerOrAdmin {
                Button {
                    showNotifications = true
                } label: {
                    Image(systemName: notifications.unreadCount > 0 ? "bell.badge" : "bell")
                }
                .accessibilityLabel("Notifications, \(notifications.unreadCount) unread")
                .sheet(isPresented: $showNotifications) {
                    NotificationsSheet()
                        .presentationDetents([.medium, .large])
                        .presentationDragIndicator(.visible)
                }
            }
            Menu {
                Button("Profile", systemImage: "person.crop.circle") { showProfile = true }
                Picker("Language", selection: $localization.currentLanguage) {
                    ForEach(LocalizationManager.AppLanguage.allCases) { language in
                        Text(language.rawValue.uppercased()).tag(language)
                    }
                }
                if auth.userRole == "admin" {
                    Menu("Switch salon", systemImage: "building.2") {
                        ForEach(auth.salons) { salon in
                            Button(salon.name) { auth.selectSalon(salon) }
                        }
                    }
                }
                Divider()
                Button("Sign out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                    showSignOut = true
                }
            } label: {
                Image(systemName: "person.crop.circle")
            }
            .accessibilityLabel("Account and preferences")
            .confirmationDialog("Sign out of Lamynee Booking?", isPresented: $showSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive) { auth.logOut() }
            }
            .sheet(isPresented: $showProfile) {
                NavigationStack {
                    List {
                        Section {
                            Label(auth.sessionEmail, systemImage: "person.crop.circle.fill")
                            LabeledContent("Role", value: auth.userRole?.capitalized ?? "Employee")
                            LabeledContent("Salon", value: auth.selectedSalon?.name ?? "—")
                        }
                    }
                    .navigationTitle("Profile")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Done") { showProfile = false } }
                }
                .presentationDetents([.medium])
            }
        }
    }
}

struct NotificationsSheet: View {
    @ObservedObject private var service = PushNotificationService.shared
    @EnvironmentObject private var auth: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var navigation: AppNavigation

    var body: some View {
        NavigationStack {
            List {
                ForEach(service.notifications) { notification in
                    VStack(alignment: .leading, spacing: 6) {
                        Label(notification.title, systemImage: notification.type == "message_attention" ? "bubble.left.and.exclamationmark.bubble.right" : "calendar")
                            .font(.headline)
                        if let body = notification.body { Text(body).font(.subheadline).foregroundStyle(.secondary) }
                        Text(notification.createdAt, style: .relative).font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        navigation.open(notification)
                        Task { await service.markAsRead(ids: [notification.id]) }
                        dismiss()
                    }
                    .swipeActions {
                        Button("Mark read", systemImage: "checkmark") {
                            Task { await service.markAsRead(ids: [notification.id]) }
                        }
                        .tint(.appPrimary)
                    }
                }
            }
            .overlay {
                if let error = service.loadError {
                    ContentUnavailableView("Couldn't load notifications", systemImage: "wifi.exclamationmark", description: Text(error))
                } else if service.notifications.isEmpty {
                    ContentUnavailableView("You're all caught up", systemImage: "bell.slash", description: Text("New booking and message alerts will appear here."))
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("Enable push notifications", systemImage: "bell.badge") { Task { await service.requestPermission() } }
                    .buttonStyle(.bordered)
                    .padding()
            }
            .refreshable {
                if let id = auth.selectedSalon?.id { await service.loadNotifications(salonId: id) }
            }
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Read all") { Task { await service.markAllAsRead() } }
                        .disabled(service.unreadCount == 0)
                }
            }
        }
    }
}
