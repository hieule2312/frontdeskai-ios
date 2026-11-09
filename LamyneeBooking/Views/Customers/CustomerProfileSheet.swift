import SwiftUI

struct CustomerProfileSheet: View {
    let customer: Customer
    @StateObject private var viewModel = CustomersViewModel()
    @State private var row: CustomerRow?
    @State private var error: String?

    var body: some View {
        Group {
            if let row {
                CustomerDetailView(row: row, viewModel: viewModel)
            } else {
                NavigationStack {
                    Group {
                        if let error {
                            ContentUnavailableView("Couldn't load customer", systemImage: "wifi.exclamationmark", description: Text(error))
                        } else {
                            ProgressView("Loading customer…")
                        }
                    }
                    .navigationTitle("Customer")
                }
            }
        }
        .task {
            do {
                let detail = try await LamyneeAPIService.shared.fetchCustomerDetail(id: customer.id)
                let customer = detail.customer
                let stats = detail.analytics
                let loaded = CustomerRow(id: customer.id, name: customer.name ?? customer.phoneNumber, phoneNumber: customer.phoneNumber, email: customer.email, birthday: customer.birthday, isBlacklisted: customer.isBlacklisted, notes: customer.notes, createdAt: customer.createdAt, aiHandoffMode: customer.aiHandoffMode, totalVisits: stats.totalVisits, totalSpend: stats.totalSpend, lastVisit: customer.lastVisit, noShows: stats.noShowCount, preferredService: stats.preferredService, churnRisk: ChurnRisk(rawValue: stats.churnRisk) ?? .unknown)
                viewModel.rows = [loaded]
                row = loaded
            } catch { self.error = error.localizedDescription }
        }
        .presentationDragIndicator(.visible)
    }
}
