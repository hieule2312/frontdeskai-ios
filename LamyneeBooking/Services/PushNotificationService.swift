import Foundation
import UserNotifications

@MainActor
class PushNotificationService: ObservableObject {
    static let shared = PushNotificationService()
    
    @Published var unreadCount: Int = 0
    @Published var notifications: [AppNotification] = []
    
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
            notifications = try await apiService.fetchNotifications(salonId: salonId)
            unreadCount = notifications.filter { $0.readAt == nil }.count
        } catch {
            print("[PushNotification] Failed to load: \(error.localizedDescription)")
        }
    }
    
    func markAsRead(ids: [UUID]) async {
        do {
            try await apiService.markNotificationsRead(ids: ids)
            for id in ids {
                if let idx = notifications.firstIndex(where: { $0.id == id }) {
                    // Mark locally
                    notifications.remove(at: idx)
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
