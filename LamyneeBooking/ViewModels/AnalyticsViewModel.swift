import Foundation
import SwiftUI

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

    private let apiService = LamyneeAPIService.shared

    func load(salonId: UUID) async {
        isLoading = true
        loadError = nil
        do {
            let (start, end) = dateRange(for: period)
            let response = try await apiService.fetchAnalytics(salonId: salonId, from: start, to: end)
            
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd"
            
            // Map API response to local summary models
            let dailyStats: [DailyStat] = (response.dailyStats ?? []).compactMap { stat in
                guard let date = df.date(from: stat.date) else { return nil }
                return DailyStat(id: stat.date, date: date, revenue: stat.revenue, appointments: stat.appointments, newCustomers: stat.newCustomers ?? 0)
            }
            
            let employeeStats: [EmployeeStat] = (response.employeeStats ?? []).map { stat in
                EmployeeStat(id: stat.id, name: stat.name, appointments: stat.appointments, revenue: stat.revenue, completionRate: stat.completionRate ?? 0)
            }
            
            let serviceStats: [ServiceStat] = (response.serviceStats ?? []).map { stat in
                ServiceStat(id: stat.id, name: stat.name, category: stat.category ?? "", count: stat.count, revenue: stat.revenue)
            }
            
            let heatCells: [HourHeatCell] = (response.heatmap ?? []).map { cell in
                HourHeatCell(id: "\(cell.day)-\(cell.hour)", day: cell.day, hour: cell.hour, count: cell.count)
            }
            
            // Fill in empty heatmap cells for display
            var heatMap = heatCells
            if heatCells.isEmpty {
                heatMap = (0..<7).flatMap { day in
                    (8..<22).map { hour in
                        HourHeatCell(id: "\(day)-\(hour)", day: day, hour: hour, count: 0)
                    }
                }
            }
            
            summary = AnalyticsSummary(
                totalRevenue: response.totalRevenue ?? 0,
                totalAppointments: response.totalAppointments ?? 0,
                completedCount: response.completedCount ?? 0,
                cancelledCount: response.cancelledCount ?? 0,
                noShowCount: response.noShowCount ?? 0,
                completionRate: response.completionRate ?? 0,
                newCustomers: response.newCustomers ?? 0,
                returningRate: response.returningRate ?? 0,
                avgServiceValue: response.avgServiceValue ?? 0,
                lostRevenue: response.lostRevenue ?? 0,
                dailyStats: dailyStats,
                employeeStats: employeeStats,
                serviceStats: serviceStats,
                heatmap: heatMap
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
}
