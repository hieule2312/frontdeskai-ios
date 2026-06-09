import Foundation
import SwiftUI
import Supabase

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

    private let supabase = SupabaseService.shared.client

    var filtered: [CustomerRow] {
        var result = rows
        // Filter
        switch activeFilter {
        case .all: break
        case .vip: result = result.filter { $0.totalVisits >= 5 || $0.totalSpend >= 200 }
        case .atRisk: result = result.filter { $0.churnRisk == .high || $0.churnRisk == .medium }
        case .blacklisted: result = result.filter { $0.isBlacklisted }
        }
        // Search
        let q = searchText.lowercased().trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            result = result.filter {
                $0.name.lowercased().contains(q) ||
                $0.phoneNumber.lowercased().contains(q) ||
                ($0.email ?? "").lowercased().contains(q)
            }
        }
        // Sort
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
            // Fetch customers with their appointments for analytics
            struct RawCustomer: Codable {
                let id: UUID
                let name: String?
                let phoneNumber: String
                let email: String?
                let birthday: String?
                let isBlacklisted: Bool
                let notes: String?
                let createdAt: Date
                var aiHandoffMode: AIHandoffMode
                let appointments: [RawAppt]?

                enum CodingKeys: String, CodingKey {
                    case id, name, email, birthday, notes, appointments
                    case phoneNumber = "phone_number"
                    case isBlacklisted = "is_blacklisted"
                    case createdAt = "created_at"
                    case aiHandoffMode = "ai_handoff_mode"
                }
            }
            struct RawAppt: Codable {
                let startTime: Date
                let status: String
                let totalPrice: Double?
                let appointmentServices: [RawSvc]?

                enum CodingKeys: String, CodingKey {
                    case status
                    case startTime = "start_time"
                    case totalPrice = "total_price"
                    case appointmentServices = "appointment_services"
                }
            }
            struct RawSvc: Codable {
                let services: RawSvcName?
                struct RawSvcName: Codable { let name: String }
                enum CodingKeys: String, CodingKey { case services }
            }

            let raw: [RawCustomer] = try await supabase
                .from("customers")
                .select("*, appointments(start_time, status, total_price, appointment_services(services(name)))")
                .eq("salon_id", value: salonId.uuidString)
                .order("created_at", ascending: false)
                .execute()
                .value

            let now = Date()
            let cal = Calendar.current
            let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: now))!

            var builtRows: [CustomerRow] = []
            for c in raw {
                let appts = c.appointments ?? []
                let completed = appts.filter { $0.status == "completed" }
                let totalVisits = completed.count
                let totalSpend = completed.compactMap { $0.totalPrice }.reduce(0, +)
                let noShows = appts.filter { $0.status == "no_show" }.count
                let lastVisit = completed.map { $0.startTime }.max()
                let serviceCounts = appts.flatMap { $0.appointmentServices ?? [] }
                    .compactMap { $0.services?.name }
                    .reduce(into: [:] as [String: Int]) { $0[$1, default: 0] += 1 }
                let preferredService = serviceCounts.max(by: { $0.value < $1.value })?.key

                // Churn risk: days since last visit
                var churn: ChurnRisk = .unknown
                if let lv = lastVisit {
                    let days = cal.dateComponents([.day], from: lv, to: now).day ?? 0
                    churn = days < 30 ? .low : days < 60 ? .medium : .high
                }

                builtRows.append(CustomerRow(
                    id: c.id,
                    name: c.name ?? c.phoneNumber,
                    phoneNumber: c.phoneNumber,
                    email: c.email,
                    birthday: c.birthday,
                    isBlacklisted: c.isBlacklisted,
                    notes: c.notes,
                    createdAt: c.createdAt,
                    aiHandoffMode: c.aiHandoffMode,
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
            try await supabase
                .from("customers")
                .update(["is_blacklisted": newVal])
                .eq("id", value: row.id.uuidString)
                .execute()
        } catch {
            // Rollback
            if let idx = rows.firstIndex(where: { $0.id == row.id }) { rows[idx].isBlacklisted = !newVal }
        }
    }

    func toggleHandoff(_ row: CustomerRow) async {
        let newMode: AIHandoffMode = row.aiHandoffMode == .manual ? .auto : .manual
        if let idx = rows.firstIndex(where: { $0.id == row.id }) { rows[idx].aiHandoffMode = newMode }
        do {
            try await supabase
                .from("customers")
                .update(["ai_handoff_mode": newMode.rawValue])
                .eq("id", value: row.id.uuidString)
                .execute()
        } catch {
            if let idx = rows.firstIndex(where: { $0.id == row.id }) { rows[idx].aiHandoffMode = row.aiHandoffMode }
        }
    }

    func updateField(_ id: UUID, field: String, value: String) async {
        do {
            try await supabase
                .from("customers")
                .update([field: value])
                .eq("id", value: id.uuidString)
                .execute()
            if let idx = rows.firstIndex(where: { $0.id == id }) {
                switch field {
                case "name": rows[idx] = CustomerRow(id: rows[idx].id, name: value, phoneNumber: rows[idx].phoneNumber, email: rows[idx].email, birthday: rows[idx].birthday, isBlacklisted: rows[idx].isBlacklisted, notes: rows[idx].notes, createdAt: rows[idx].createdAt, aiHandoffMode: rows[idx].aiHandoffMode, totalVisits: rows[idx].totalVisits, totalSpend: rows[idx].totalSpend, lastVisit: rows[idx].lastVisit, noShows: rows[idx].noShows, preferredService: rows[idx].preferredService, churnRisk: rows[idx].churnRisk)
                case "notes":
                    var r = rows[idx]; _ = r // notes not mutable in struct, rebuild
                default: break
                }
            }
        } catch { print("[CustomersViewModel] updateField error: \(error)") }
    }
}
