import Foundation
import SwiftUI

@MainActor
final class AppNavigation: ObservableObject {
    @Published var selectedTab = 0
    @Published var calendarDate: Date?
    @Published var customerId: UUID?

    func open(_ notification: AppNotification) {
        if notification.type == "message_attention" {
            selectedTab = 1
            customerId = notification.customerId ?? notification.metadata?["customer_id"].flatMap(UUID.init(uuidString:))
        } else {
            selectedTab = 0
            calendarDate = notification.appointmentDate
        }
    }
}
