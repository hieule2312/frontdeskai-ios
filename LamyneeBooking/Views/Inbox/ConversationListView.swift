import SwiftUI

struct ConversationListView: View {
    @StateObject private var viewModel = InboxViewModel()
    @EnvironmentObject var authViewModel: AuthViewModel
    @EnvironmentObject private var navigation: AppNavigation
    @Environment(\.scenePhase) private var scenePhase
    @State private var blacklistCustomer: Customer?
    @State private var detailCustomer: Customer?
    @State private var actionCount = 0
    @State private var isSearchPresented = false

    var body: some View {
        List(viewModel.filteredCustomers) { thread in
            NavigationLink {
                ChatView(viewModel: viewModel, customer: thread.customer)
                    .onAppear { viewModel.selectedCustomer = thread.customer }
                    .onDisappear { viewModel.selectedCustomer = nil }
            } label: {
                ConversationRow(thread: thread)
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            .listRowSeparatorTint(.slate100)
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button {
                    viewModel.toggleHandoffMode(for: thread.customer)
                    actionCount += 1
                } label: {
                    Label(thread.customer.aiHandoffMode == .manual ? "Give to AI" : "Take over", systemImage: thread.customer.aiHandoffMode == .manual ? "cpu" : "person.fill.checkmark")
                }
                .tint(thread.customer.aiHandoffMode == .manual ? .statusCompleted : .badgeAmberText)
                .disabled(viewModel.isHandoffLoading)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button("Customer", systemImage: "person.text.rectangle") { detailCustomer = thread.customer }.tint(.appPrimary)
                Button("Blacklist", systemImage: "nosign") { blacklistCustomer = thread.customer }.tint(.statusNoShow)
            }
            .contextMenu {
                Button("Customer details", systemImage: "person.text.rectangle") { detailCustomer = thread.customer }
                if let url = URL(string: "tel:\(thread.customer.phoneNumber.filter { $0.isNumber || $0 == "+" })") {
                    Link("Call customer", destination: url)
                }
                Button("Copy phone", systemImage: "doc.on.doc") { UIPasteboard.general.string = thread.customer.phoneNumber }
                Button(thread.customer.aiHandoffMode == .manual ? "Give to AI" : "Take over", systemImage: "cpu") {
                    viewModel.toggleHandoffMode(for: thread.customer)
                }
            }
        }
        .listStyle(.plain)
        .background(Color.white)
        .searchable(text: $viewModel.searchText, isPresented: $isSearchPresented, prompt: "Search chats…")
        .modernSearch()
        .searchScopes($viewModel.scope, activation: .onSearchPresentation) {
            ForEach(ConversationScope.allCases) { scope in Text(scope.rawValue).tag(scope) }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Picker("Conversation type", selection: $viewModel.scope) {
                ForEach(ConversationScope.allCases) { scope in Text(scope.rawValue).tag(scope) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.white)
        }
        .overlay {
            if viewModel.isLoading && viewModel.customers.isEmpty {
                ProgressView("Loading conversations…").tint(.appPrimary)
            } else if viewModel.filteredCustomers.isEmpty {
                ContentUnavailableView("No conversations", systemImage: "bubble.left.and.bubble.right", description: Text("Try another filter or search."))
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let error = viewModel.loadError {
                Text(error).font(.footnote).foregroundStyle(.red).padding().frame(maxWidth: .infinity).background(Color.badgeRoseBg)
            }
        }
        .navigationDestination(item: $navigation.customerId) { id in
            RoutedChatView(customerId: id, viewModel: viewModel)
        }
        .navigationTitle("Inbox")
        .navigationBarTitleDisplayMode(.large)
        .refreshable { await reload() }
        .task(id: authViewModel.selectedSalon?.id) { await reload() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await reload() } } else { viewModel.cleanAllSubscriptions() }
        }
        .onDisappear { viewModel.cleanAllSubscriptions() }
        .sensoryFeedback(.selection, trigger: viewModel.scope)
        .sensoryFeedback(.impact(weight: .light), trigger: actionCount)
        .sheet(item: $detailCustomer) { customer in CustomerProfileSheet(customer: customer) }
        .confirmationDialog("Change blacklist status?", isPresented: Binding(get: { blacklistCustomer != nil }, set: { if !$0 { blacklistCustomer = nil } }), titleVisibility: .visible) {
            if let customer = blacklistCustomer {
                Button(customer.isBlacklisted ? "Remove from blacklist" : "Blacklist customer", role: .destructive) {
                    Task { await viewModel.setBlacklisted(customer, value: !customer.isBlacklisted) }
                }
            }
        }
    }

    private func reload() async {
        if let id = authViewModel.selectedSalon?.id { await viewModel.loadInbox(salonId: id) }
    }
}

// MARK: - Conversation Row
// Matches web message sidebar row exactly
struct ConversationRow: View {
    let thread: CustomerWithLastMessage

    var body: some View {
        HStack(spacing: 14) {
            // Avatar — User icon in circle, border changes on selection (handled by nav state)
            Image(systemName: "person.fill")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Color.slate300)
                .frame(width: 48, height: 48)
                .background(Color.slate50, in: Circle())
                .overlay(Circle().stroke(Color.slate200, lineWidth: 2))

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(thread.customer.name ?? thread.customer.phoneNumber)
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.slate900)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    // Time
                    Text(thread.lastMessageAt, format: .dateTime.hour().minute())
                        .font(.caption2)
                        .foregroundStyle(Color.slate400)
                }
                HStack {
                    // Last message preview
                    Text((thread.lastMessageDirection == .outbound ? "→ " : "") + thread.lastMessageContent)
                        .font(.caption)
                        .foregroundStyle(Color.slate400)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    // AI / Manual badge
                    BrandBadge(title: thread.customer.aiHandoffMode == .manual ? "Manual" : "Auto", icon: thread.customer.aiHandoffMode == .manual ? "person.fill" : "cpu", background: thread.customer.aiHandoffMode == .manual ? .badgeManualBg : .badgeAIAutoBg, foreground: thread.customer.aiHandoffMode == .manual ? .badgeManualText : .badgeAIAutoText)
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
