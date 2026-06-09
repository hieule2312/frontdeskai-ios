import Foundation
import SwiftUI

@MainActor
class InboxViewModel: ObservableObject {
    @Published var customers: [CustomerWithLastMessage] = []
    @Published var messages: [Message] = []
    @Published var loadError: String? = nil
    @Published var selectedCustomer: Customer? = nil {
        didSet {
            if let customer = selectedCustomer {
                // Fetch and subscribe to chat for selected customer
                loadMessages(for: customer)
            } else {
                // Clear chat details when list is active
                messages = []
                unsubscribeFromChat()
            }
        }
    }
    
    @Published var searchText = ""
    @Published var isHandoffLoading = false
    @Published var isSending = false
    @Published var newMessageText = ""
    
    private let apiService = LamyneeAPIService.shared
    private var activeSalonId: UUID? = nil
    
    // Note: Realtime functionality will need to be implemented differently
    // since Supabase realtime is being removed
    
    var filteredCustomers: [CustomerWithLastMessage] {
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return customers
        }
        let query = searchText.lowercased()
        return customers.filter {
            ($0.customer.name ?? "").lowercased().contains(query) ||
            $0.customer.phoneNumber.lowercased().contains(query)
        }
    }
    
    // MARK: - Initial Fetch & Realtime Listeners
    
    /// Loads all active customer threads for the salon
    func loadInbox(salonId: UUID) async {
        self.loadError = nil
        self.activeSalonId = salonId
        do {
            // Fetch customers using LamyneeAPIService
            let fetchedCustomers = try await apiService.fetchCustomers(salonId: salonId)
            
            // Map to CustomerWithLastMessage - for now, we'll create placeholder entries
            // Note: Message fetching will need to be implemented in LamyneeAPIService
            let enriched = fetchedCustomers.map { customer in
                return CustomerWithLastMessage(
                    customer: customer,
                    lastMessageAt: customer.createdAt,
                    lastMessageContent: "No recent messages",
                    lastMessageDirection: .inbound
                )
            }
            
            self.customers = enriched.sorted(by: { $0.lastMessageAt > $1.lastMessageAt })
            
            // Note: Realtime subscription will need to be implemented differently
            // subscribeToGlobalMessages(salonId: salonId)
            
        } catch {
            var errorMsg = "Error: \(error.localizedDescription)"
            if let decodingError = error as? DecodingError {
                switch decodingError {
                case .typeMismatch(let type, let context):
                    errorMsg = "Decoding Type Mismatch: \(type) at codingPath: \(context.codingPath.map { $0.stringValue }.joined(separator: ".")). Description: \(context.debugDescription)"
                case .valueNotFound(let type, let context):
                    errorMsg = "Decoding Value Not Found: \(type) at codingPath: \(context.codingPath.map { $0.stringValue }.joined(separator: ".")). Description: \(context.debugDescription)"
                case .keyNotFound(let key, let context):
                    errorMsg = "Decoding Key Not Found: '\(key.stringValue)' at codingPath: \(context.codingPath.map { $0.stringValue }.joined(separator: ".")). Description: \(context.debugDescription)"
                case .dataCorrupted(let context):
                    errorMsg = "Decoding Data Corrupted at codingPath: \(context.codingPath.map { $0.stringValue }.joined(separator: ".")). Description: \(context.debugDescription)"
                @unknown default:
                    errorMsg = "Decoding Unknown Error: \(decodingError)"
                }
            }
            self.loadError = errorMsg
            print("[InboxViewModel] Failed loading inbox data: \(errorMsg)")
        }
    }
    
    /// Subscribes to insert events on the messages table to update inbox list in real-time
    private func subscribeToGlobalMessages(salonId: UUID) {
        // Note: Realtime functionality will need to be implemented differently
        // since Supabase realtime is being removed
        print("Realtime global message subscription not yet implemented")
    }
    
    private func updateInboxList(with message: Message) {
        if let index = customers.firstIndex(where: { $0.customer.id == message.customerId }) {
            var thread = customers[index]
            thread.lastMessageAt = message.createdAt
            thread.lastMessageContent = message.content
            thread.lastMessageDirection = message.direction
            
            customers[index] = thread
            // Re-sort the entire list strictly by last message time
            customers.sort(by: { $0.lastMessageAt > $1.lastMessageAt })
        } else {
            // Customer is not in the list. This functionality will need to be implemented
            // with LamyneeAPIService when real-time updates are added
            print("New customer message detected - real-time updates not yet implemented")
        }
    }
    
    // MARK: - Chat Loading & Realtime Subscription
    
    /// Fetches full message log for the active customer
    private func loadMessages(for customer: Customer) {
        Task {
            do {
                let fetched = try await apiService.fetchMessages(customerId: customer.id)
                self.messages = fetched.sorted { $0.createdAt < $1.createdAt }
                
                // Note: Realtime subscription will need to be implemented differently
                // subscribeToChatMessages(customerId: customer.id)
            } catch {
                print("Error loading messages for \(customer.id): \(error)")
            }
        }
    }
    
    private func subscribeToChatMessages(customerId: UUID) {
        unsubscribeFromChat()
        
        // Note: Realtime functionality will need to be implemented differently
        // since Supabase realtime is being removed
        print("Realtime chat message subscription not yet implemented")
    }
    
    private func unsubscribeFromChat() {
        // Note: Realtime functionality will need to be implemented differently
        // since Supabase realtime is being removed
        print("Realtime chat unsubscription not yet implemented")
    }
    
    func cleanAllSubscriptions() {
        unsubscribeFromChat()
        // Note: Realtime functionality will need to be implemented differently
        // since Supabase realtime is being removed
        print("Realtime cleanup not yet implemented")
    }
    
    // MARK: - Outgoing Actions (Next.js API Proxies)
    
    /// Sends a manual reply message via Lamynee API
    func sendManualMessage() {
        guard let customer = selectedCustomer, !newMessageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        
        let content = newMessageText.trimmingCharacters(in: .whitespacesAndNewlines)
        newMessageText = ""
        isSending = true
        
        Task {
            do {
                let _ = try await apiService.sendMessage(customerId: customer.id, content: content)
                // Success: Message sent successfully
                print("Message sent successfully")
                
                // Refresh messages to show the new message
                loadMessages(for: customer)
            } catch {
                print("Error sending message: \(error)")
            }
            isSending = false
        }
    }
    
    /// Toggles the AI Handoff state (Auto/Manual bot control)
    func toggleHandoffMode() {
        guard let customer = selectedCustomer else { return }
        
        let currentMode = customer.aiHandoffMode
        let nextMode = currentMode == .manual ? AIHandoffMode.auto : AIHandoffMode.manual
        isHandoffLoading = true
        
        Task {
            do {
                try await apiService.toggleHandoffMode(customerId: customer.id, mode: nextMode)
                
                // Update state locally in UI
                self.selectedCustomer?.aiHandoffMode = nextMode
                
                if let index = customers.firstIndex(where: { $0.customer.id == customer.id }) {
                    customers[index].customer.aiHandoffMode = nextMode
                }
                print("Handoff toggled to: \(nextMode)")
            } catch {
                print("Error patching handoff state: \(error)")
            }
            isHandoffLoading = false
        }
    }
}

// MARK: - Decodable & Enriched View Structs

struct CustomerWithLastMessage: Identifiable, Equatable {
    var id: UUID { customer.id }
    var customer: Customer
    var lastMessageAt: Date
    var lastMessageContent: String
    var lastMessageDirection: MessageDirection
}

private struct CustomerWithMessagesDecodable: Codable {
    let customer: Customer
    let messages: [Message]?
    
    init(from decoder: Decoder) throws {
        self.customer = try Customer(from: decoder)
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.messages = try container.decodeIfPresent([Message].self, forKey: .messages)
    }
    
    enum CodingKeys: String, CodingKey {
        case messages
    }
}
