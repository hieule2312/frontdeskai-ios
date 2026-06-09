import SwiftUI

struct ConversationListView: View {
    @StateObject private var viewModel = InboxViewModel()
    @EnvironmentObject var authViewModel: AuthViewModel

    var body: some View {
        ZStack {
            // Matches web sidebar bg: #f7f3f0 champagne
            Color.champagneBg.ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Search bar ─────────────────────────────────────────────
                // bg-white border #d6cfc9 rounded-2xl py-3 pl-11 pr-4
                HStack(spacing: 0) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Color.slate400)
                        .padding(.leading, 14)

                    TextField("Search chats…", text: $viewModel.searchText)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.appForeground)
                        .padding(.vertical, 13)
                        .padding(.leading, 8)

                    if !viewModel.searchText.isEmpty {
                        Button { viewModel.searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(Color.slate400)
                                .font(.system(size: 15))
                                .padding(.trailing, 14)
                        }
                    }
                }
                .background(Color.appCard)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.borderStrong, lineWidth: 1))
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.slate50.opacity(0.5))

                // ── Error banner ───────────────────────────────────────────
                if let error = viewModel.loadError {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.red)
                        Text(error)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.red)
                    }
                    .padding(14)
                    .background(Color.red.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }

                // ── Conversation list ──────────────────────────────────────
                if viewModel.filteredCustomers.isEmpty {
                    Spacer()
                    VStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.appCard)
                                .frame(width: 80, height: 80)
                                .overlay(Circle().stroke(Color.borderStrong, lineWidth: 1))
                                .shadow(color: Color.black.opacity(0.03), radius: 8, x: 0, y: 4)
                            Image(systemName: "bubble.left.and.bubble.right")
                                .font(.system(size: 32))
                                .foregroundColor(Color.slate200)
                        }
                        Text("No conversations found")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(Color.slate400)
                            .textCase(.uppercase)
                            .tracking(2)
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(viewModel.filteredCustomers) { thread in
                                NavigationLink(
                                    destination: ChatView(viewModel: viewModel, customer: thread.customer)
                                        .onAppear { viewModel.selectedCustomer = thread.customer }
                                        .onDisappear { viewModel.selectedCustomer = nil }
                                ) {
                                    ConversationRow(thread: thread)
                                }
                                .buttonStyle(.plain)
                                Divider()
                                    .background(Color.slate100)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Conversations")
        .navigationBarTitleDisplayMode(.large)
        .onAppear {
            if let salon = authViewModel.selectedSalon {
                Task { await viewModel.loadInbox(salonId: salon.id) }
            }
        }
        .onDisappear { viewModel.cleanAllSubscriptions() }
    }
}

// MARK: - Conversation Row
// Matches web message sidebar row exactly
struct ConversationRow: View {
    let thread: CustomerWithLastMessage

    var body: some View {
        HStack(spacing: 14) {
            // Avatar — User icon in circle, border changes on selection (handled by nav state)
            ZStack {
                Circle()
                    .fill(Color.slate50)
                    .frame(width: 48, height: 48)
                    .overlay(Circle().stroke(Color.slate200, lineWidth: 2))
                Image(systemName: "person.fill")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(Color.slate300)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(thread.customer.name ?? thread.customer.phoneNumber)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Color.slate900)
                        .lineLimit(1)

                    Spacer()

                    HStack(spacing: 6) {
                        // AI / Manual badge
                        HStack(spacing: 3) {
                            Image(systemName: thread.customer.aiHandoffMode == .manual ? "person.fill" : "cpu.fill")
                                .font(.system(size: 8))
                            Text(thread.customer.aiHandoffMode == .manual ? "Manual" : "Auto")
                                .font(.system(size: 9, weight: .semibold))
                                .textCase(.uppercase)
                                .tracking(0.3)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(thread.customer.aiHandoffMode == .manual ? Color.badgeManualBg : Color.badgeAIAutoBg)
                        .foregroundColor(thread.customer.aiHandoffMode == .manual ? Color.badgeManualText : Color.badgeAIAutoText)
                        .clipShape(Capsule())

                        // Time
                        Text(formatTime(thread.lastMessageAt))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(Color.slate400)
                    }
                }

                // Last message preview
                Text((thread.lastMessageDirection == .outbound ? "→ " : "") + thread.lastMessageContent)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(Color.slate400)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Color.appCard)
        .contentShape(Rectangle())
    }

    private func formatTime(_ date: Date) -> String {
        let now = Date()
        let cal = Calendar.current
        let startOfToday = cal.startOfDay(for: now)
        if date >= startOfToday {
            let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: date)
        } else if cal.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            let sevenDaysAgo = cal.date(byAdding: .day, value: -6, to: startOfToday)!
            if date >= sevenDaysAgo {
                let f = DateFormatter(); f.dateFormat = "EEE"; return f.string(from: date)
            }
            let f = DateFormatter(); f.dateFormat = "dd/MM"; return f.string(from: date)
        }
    }
}
