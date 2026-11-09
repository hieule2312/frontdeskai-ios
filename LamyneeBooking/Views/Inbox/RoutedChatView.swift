import SwiftUI

struct RoutedChatView: View {
    let customerId: UUID
    @ObservedObject var viewModel: InboxViewModel
    @State private var customer: Customer?
    @State private var error: String?

    var body: some View {
        Group {
            if let customer { ChatView(viewModel: viewModel, customer: customer) }
            else if let error { ContentUnavailableView("Couldn't open conversation", systemImage: "wifi.exclamationmark", description: Text(error)) }
            else { ProgressView("Opening conversation…") }
        }
        .task(id: customerId) {
            do {
                let loaded: Customer
                if let cached = viewModel.customers.first(where: { $0.id == customerId })?.customer { loaded = cached }
                else { loaded = try await LamyneeAPIService.shared.fetchCustomerDetail(id: customerId).customer }
                guard !Task.isCancelled else { return }
                customer = loaded
                viewModel.selectedCustomer = loaded
            } catch { self.error = error.localizedDescription }
        }
        .onDisappear { viewModel.selectedCustomer = nil }
    }
}
