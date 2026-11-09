import Foundation
import SwiftUI

@MainActor
class InboxViewModel: ObservableObject {
    @Published var customers: [CustomerWithLastMessage] = []
    @Published var messages: [Message] = []
    @Published var loadError: String? = nil
    @Published var selectedCustomer: Customer? = nil {
        didSet {
            guard oldValue?.id != selectedCustomer?.id else { return }
            messageLoadTask?.cancel()
            stopPolling()
            messages = []
            if let customer = selectedCustomer { loadMessages(for: customer) }
        }
    }
    
    @Published var searchText = ""
    @Published var scope: ConversationScope = .all
    private var messageLoadTask: Task<Void, Never>?
    private var isRefreshing = false
    private var inboxRevision = UUID()
    private var sendRequestIds: [UUID: [String: UUID]] = [:]
    @Published var isHandoffLoading = false
    @Published var isSending = false
    @Published var newMessageText = ""
    @Published var isLoading = false
    
    private let apiService = LamyneeAPIService.shared
    private var activeSalonId: UUID? = nil
    private var pollingTask: Task<Void, Never>? = nil
    private var inboxPollingTask: Task<Void, Never>? = nil
    
    var filteredCustomers: [CustomerWithLastMessage] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return customers.filter {
            ConversationCategorizer.includes($0.messages, scope: scope, hasCustomerInteraction: $0.hasCustomerInteraction) &&
            (query.isEmpty || ($0.customer.name ?? "").lowercased().contains(query) || $0.customer.phoneNumber.lowercased().contains(query))
        }
    }
    
    // MARK: - Initial Fetch & Polling
    
    func loadInbox(salonId: UUID) async {
        guard !isRefreshing || activeSalonId != salonId else { return }
        let revision = UUID()
        inboxRevision = revision
        isRefreshing = true
        defer { if inboxRevision == revision { isRefreshing = false; isLoading = false } }
        self.loadError = nil
        self.activeSalonId = salonId
        inboxPollingTask?.cancel()
        if selectedCustomer?.salonId != salonId { selectedCustomer = nil }
        self.isLoading = true
        
        do {
            let enriched = try await apiService.fetchInbox(salonId: salonId)
            guard !Task.isCancelled, inboxRevision == revision else { return }
            
            // Enrich each customer with their last message
            self.customers = enriched.sorted(by: { $0.lastMessageAt > $1.lastMessageAt })
            
            // Start polling for new messages
            startInboxPolling(salonId: salonId)
            if let customer = selectedCustomer { loadMessages(for: customer) }
            
        } catch {
            guard !Task.isCancelled, inboxRevision == revision else { return }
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
                guard activeSalonId == salonId else { return }
                if let threads = try? await apiService.fetchInbox(salonId: salonId), !Task.isCancelled, activeSalonId == salonId {
                    customers = threads.sorted { $0.lastMessageAt > $1.lastMessageAt }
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
            thread.messages = [message]
            if message.senderType == .customer { thread.hasCustomerInteraction = true }
            customers[index] = thread
            customers.sort(by: { $0.lastMessageAt > $1.lastMessageAt })
        }
    }
    
    // MARK: - Chat Loading & Polling
    
    private func loadMessages(for customer: Customer) {
        messageLoadTask = Task {
            do {
                let fetched = try await apiService.fetchMessages(customerId: customer.id)
                guard !Task.isCancelled, selectedCustomer?.id == customer.id else { return }
                self.messages = fetched.sorted { $0.createdAt < $1.createdAt }
                startChatPolling(customerId: customer.id)
            } catch {
                guard !Task.isCancelled, selectedCustomer?.id == customer.id else { return }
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
                    guard !Task.isCancelled, self.selectedCustomer?.id == customerId, !self.isSending else { continue }
                    if sorted != self.messages { self.messages = sorted }
                }
            }
        }
    }
    
    private func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }
    
    func cleanAllSubscriptions() {
        messageLoadTask?.cancel()
        stopPolling()
        inboxPollingTask?.cancel()
        inboxPollingTask = nil
    }
    
    func setBlacklisted(_ customer: Customer, value: Bool) async {
        do {
            let updated = try await apiService.updateCustomer(id: customer.id, fields: ["is_blacklisted": value])
            if let index = customers.firstIndex(where: { $0.id == customer.id }) { customers[index].customer = updated }
            if selectedCustomer?.id == customer.id { selectedCustomer = updated }
        } catch { loadError = error.localizedDescription }
    }

    // MARK: - Outgoing Actions
    
    func sendManualMessage() {
        guard !isSending, let customer = selectedCustomer,
              let salonId = activeSalonId,
              !newMessageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        
        let content = newMessageText.trimmingCharacters(in: .whitespacesAndNewlines)
        let requestId = sendRequestIds[customer.id]?[content] ?? UUID()
        sendRequestIds[customer.id, default: [:]][content] = requestId
        newMessageText = ""
        isSending = true
        
        Task {
            do {
                let sent = try await apiService.sendMessage(customerId: customer.id, content: content, salonId: salonId, requestId: requestId)
                sendRequestIds[customer.id]?[content] = nil
                if selectedCustomer?.id == customer.id, !messages.contains(where: { $0.id == sent.id }) { messages.append(sent) }
                updateInboxList(with: sent)
            } catch {
                if selectedCustomer?.id == customer.id, newMessageText.isEmpty { newMessageText = content }
                self.loadError = "Failed to send message: \(error.localizedDescription)"
            }
            isSending = false
        }
    }
    
    func toggleHandoffMode() {
        guard let customer = selectedCustomer else { return }
        toggleHandoffMode(for: customer)
    }

    func toggleHandoffMode(for customer: Customer) {
        guard !isHandoffLoading else { return }
        let currentMode = customer.aiHandoffMode
        let nextMode = currentMode == .manual ? AIHandoffMode.auto : AIHandoffMode.manual
        isHandoffLoading = true
        
        Task {
            do {
                try await apiService.toggleHandoffMode(customerId: customer.id, mode: nextMode)
                if selectedCustomer?.id == customer.id { self.selectedCustomer?.aiHandoffMode = nextMode }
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
    var messages: [Message] = []
    var hasCustomerInteraction: Bool? = nil
}
