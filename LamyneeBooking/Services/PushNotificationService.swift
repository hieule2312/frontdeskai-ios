import Foundation
import UserNotifications
import UIKit

@MainActor
class PushNotificationService: ObservableObject {
    static let shared = PushNotificationService()
    
    @Published var unreadCount: Int = 0
    @Published var notifications: [AppNotification] = []
    @Published var loadError: String?
    private var activeSalonId: UUID?

    func requestPermission() async {
        do {
            if try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) {
                await MainActor.run { UIApplication.shared.registerForRemoteNotifications() }
            }
        } catch { loadError = error.localizedDescription }
    }
    
    private let apiService = LamyneeAPIService.shared
    private var pollingTask: Task<Void, Never>? = nil
    
    private init() {}
    
    // MARK: - Device Token Registration
    
    func registerDeviceToken(_ token: String) async {
        // Send the APNS token to the backend for push delivery
        guard let salonId = UserDefaults.standard.string(forKey: "lamynee_session_salon_id"),
              !salonId.isEmpty else { return }
        
        let url = URL(string: "\(baseURL)/api/notifications/register-device")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: String] = [
            "device_token": token,
            "platform": "ios",
            "salon_id": salonId
        ]
        
        request.httpBody = try? JSONEncoder().encode(body)
        _ = try? await URLSession.shared.data(for: request)
    }
    
    // MARK: - Fetch Notifications
    
    func loadNotifications(salonId: UUID) async {
        do {
            let fetched = try await apiService.fetchNotifications(salonId: salonId)
            guard !Task.isCancelled, activeSalonId == salonId else { return }
            notifications = fetched
            loadError = nil
            unreadCount = notifications.filter { $0.readAt == nil }.count
        } catch {
            loadError = error.localizedDescription
        }
    }
    
    func markAsRead(ids: [UUID]) async {
        do {
            try await apiService.markNotificationsRead(ids: ids)
            for id in ids {
                if let idx = notifications.firstIndex(where: { $0.id == id }) {
                    // Mark locally
                    notifications[idx].readAt = Date()
                }
            }
            unreadCount = notifications.filter { $0.readAt == nil }.count
        } catch {
            print("[PushNotification] Failed to mark read: \(error.localizedDescription)")
        }
    }
    
    func markAllAsRead() async {
        let unreadIds = notifications.filter { $0.readAt == nil }.map { $0.id }
        if !unreadIds.isEmpty {
            await markAsRead(ids: unreadIds)
        }
    }
    
    // MARK: - Polling for Notifications
    
    func startPolling(salonId: UUID) {
        if activeSalonId != salonId { notifications = []; unreadCount = 0 }
        activeSalonId = salonId
        pollingTask?.cancel()
        pollingTask = Task {
            while !Task.isCancelled {
                await loadNotifications(salonId: salonId)
                try? await Task.sleep(nanoseconds: 30_000_000_000) // 30 seconds
            }
        }
    }
    
    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    func reset() {
        stopPolling()
        activeSalonId = nil
        notifications = []
        unreadCount = 0
        loadError = nil
    }
    
    // MARK: - Local Notifications Scheduling
    
    func scheduleLocalNotification(title: String, body: String, identifier: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.badge = NSNumber(value: unreadCount + 1)
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    private var baseURL: String {
        Bundle.main.object(forInfoDictionaryKey: "AdminAPIURL") as? String ?? "http://localhost:3001"
    }
}
