import Foundation
import SwiftUI
import Supabase

// MARK: - Period

enum AnalyticsPeriod: String, CaseIterable, Identifiable {
    case today    = "Today"
    case week7    = "7D"
    case month    = "Month"
    case lastMonth = "Last Mo."
    case days90   = "90D"
    var id: String { rawValue }
}

enum AnalyticsTab: String, CaseIterable, Identifiable {
    case overview   = "Overview"
    case bookings   = "Bookings"
    case customers  = "Customers"
    case team       = "Team"
    case services   = "Services"
    var id: String { rawValue }
}

// MARK: - Summary models

struct DailyStat: Identifiable {
    let id: String
    let date: Date
    let revenue: Double
    let appointments: Int
    let newCustomers: Int
}

struct EmployeeStat: Identifiable {
    let id: UUID
    let name: String
    let appointments: Int
    let revenue: Double
    let completionRate: Double
}

struct ServiceStat: Identifiable {
    let id: UUID
    let name: String
    let category: String
    let count: Int
    let revenue: Double
}

struct HourHeatCell: Identifiable {
    let id: String
    let day: Int  // 0=Mon … 6=Sun
    let hour: Int // 8…21
    let count: Int
}

struct AnalyticsSummary {
    var totalRevenue: Double = 0
    var totalAppointments: Int = 0
    var completedCount: Int = 0
    var cancelledCount: Int = 0
    var noShowCount: Int = 0
    var completionRate: Double = 0
    var newCustomers: Int = 0
    var returningRate: Double = 0
    var avgServiceValue: Double = 0
    var lostRevenue: Double = 0
    var dailyStats: [DailyStat] = []
    var employeeStats: [EmployeeStat] = []
    var serviceStats: [ServiceStat] = []
    var heatmap: [HourHeatCell] = []
}

// MARK: - ViewModel

@MainActor
class AnalyticsViewModel: ObservableObject {
    @Published var period: AnalyticsPeriod = .week7
    @Published var activeTab: AnalyticsTab = .overview
    @Published var summary = AnalyticsSummary()
    @Published var isLoading = false
    @Published var loadError: String? = nil

    private let supabase = SupabaseService.shared.client

    // Re-fetch when period changes
    func load(salonId: UUID) async {
        isLoading = true
        loadError = nil
        do {
            let (start, end) = dateRange(for: period)

            // Raw appointment data
            struct RawAppt: Codable {
                let id: UUID
                let startTime: Date
                let status: String
                let totalPrice: Double?
                let employeeId: UUID?
                let customerId: UUID?
                let createdAt: Date
                let appointmentServices: [RawSvc]?
                let employees: RawEmployee?

                enum CodingKeys: String, CodingKey {
                    case id, status, employees
                    case startTime = "start_time"
                    case totalPrice = "total_price"
                    case employeeId = "employee_id"
                    case customerId = "customer_id"
                    case createdAt = "created_at"
                    case appointmentServices = "appointment_services"
                }
            }
            struct RawSvc: Codable {
                let services: RawSvcInfo?
                struct RawSvcInfo: Codable {
                    let id: UUID
                    let name: String
                    let category: String?
                    let price: Double?
                }
                enum CodingKeys: String, CodingKey { case services }
            }
            struct RawEmployee: Codable {
                let id: UUID
                let name: String
                enum CodingKeys: String, CodingKey { case id, name }
            }

            let appts: [RawAppt] = try await supabase
                .from("appointments")
                .select("*, employees(id, name), appointment_services(services(id, name, category, price))")
                .eq("salon_id", value: salonId.uuidString)
                .gte("start_time", value: iso(start))
                .lte("start_time", value: iso(end))
                .execute()
                .value

            // New customers in period
            struct RawCustomer: Codable { let id: UUID; let createdAt: Date; enum CodingKeys: String, CodingKey { case id; case createdAt = "created_at" } }
            let newCusts: [RawCustomer] = try await supabase
                .from("customers")
                .select("id, created_at")
                .eq("salon_id", value: salonId.uuidString)
                .gte("created_at", value: iso(start))
                .lte("created_at", value: iso(end))
                .execute()
                .value

            // Build summary
            let completed = appts.filter { $0.status == "completed" }
            let cancelled = appts.filter { $0.status == "cancelled" }
            let noShow    = appts.filter { $0.status == "no_show" }

            let totalRevenue = completed.compactMap { $0.totalPrice }.reduce(0, +)
            let lostRevenue  = (cancelled + noShow).compactMap { $0.totalPrice }.reduce(0, +)
            let completionRate = appts.isEmpty ? 0 : Double(completed.count) / Double(appts.count)
            let avgSvcValue = completed.isEmpty ? 0 : totalRevenue / Double(completed.count)

            // Daily stats
            let cal = Calendar.current
            var dayMap: [String: (rev: Double, count: Int, newC: Int)] = [:]
            let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
            for appt in completed {
                let key = df.string(from: appt.startTime)
                var d = dayMap[key] ?? (0, 0, 0)
                d.count += 1
                d.rev += appt.totalPrice ?? 0
                dayMap[key] = d
            }
            var dailyStats: [DailyStat] = dayMap.compactMap { key, val in
                guard let date = df.date(from: key) else { return nil }
                return DailyStat(id: key, date: date, revenue: val.rev, appointments: val.count, newCustomers: 0)
            }.sorted { $0.date < $1.date }

            // Employee stats
            var empMap: [UUID: (name: String, count: Int, rev: Double, total: Int)] = [:]
            for appt in appts {
                guard let empId = appt.employeeId, let emp = appt.employees else { continue }
                var e = empMap[empId] ?? (emp.name, 0, 0, 0)
                e.total += 1
                if appt.status == "completed" {
                    e.count += 1; e.rev += appt.totalPrice ?? 0
                }
                empMap[empId] = e
            }
            let employeeStats = empMap.map { id, val in
                EmployeeStat(id: id, name: val.name, appointments: val.count, revenue: val.rev,
                             completionRate: val.total > 0 ? Double(val.count) / Double(val.total) : 0)
            }.sorted { $0.revenue > $1.revenue }

            // Service stats
            var svcMap: [UUID: (name: String, cat: String, count: Int, rev: Double)] = [:]
            for appt in completed {
                for svcRow in appt.appointmentServices ?? [] {
                    guard let svc = svcRow.services else { continue }
                    var s = svcMap[svc.id] ?? (svc.name, svc.category ?? "", 0, 0)
                    s.count += 1; s.rev += svc.price ?? 0
                    svcMap[svc.id] = s
                }
            }
            let serviceStats = svcMap.map { id, val in
                ServiceStat(id: id, name: val.name, category: val.cat, count: val.count, revenue: val.rev)
            }.sorted { $0.count > $1.count }

            // Hour heatmap
            var heatMap: [String: Int] = [:]
            for appt in appts where appt.status != "cancelled" {
                let weekday = cal.component(.weekday, from: appt.startTime) // 1=Sun
                let dayIdx = weekday == 1 ? 6 : weekday - 2 // Mon=0 … Sun=6
                let hour = cal.component(.hour, from: appt.startTime)
                let key = "\(dayIdx)-\(hour)"
                heatMap[key, default: 0] += 1
            }
            let heatCells = (0..<7).flatMap { day in
                (8..<22).map { hour -> HourHeatCell in
                    let key = "\(day)-\(hour)"
                    return HourHeatCell(id: key, day: day, hour: hour, count: heatMap[key] ?? 0)
                }
            }

            // Returning rate: customers who had a prior appointment before this period
            let uniqueCustIds = Set(appts.compactMap { $0.customerId })
            let returningCustIds: [UUID] = try await {
                if uniqueCustIds.isEmpty { return [] }
                let ids = uniqueCustIds.map { $0.uuidString }
                struct RC: Codable { let customerId: UUID; enum CodingKeys: String, CodingKey { case customerId = "customer_id" } }
                let prev: [RC] = try await supabase
                    .from("appointments")
                    .select("customer_id")
                    .eq("salon_id", value: salonId.uuidString)
                    .lt("start_time", value: iso(start))
                    .in("customer_id", values: ids)
                    .execute()
                    .value
                return prev.map { $0.customerId }
            }()
            let returningRate = uniqueCustIds.isEmpty ? 0 : Double(Set(returningCustIds).count) / Double(uniqueCustIds.count)

            summary = AnalyticsSummary(
                totalRevenue: totalRevenue,
                totalAppointments: appts.count,
                completedCount: completed.count,
                cancelledCount: cancelled.count,
                noShowCount: noShow.count,
                completionRate: completionRate,
                newCustomers: newCusts.count,
                returningRate: returningRate,
                avgServiceValue: avgSvcValue,
                lostRevenue: lostRevenue,
                dailyStats: dailyStats,
                employeeStats: employeeStats,
                serviceStats: serviceStats,
                heatmap: heatCells
            )
        } catch {
            loadError = error.localizedDescription
        }
        isLoading = false
    }

    private func dateRange(for period: AnalyticsPeriod) -> (start: Date, end: Date) {
        let now = Date()
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        switch period {
        case .today:
            return (today, cal.date(byAdding: .day, value: 1, to: today)!)
        case .week7:
            return (cal.date(byAdding: .day, value: -6, to: today)!, cal.date(byAdding: .day, value: 1, to: today)!)
        case .month:
            return (cal.date(from: cal.dateComponents([.year, .month], from: today))!, cal.date(byAdding: .day, value: 1, to: today)!)
        case .lastMonth:
            let startOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: today))!
            let start = cal.date(byAdding: .month, value: -1, to: startOfMonth)!
            return (start, startOfMonth)
        case .days90:
            return (cal.date(byAdding: .day, value: -89, to: today)!, cal.date(byAdding: .day, value: 1, to: today)!)
        }
    }

    private func iso(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: date)
    }
}
