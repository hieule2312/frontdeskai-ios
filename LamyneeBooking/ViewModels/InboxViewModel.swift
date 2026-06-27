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
                loadMessages(for: customer)
            } else {
                messages = []
                stopPolling()
            }
        }
    }
    
    @Published var searchText = ""
    @Published var isHandoffLoading = false
    @Published var isSending = false
    @Published var newMessageText = ""
    @Published var isLoading = false
    
    private let apiService = LamyneeAPIService.shared
    private var activeSalonId: UUID? = nil
    private var pollingTask: Task<Void, Never>? = nil
    private var inboxPollingTask: Task<Void, Never>? = nil
    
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
    
    // MARK: - Initial Fetch & Polling
    
    func loadInbox(salonId: UUID) async {
        self.loadError = nil
        self.activeSalonId = salonId
        self.isLoading = true
        
        do {
            let fetchedCustomers = try await apiService.fetchCustomers(salonId: salonId)
            
            // Enrich each customer with their last message
            var enriched: [CustomerWithLastMessage] = []
            for customer in fetchedCustomers {
                var lastContent = "No recent messages"
                var lastAt = customer.createdAt
                var lastDirection: MessageDirection = .inbound
                
                if let msgs = try? await apiService.fetchMessages(customerId: customer.id),
                   let last = msgs.sorted(by: { $0.createdAt < $1.createdAt }).last {
                    lastContent = last.content
                    lastAt = last.createdAt
                    lastDirection = last.direction
                }
                
                enriched.append(CustomerWithLastMessage(
                    customer: customer,
                    lastMessageAt: lastAt,
                    lastMessageContent: lastContent,
                    lastMessageDirection: lastDirection
                ))
            }
            
            self.customers = enriched.sorted(by: { $0.lastMessageAt > $1.lastMessageAt })
            
            // Start polling for new messages
            startInboxPolling(salonId: salonId)
            
        } catch {
            var errorMsg = "Error: \(error.localizedDescription)"
            if let decodingError = error as? DecodingError {
                switch decodingError {
                case .typeMismatch(let type, let context):
                    errorMsg = "Type Mismatch: \(type) at \(context.codingPath.map { $0.stringValue }.joined(separator: "."))"
                case .keyNotFound(let key, let context):
                    errorMsg = "Key Not Found: '\(key.stringValue)' at \(context.codingPath.map { $0.stringValue }.joined(separator: "."))"
                case .valueNotFound(let type, let context):
                    errorMsg = "Value Not Found: \(type) at \(context.codingPath.map { $0.stringValue }.joined(separator: "."))"
                case .dataCorrupted(let context):
                    errorMsg = "Data Corrupted at \(context.codingPath.map { $0.stringValue }.joined(separator: "."))"
                @unknown default:
                    errorMsg = "Decoding Error: \(decodingError)"
                }
            }
            self.loadError = errorMsg
        }
        self.isLoading = false
    }
    
    private func startInboxPolling(salonId: UUID) {
        inboxPollingTask?.cancel()
        inboxPollingTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 10_000_000_000) // 10 seconds
                guard !Task.isCancelled else { return }
                // Silently refresh inbox
                if let customers = try? await apiService.fetchCustomers(salonId: salonId) {
                    for customer in customers {
                        if let msgs = try? await apiService.fetchMessages(customerId: customer.id),
                           let last = msgs.sorted(by: { $0.createdAt < $1.createdAt }).last {
                            updateInboxList(with: last)
                        }
                    }
                }
            }
        }
    }
    
    private func updateInboxList(with message: Message) {
        if let index = customers.firstIndex(where: { $0.customer.id == message.customerId }) {
            var thread = customers[index]
            thread.lastMessageAt = message.createdAt
            thread.lastMessageContent = message.content
            thread.lastMessageDirection = message.direction
            customers[index] = thread
            customers.sort(by: { $0.lastMessageAt > $1.lastMessageAt })
        }
    }
    
    // MARK: - Chat Loading & Polling
    
    private func loadMessages(for customer: Customer) {
        Task {
            do {
                let fetched = try await apiService.fetchMessages(customerId: customer.id)
                self.messages = fetched.sorted { $0.createdAt < $1.createdAt }
                startChatPolling(customerId: customer.id)
            } catch {
                self.loadError = "Failed to load messages: \(error.localizedDescription)"
            }
        }
    }
    
    private func startChatPolling(customerId: UUID) {
        pollingTask?.cancel()
        pollingTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5_000_000_000) // 5 seconds
                guard !Task.isCancelled else { return }
                if let fetched = try? await apiService.fetchMessages(customerId: customerId) {
                    let sorted = fetched.sorted { $0.createdAt < $1.createdAt }
                    if sorted.count != self.messages.count {
                        self.messages = sorted
                    }
                }
            }
        }
    }
    
    private func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }
    
    func cleanAllSubscriptions() {
        stopPolling()
        inboxPollingTask?.cancel()
        inboxPollingTask = nil
    }
    
    // MARK: - Outgoing Actions
    
    func sendManualMessage() {
        guard let customer = selectedCustomer,
              let salonId = activeSalonId,
              !newMessageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        
        let content = newMessageText.trimmingCharacters(in: .whitespacesAndNewlines)
        newMessageText = ""
        isSending = true
        
        Task {
            do {
                let sent = try await apiService.sendMessage(customerId: customer.id, content: content, salonId: salonId)
                messages.append(sent)
                updateInboxList(with: sent)
            } catch {
                self.loadError = "Failed to send message: \(error.localizedDescription)"
            }
            isSending = false
        }
    }
    
    func toggleHandoffMode() {
        guard let customer = selectedCustomer else { return }
        
        let currentMode = customer.aiHandoffMode
        let nextMode = currentMode == .manual ? AIHandoffMode.auto : AIHandoffMode.manual
        isHandoffLoading = true
        
        Task {
            do {
                try await apiService.toggleHandoffMode(customerId: customer.id, mode: nextMode)
                self.selectedCustomer?.aiHandoffMode = nextMode
                if let index = customers.firstIndex(where: { $0.customer.id == customer.id }) {
                    customers[index].customer.aiHandoffMode = nextMode
                }
            } catch {
                self.loadError = "Failed to toggle handoff: \(error.localizedDescription)"
            }
            isHandoffLoading = false
        }
    }
}

// MARK: - Supporting Types

struct CustomerWithLastMessage: Identifiable, Equatable {
    var id: UUID { customer.id }
    var customer: Customer
    var lastMessageAt: Date
    var lastMessageContent: String
    var lastMessageDirection: MessageDirection
}
