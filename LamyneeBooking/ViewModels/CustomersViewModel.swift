import Foundation
import SwiftUI

// MARK: - Supporting types

struct CustomerRow: Identifiable {
    let id: UUID
    let name: String
    let phoneNumber: String
    let email: String?
    let birthday: String?
    var isBlacklisted: Bool
    let notes: String?
    let createdAt: Date
    var aiHandoffMode: AIHandoffMode
    var totalVisits: Int
    var totalSpend: Double
    var lastVisit: Date?
    var noShows: Int
    var preferredService: String?
    var churnRisk: ChurnRisk
}

enum ChurnRisk: String {
    case low, medium, high, unknown
    var dot: String {
        switch self { case .low: return "🟢"; case .medium: return "🟡"; case .high: return "🔴"; case .unknown: return "⚪" }
    }
    var bgColor: Color {
        switch self {
        case .low: return Color.badgeEmeraldBg
        case .medium: return Color.badgeAmberBg
        case .high: return Color.badgeRoseBg
        case .unknown: return Color.slate50
        }
    }
    var fgColor: Color {
        switch self {
        case .low: return Color.badgeEmeraldText
        case .medium: return Color.badgeAmberText
        case .high: return Color.badgeRoseText
        case .unknown: return Color.slate400
        }
    }
}

struct CustomerKPIs {
    var total: Int = 0
    var newThisMonth: Int = 0
    var avgSpend: Double = 0
    var topSpenderName: String? = nil
    var topSpenderAmount: Double = 0
}

enum CustomerFilter: String, CaseIterable {
    case all = "All"
    case vip = "VIP"
    case atRisk = "At-Risk"
    case blacklisted = "Blacklisted"
}

enum CustomerSort: String {
    case lastVisit, name, spend, visits
}

// MARK: - ViewModel

@MainActor
class CustomersViewModel: ObservableObject {
    @Published var rows: [CustomerRow] = []
    @Published var kpis = CustomerKPIs()
    @Published var isLoading = false
    @Published var loadError: String? = nil
    @Published var searchText = ""
    @Published var activeFilter: CustomerFilter = .all
    @Published var activeSort: CustomerSort = .lastVisit
    @Published var selectedRow: CustomerRow? = nil

    private let apiService = LamyneeAPIService.shared

    var filtered: [CustomerRow] {
        var result = rows
        switch activeFilter {
        case .all: break
        case .vip: result = result.filter { $0.totalVisits >= 5 || $0.totalSpend >= 200 }
        case .atRisk: result = result.filter { $0.churnRisk == .high || $0.churnRisk == .medium }
        case .blacklisted: result = result.filter { $0.isBlacklisted }
        }
        let q = searchText.lowercased().trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            result = result.filter {
                $0.name.lowercased().contains(q) ||
                $0.phoneNumber.lowercased().contains(q) ||
                ($0.email ?? "").lowercased().contains(q)
            }
        }
        switch activeSort {
        case .lastVisit: result.sort { ($0.lastVisit ?? .distantPast) > ($1.lastVisit ?? .distantPast) }
        case .name: result.sort { $0.name < $1.name }
        case .spend: result.sort { $0.totalSpend > $1.totalSpend }
        case .visits: result.sort { $0.totalVisits > $1.totalVisits }
        }
        return result
    }

    func load(salonId: UUID) async {
        isLoading = true
        loadError = nil
        do {
            let customers = try await apiService.fetchCustomers(salonId: salonId)
            
            let now = Date()
            let cal = Calendar.current
            let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: now))!

            // For each customer, try to get detail with analytics
            var builtRows: [CustomerRow] = []
            for customer in customers {
                // Attempt to fetch enriched detail (with analytics from backend)
                var totalVisits = 0
                var totalSpend = 0.0
                var noShows = 0
                var lastVisit: Date? = nil
                var preferredService: String? = nil
                var churn: ChurnRisk = .unknown
                
                if let detail = try? await apiService.fetchCustomerDetail(id: customer.id) {
                    totalVisits = detail.analytics.totalVisits
                    totalSpend = detail.analytics.totalSpend
                    noShows = detail.analytics.noShowCount
                    preferredService = detail.analytics.preferredService
                    
                    if let days = detail.analytics.daysSinceLastVisit {
                        lastVisit = cal.date(byAdding: .day, value: -days, to: now)
                    }
                    
                    switch detail.analytics.churnRisk {
                    case "low": churn = .low
                    case "medium": churn = .medium
                    case "high": churn = .high
                    default: churn = .unknown
                    }
                }

                builtRows.append(CustomerRow(
                    id: customer.id,
                    name: customer.name ?? customer.phoneNumber,
                    phoneNumber: customer.phoneNumber,
                    email: customer.email,
                    birthday: customer.birthday,
                    isBlacklisted: customer.isBlacklisted,
                    notes: customer.notes,
                    createdAt: customer.createdAt,
                    aiHandoffMode: customer.aiHandoffMode,
                    totalVisits: totalVisits,
                    totalSpend: totalSpend,
                    lastVisit: lastVisit,
                    noShows: noShows,
                    preferredService: preferredService,
                    churnRisk: churn
                ))
            }
            rows = builtRows

            // KPIs
            let total = builtRows.count
            let newThisMonth = builtRows.filter { $0.createdAt >= monthStart }.count
            let avgSpend = builtRows.isEmpty ? 0 : builtRows.map { $0.totalSpend }.reduce(0, +) / Double(builtRows.count)
            let topSpender = builtRows.max(by: { $0.totalSpend < $1.totalSpend })
            kpis = CustomerKPIs(
                total: total,
                newThisMonth: newThisMonth,
                avgSpend: avgSpend,
                topSpenderName: topSpender?.name,
                topSpenderAmount: topSpender?.totalSpend ?? 0
            )
        } catch {
            loadError = error.localizedDescription
        }
        isLoading = false
    }

    func toggleBlacklist(_ row: CustomerRow) async {
        let newVal = !row.isBlacklisted
        if let idx = rows.firstIndex(where: { $0.id == row.id }) {
            rows[idx].isBlacklisted = newVal
        }
        do {
            _ = try await apiService.updateCustomer(id: row.id, fields: ["is_blacklisted": newVal])
        } catch {
            // Rollback on failure
            if let idx = rows.firstIndex(where: { $0.id == row.id }) { rows[idx].isBlacklisted = !newVal }
            loadError = error.localizedDescription
        }
    }

    func toggleHandoff(_ row: CustomerRow) async {
        let newMode: AIHandoffMode = row.aiHandoffMode == .manual ? .auto : .manual
        if let idx = rows.firstIndex(where: { $0.id == row.id }) { rows[idx].aiHandoffMode = newMode }
        do {
            _ = try await apiService.updateCustomer(id: row.id, fields: ["ai_handoff_mode": newMode.rawValue])
        } catch {
            // Rollback on failure
            if let idx = rows.firstIndex(where: { $0.id == row.id }) { rows[idx].aiHandoffMode = row.aiHandoffMode }
            loadError = error.localizedDescription
        }
    }

    func updateField(_ id: UUID, field: String, value: String) async {
        do {
            _ = try await apiService.updateCustomer(id: id, fields: [field: value])
            // Update local state
            if let idx = rows.firstIndex(where: { $0.id == id }) {
                switch field {
                case "name":
                    rows[idx] = CustomerRow(id: rows[idx].id, name: value, phoneNumber: rows[idx].phoneNumber, email: rows[idx].email, birthday: rows[idx].birthday, isBlacklisted: rows[idx].isBlacklisted, notes: rows[idx].notes, createdAt: rows[idx].createdAt, aiHandoffMode: rows[idx].aiHandoffMode, totalVisits: rows[idx].totalVisits, totalSpend: rows[idx].totalSpend, lastVisit: rows[idx].lastVisit, noShows: rows[idx].noShows, preferredService: rows[idx].preferredService, churnRisk: rows[idx].churnRisk)
                default: break
                }
            }
        } catch {
            loadError = "Failed to update: \(error.localizedDescription)"
        }
    }
}
