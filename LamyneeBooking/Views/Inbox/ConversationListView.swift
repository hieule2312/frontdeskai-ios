import SwiftUI

struct ConversationListView: View {
    @StateObject private var viewModel = InboxViewModel()
    @EnvironmentObject var authViewModel: AuthViewModel
    
    var body: some View {
        ZStack {
            // Warm champagne background
            Color(hex: "F7F3F0")
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Search Bar Header
                SearchBar(text: $viewModel.searchText)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                
                if let error = viewModel.loadError {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.red)
                            Text(error)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.red)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .padding(16)
                    .background(Color.red.opacity(0.08))
                    .cornerRadius(12)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                }
                
                if viewModel.filteredCustomers.isEmpty {
                    Spacer()
                    VStack(spacing: 16) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 48))
                            .foregroundColor(Color(hex: "CBD5E1"))
                        Text("No conversations found")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(Color(hex: "64748B"))
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.filteredCustomers) { thread in
                                NavigationLink(
                                    destination: ChatView(viewModel: viewModel, customer: thread.customer)
                                        .onAppear {
                                            viewModel.selectedCustomer = thread.customer
                                        }
                                        .onDisappear {
                                            viewModel.selectedCustomer = nil
                                        }
                                ) {
                                    ConversationRow(thread: thread)
                                }
                                .buttonStyle(ScaleButtonStyle())
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 20)
                    }
                }
            }
        }
        .navigationTitle("Conversations")
        .navigationBarTitleDisplayMode(.large)
        .onAppear {
            if let salon = authViewModel.selectedSalon {
                Task {
                    await viewModel.loadInbox(salonId: salon.id)
                }
            }
        }
        .onDisappear {
            viewModel.cleanAllSubscriptions()
        }
    }
}

// MARK: - Search Bar Component
struct SearchBar: View {
    @Binding var text: String
    
    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(Color(hex: "94A3B8"))
                .font(.system(size: 16, weight: .bold))
            
            TextField("Search chats…", text: $text)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(Color(hex: "1E293B"))
            
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(Color(hex: "94A3B8"))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: Color.black.opacity(0.02), radius: 10, x: 0, y: 5)
    }
}

// MARK: - Conversation List Row
struct ConversationRow: View {
    let thread: CustomerWithLastMessage
    
    var body: some View {
        HStack(spacing: 16) {
            // Letter Avatar
            ZStack {
                Circle()
                    .fill(Color(hex: "D18A90").opacity(0.1))
                    .frame(width: 52, height: 52)
                
                Text(avatarLetter(for: thread.customer))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Color(hex: "D18A90"))
            }
            
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(thread.customer.name ?? thread.customer.phoneNumber)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Color(hex: "1E293B"))
                        .lineLimit(1)
                    
                    Spacer()
                    
                    Text(formatMessageTime(thread.lastMessageAt))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Color(hex: "94A3B8"))
                }
                
                HStack {
                    Text((thread.lastMessageDirection == .outbound ? "→ " : "") + thread.lastMessageContent)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundColor(Color(hex: "64748B"))
                        .lineLimit(1)
                    
                    Spacer()
                    
                    // AI Status Tag
                    HStack(spacing: 4) {
                        if thread.customer.aiHandoffMode == .manual {
                            Image(systemName: "person.fill")
                            Text("Manual")
                        } else {
                            Image(systemName: "cpu.fill")
                            Text("Auto")
                        }
                    }
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        thread.customer.aiHandoffMode == .manual
                        ? Color(hex: "FCD34D").opacity(0.2) // Amber
                        : Color(hex: "34D399").opacity(0.18) // Emerald
                    )
                    .foregroundColor(
                        thread.customer.aiHandoffMode == .manual
                        ? Color(hex: "B45309")
                        : Color(hex: "065F46")
                    )
                    .clipShape(Capsule())
                }
            }
        }
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.02), radius: 10, x: 0, y: 5)
    }
    
    private func avatarLetter(for customer: Customer) -> String {
        if let name = customer.name, !name.isEmpty {
            return String(name.prefix(1)).uppercased()
        }
        return "#"
    }
    
    private func formatMessageTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        let now = Date()
        let calendar = Calendar.current
        
        let startOfToday = calendar.startOfDay(for: now)
        let sevenDaysAgo = startOfToday.addingTimeInterval(-6 * 24 * 60 * 60)
        
        if date >= startOfToday {
            formatter.dateFormat = "HH:mm"
            return formatter.string(from: date)
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else if date >= sevenDaysAgo {
            formatter.dateFormat = "EEE" // e.g. "Mon", "Tue"
            return formatter.string(from: date)
        } else {
            formatter.dateFormat = "dd.MM.yy" // e.g. "15.06.26"
            return formatter.string(from: date)
        }
    }
}
