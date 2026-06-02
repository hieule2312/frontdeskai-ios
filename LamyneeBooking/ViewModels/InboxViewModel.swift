import Foundation
import SwiftUI
import Supabase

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
    
    private let supabase = SupabaseService.shared.client
    private var globalChannel: RealtimeChannelV2? = nil
    private var chatChannel: RealtimeChannelV2? = nil
    private var chatSubscriptionTask: Task<Void, Never>? = nil
    private var activeSalonId: UUID? = nil
    
    // Read Next.js server endpoint from Plist configurations
    private var nextAPIURL: String {
        Bundle.main.object(forInfoDictionaryKey: "NextAPIURL") as? String ?? "http://127.0.0.1:3001"
    }
    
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
            // Select customers and their messages (to extract the last message)
            let rawCustomers: [CustomerWithMessagesDecodable] = try await supabase
                .from("customers")
                .select("*, messages(id, customer_id, content, direction, sender_type, status, created_at)")
                .eq("salon_id", value: salonId.uuidString)
                .execute()
                .value
            
            // Map to CustomerWithLastMessage and sort by last message timestamp
            let enriched = rawCustomers
                .filter { !($0.messages ?? []).isEmpty }
                .map { raw in
                    let sortedMessages = raw.messages?.sorted(by: { $0.createdAt > $1.createdAt }) ?? []
                    return CustomerWithLastMessage(
                        customer: raw.customer,
                        lastMessageAt: sortedMessages.first?.createdAt ?? raw.customer.createdAt,
                        lastMessageContent: sortedMessages.first?.content ?? "",
                        lastMessageDirection: sortedMessages.first?.direction ?? .inbound
                    )
                }
            
            self.customers = enriched.sorted(by: { $0.lastMessageAt > $1.lastMessageAt })
            
            // Subscribe to global message updates to bubble new threads to the top
            subscribeToGlobalMessages(salonId: salonId)
            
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
        // Unsubscribe from previous global changes if any
        if let existing = globalChannel {
            Task { await supabase.realtimeV2.removeChannel(existing) }
        }
        
        let channel = supabase.realtimeV2.channel("global-messages-\(salonId.uuidString.prefix(6))")
        let changes = channel.postgresChange(
            InsertAction.self,
            schema: "public",
            table: "messages"
        )
        
        self.globalChannel = channel
        
        Task {
            await channel.subscribe()
            for await change in changes {
                let record = change.record
                
                // Parse message safely from dictionary record
                guard let messageData = try? JSONSerialization.data(withJSONObject: record),
                      let message = try? JSONDecoder().decode(Message.self, from: messageData) else {
                    continue
                }
                
                // Bubble conversation thread to top
                updateInboxList(with: message)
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
            // Re-sort the entire list strictly by last message time
            customers.sort(by: { $0.lastMessageAt > $1.lastMessageAt })
        } else {
            // Customer is not in the list. Fetch the customer details and messages asynchronously.
            Task {
                do {
                    let rawCustomer: CustomerWithMessagesDecodable = try await supabase
                        .from("customers")
                        .select("*, messages(id, customer_id, content, direction, sender_type, status, created_at)")
                        .eq("id", value: message.customerId.uuidString)
                        .single()
                        .execute()
                        .value
                    
                    let sortedMessages = rawCustomer.messages?.sorted(by: { $0.createdAt > $1.createdAt }) ?? []
                    let thread = CustomerWithLastMessage(
                        customer: rawCustomer.customer,
                        lastMessageAt: sortedMessages.first?.createdAt ?? rawCustomer.customer.createdAt,
                        lastMessageContent: sortedMessages.first?.content ?? "",
                        lastMessageDirection: sortedMessages.first?.direction ?? .inbound
                    )
                    
                    // Double-check it wasn't added in the meantime
                    if !self.customers.contains(where: { $0.customer.id == thread.customer.id }) {
                        self.customers.append(thread)
                        self.customers.sort(by: { $0.lastMessageAt > $1.lastMessageAt })
                    }
                } catch {
                    print("[InboxViewModel] Failed to fetch new customer from message: \(error)")
                }
            }
        }
    }
    
    // MARK: - Chat Loading & Realtime Subscription
    
    /// Fetches full message log for the active customer
    private func loadMessages(for customer: Customer) {
        Task {
            do {
                let fetched: [Message] = try await supabase
                    .from("messages")
                    .select()
                    .eq("customer_id", value: customer.id.uuidString)
                    .order("created_at", ascending: true)
                    .execute()
                    .value
                
                self.messages = fetched
                
                // Subscribe to live inserts for this customer's thread
                subscribeToChatMessages(customerId: customer.id)
            } catch {
                print("Error loading messages for \(customer.id): \(error)")
            }
        }
    }
    
    private func subscribeToChatMessages(customerId: UUID) {
        unsubscribeFromChat()
        
        let channel = supabase.realtimeV2.channel("chat-\(customerId.uuidString.prefix(6))")
        let changes = channel.postgresChange(
            InsertAction.self,
            schema: "public",
            table: "messages",
            filter: "customer_id=eq.\(customerId.uuidString)"
        )
        
        self.chatChannel = channel
        
        chatSubscriptionTask = Task {
            await channel.subscribe()
            for await change in changes {
                guard let messageData = try? JSONSerialization.data(withJSONObject: change.record),
                      let message = try? JSONDecoder().decode(Message.self, from: messageData) else {
                    continue
                }
                
                // Append message to scroll feed
                if !self.messages.contains(where: { $0.id == message.id }) {
                    self.messages.append(message)
                }
                
                // Bubble thread in list
                updateInboxList(with: message)
            }
        }
    }
    
    private func unsubscribeFromChat() {
        chatSubscriptionTask?.cancel()
        chatSubscriptionTask = nil
        
        if let channel = chatChannel {
            Task { await supabase.realtimeV2.removeChannel(channel) }
            chatChannel = nil
        }
    }
    
    func cleanAllSubscriptions() {
        unsubscribeFromChat()
        if let channel = globalChannel {
            Task { await supabase.realtimeV2.removeChannel(channel) }
            globalChannel = nil
        }
    }
    
    // MARK: - Outgoing Actions (Next.js API Proxies)
    
    /// Sends a manual reply message via WhatsApp Cloud API proxy
    func sendManualMessage() {
        guard let customer = selectedCustomer, !newMessageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        
        let content = newMessageText.trimmingCharacters(in: .whitespacesAndNewlines)
        newMessageText = ""
        isSending = true
        
        Task {
            guard let url = URL(string: "\(nextAPIURL)/api/send") else {
                isSending = false
                return
            }
            
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            let body: [String: String] = [
                "customerId": customer.id.uuidString,
                "content": content
            ]
            
            do {
                request.httpBody = try JSONEncoder().encode(body)
                let (_, response) = try await URLSession.shared.data(for: request)
                
                if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                    // Success: Supabase Realtime will automatically push the logged message bubble back to our UI
                    print("Message sent successfully")
                } else {
                    print("Failed to dispatch manual WhatsApp reply")
                }
            } catch {
                print("Error dispatching manual reply: \(error)")
            }
            isSending = false
        }
    }
    
    /// Toggles the AI Handoff state (Auto/Manual bot control)
    func toggleHandoffMode() {
        guard let customer = selectedCustomer else { return }
        
        let currentMode = customer.aiHandoffMode
        let nextMode = currentMode == .manual ? "auto" : "manual"
        isHandoffLoading = true
        
        Task {
            guard let url = URL(string: "\(nextAPIURL)/api/agent/handoff") else {
                isHandoffLoading = false
                return
            }
            
            var request = URLRequest(url: url)
            request.httpMethod = "PATCH"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            let body: [String: String] = [
                "customerId": customer.id.uuidString,
                "mode": nextMode
            ]
            
            do {
                request.httpBody = try JSONEncoder().encode(body)
                let (data, response) = try await URLSession.shared.data(for: request)
                
                if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                    // Update state locally in UI
                    let newEnumMode = currentMode == .manual ? AIHandoffMode.auto : AIHandoffMode.manual
                    
                    self.selectedCustomer?.aiHandoffMode = newEnumMode
                    
                    if let index = customers.firstIndex(where: { $0.customer.id == customer.id }) {
                        customers[index].customer.aiHandoffMode = newEnumMode
                    }
                    print("Handoff toggled to: \(nextMode)")
                } else {
                    print("Handoff change rejected by server")
                }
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
