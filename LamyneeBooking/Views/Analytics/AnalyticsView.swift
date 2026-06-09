import SwiftUI

struct AnalyticsView: View {
    @StateObject private var viewModel = AnalyticsViewModel()
    @EnvironmentObject var authViewModel: AuthViewModel

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Period picker row ──────────────────────────────────────
                // Matches web pill row exactly: bg-slate-100 border-slate-200 p-0.5 rounded-lg
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(AnalyticsPeriod.allCases) { period in
                            let isActive = viewModel.period == period
                            Button {
                                viewModel.period = period
                                if let salon = authViewModel.selectedSalon {
                                    Task { await viewModel.load(salonId: salon.id) }
                                }
                            } label: {
                                Text(period.rawValue)
                                    .font(.system(size: 9, weight: .bold))
                                    .textCase(.uppercase)
                                    .tracking(0.3)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(isActive ? Color.appCard : Color.clear)
                                    .foregroundColor(isActive ? Color.appPrimary : Color.slate400)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                    .shadow(color: isActive ? Color.black.opacity(0.06) : .clear, radius: 4, x: 0, y: 1)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(Color.slate100)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.slate200, lineWidth: 1))
                    .padding(.horizontal, 16)
                }
                .padding(.vertical, 12)
                .background(Color.appCard)
                .overlay(Rectangle().frame(height: 1).foregroundColor(Color.appBorder), alignment: .bottom)

                // ── Tab bar ────────────────────────────────────────────────
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        ForEach(AnalyticsTab.allCases) { tab in
                            let isActive = viewModel.activeTab == tab
                            Button {
                                withAnimation(.easeInOut(duration: 0.15)) { viewModel.activeTab = tab }
                            } label: {
                                VStack(spacing: 0) {
                                    Text(tab.rawValue)
                                        .font(.system(size: 14, weight: isActive ? .bold : .medium))
                                        .foregroundColor(isActive ? Color.appPrimary : Color.slate400)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 10)
                                    Rectangle()
                                        .fill(isActive ? Color.appPrimary : Color.clear)
                                        .frame(height: 2)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 4)
                }
                .background(Color.appCard)
                .overlay(Rectangle().frame(height: 1).foregroundColor(Color.appBorder), alignment: .bottom)

                if viewModel.isLoading {
                    Spacer()
                    ProgressView().tint(Color.appPrimary).scaleEffect(1.2)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            switch viewModel.activeTab {
                            case .overview:   OverviewTab(vm: viewModel)
                            case .bookings:   BookingsTab(vm: viewModel)
                            case .customers:  CustomersAnalyticsTab(vm: viewModel)
                            case .team:       TeamAnalyticsTab(vm: viewModel)
                            case .services:   ServicesAnalyticsTab(vm: viewModel)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                    }
                }
            }
        }
        .navigationTitle("Analytics")
        .navigationBarTitleDisplayMode(.large)
        .onAppear {
            if let salon = authViewModel.selectedSalon, viewModel.summary.totalAppointments == 0 {
                Task { await viewModel.load(salonId: salon.id) }
            }
        }
    }
}

// MARK: - Overview Tab
private struct OverviewTab: View {
    let vm: AnalyticsViewModel
    var body: some View {
        // KPI cards 2-col grid
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            AnalyticsKPICard(icon: "eurosign.circle.fill", label: "Revenue", value: String(format: "€%.2f", vm.summary.totalRevenue), accentBg: .badgeEmeraldBg, accentFg: .badgeEmeraldText)
            AnalyticsKPICard(icon: "calendar.badge.checkmark", label: "Appointments", value: "\(vm.summary.totalAppointments)", accentBg: .badgeSkyBg, accentFg: .badgeSkyText)
            AnalyticsKPICard(icon: "checkmark.seal.fill", label: "Completion", value: String(format: "%.0f%%", vm.summary.completionRate * 100), accentBg: .badgeVioletBg, accentFg: .badgeVioletText)
            AnalyticsKPICard(icon: "xmark.circle.fill", label: "Lost Revenue", value: String(format: "€%.2f", vm.summary.lostRevenue), accentBg: .badgeRoseBg, accentFg: .badgeRoseText)
            AnalyticsKPICard(icon: "person.badge.plus", label: "New Customers", value: "\(vm.summary.newCustomers)", accentBg: .badgeAmberBg, accentFg: .badgeAmberText)
            AnalyticsKPICard(icon: "arrow.triangle.2.circlepath", label: "Avg Value", value: String(format: "€%.2f", vm.summary.avgServiceValue), accentBg: .badgeSkyBg, accentFg: .badgeSkyText)
        }

        // Revenue bar chart
        if !vm.summary.dailyStats.isEmpty {
            RevenueBarChart(stats: vm.summary.dailyStats)
        }
    }
}

// MARK: - Bookings Tab
private struct BookingsTab: View {
    let vm: AnalyticsViewModel
    var body: some View {
        // Status breakdown
        let s = vm.summary
        VStack(spacing: 0) {
            StatusRow(label: "Completed", count: s.completedCount, color: .badgeEmeraldText, bg: .badgeEmeraldBg)
            Divider().background(Color.appBorder)
            StatusRow(label: "Cancelled", count: s.cancelledCount, color: .statusCancelled, bg: .statusCancelledBg)
            Divider().background(Color.appBorder)
            StatusRow(label: "No-show", count: s.noShowCount, color: .badgeRoseText, bg: .badgeRoseBg)
        }
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))

        // Busiest hours heatmap
        HeatmapView(cells: vm.summary.heatmap)
    }
}

// MARK: - Customers Analytics Tab
private struct CustomersAnalyticsTab: View {
    let vm: AnalyticsViewModel
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            AnalyticsKPICard(icon: "person.badge.plus", label: "New", value: "\(vm.summary.newCustomers)", accentBg: .badgeEmeraldBg, accentFg: .badgeEmeraldText)
            AnalyticsKPICard(icon: "arrow.clockwise", label: "Returning", value: String(format: "%.0f%%", vm.summary.returningRate * 100), accentBg: .badgeSkyBg, accentFg: .badgeSkyText)
        }
    }
}

// MARK: - Team Analytics Tab
private struct TeamAnalyticsTab: View {
    let vm: AnalyticsViewModel
    var body: some View {
        if vm.summary.employeeStats.isEmpty {
            emptyState
        } else {
            let maxRev = vm.summary.employeeStats.map { $0.revenue }.max() ?? 1
            VStack(spacing: 0) {
                ForEach(Array(vm.summary.employeeStats.enumerated()), id: \.element.id) { idx, emp in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            let pair = AvatarColorPalette.pair(for: emp.id.uuidString)
                            ZStack {
                                Circle().fill(pair.bg).frame(width: 32, height: 32)
                                Text(String(emp.name.prefix(1)).uppercased())
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(pair.fg)
                            }
                            Text(emp.name)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.appForeground)
                            Spacer()
                            Text("\(emp.appointments)")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Color.slate500)
                            Text(String(format: "€%.0f", emp.revenue))
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(Color.appPrimary)
                        }
                        // Progress bar
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 4).fill(Color.slate100).frame(height: 6)
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.appPrimary)
                                    .frame(width: maxRev > 0 ? geo.size.width * (emp.revenue / maxRev) : 0, height: 6)
                            }
                        }
                        .frame(height: 6)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    if idx < vm.summary.employeeStats.count - 1 {
                        Divider().background(Color.appBorder)
                    }
                }
            }
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "person.2.slash").font(.system(size: 36)).foregroundColor(Color.slate200)
            Text("No team data").font(.system(size: 14, weight: .semibold)).foregroundColor(Color.slate400)
        }.padding(.top, 40)
    }
}

// MARK: - Services Analytics Tab
private struct ServicesAnalyticsTab: View {
    let vm: AnalyticsViewModel
    var body: some View {
        if vm.summary.serviceStats.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "scissors").font(.system(size: 36)).foregroundColor(Color.slate200)
                Text("No service data").font(.system(size: 14, weight: .semibold)).foregroundColor(Color.slate400)
            }.padding(.top, 40)
        } else {
            let maxCount = vm.summary.serviceStats.map { $0.count }.max() ?? 1
            VStack(spacing: 0) {
                ForEach(Array(vm.summary.serviceStats.prefix(10).enumerated()), id: \.element.id) { idx, svc in
                    HStack(spacing: 12) {
                        Rectangle()
                            .fill(CategoryColorPalette.color(for: svc.category))
                            .frame(width: 4)
                            .clipShape(Capsule())
                        VStack(alignment: .leading, spacing: 3) {
                            Text(svc.name)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.appForeground)
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 3).fill(Color.slate100).frame(height: 5)
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(CategoryColorPalette.color(for: svc.category))
                                        .frame(width: geo.size.width * CGFloat(svc.count) / CGFloat(maxCount), height: 5)
                                }
                            }.frame(height: 5)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(svc.count)x").font(.system(size: 12, weight: .bold)).foregroundColor(Color.slate500)
                            Text(String(format: "€%.0f", svc.revenue)).font(.system(size: 12, weight: .semibold)).foregroundColor(Color.appPrimary)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    if idx < min(vm.summary.serviceStats.count, 10) - 1 {
                        Divider().background(Color.appBorder)
                    }
                }
            }
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
        }
    }
}

// MARK: - Analytics KPI Card
struct AnalyticsKPICard: View {
    let icon: String
    let label: String
    let value: String
    let accentBg: Color
    let accentFg: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(label.uppercased())
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(Color.slate400)
                    .tracking(0.5)
                    .lineLimit(1)
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 9).fill(accentBg).frame(width: 34, height: 34)
                    Image(systemName: icon).font(.system(size: 14)).foregroundColor(accentFg)
                }
            }
            Text(value)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(Color.slate900)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 3)
    }
}

// MARK: - Revenue Bar Chart
struct RevenueBarChart: View {
    let stats: [DailyStat]
    private let maxBarHeight: CGFloat = 120

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Revenue")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.appForeground)

            let maxRev = stats.map { $0.revenue }.max() ?? 1
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(stats) { stat in
                        VStack(spacing: 4) {
                            if stat.revenue > 0 {
                                Text(String(format: "€%.0f", stat.revenue))
                                    .font(.system(size: 8, weight: .semibold))
                                    .foregroundColor(Color.slate500)
                                    .lineLimit(1)
                            }
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.appPrimary)
                                .frame(width: 28, height: max(4, maxBarHeight * (stat.revenue / maxRev)))
                            Text(shortDate(stat.date))
                                .font(.system(size: 8))
                                .foregroundColor(Color.slate400)
                        }
                    }
                }
                .frame(minWidth: UIScreen.main.bounds.width - 64)
                .padding(.vertical, 4)
            }
        }
        .padding(16)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
    }

    private func shortDate(_ date: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "d/M"; return f.string(from: date)
    }
}

// MARK: - Status Row
private struct StatusRow: View {
    let label: String
    let count: Int
    let color: Color
    let bg: Color
    var body: some View {
        HStack {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(label).font(.system(size: 14, weight: .medium)).foregroundColor(.appForeground)
            }
            Spacer()
            Text("\(count)")
                .font(.system(size: 15, weight: .bold))
                .padding(.horizontal, 12).padding(.vertical, 4)
                .background(bg).foregroundColor(color)
                .clipShape(Capsule())
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
    }
}

// MARK: - Heatmap
struct HeatmapView: View {
    let cells: [HourHeatCell]
    private let days = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
    private let hours = Array(8..<22)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Busiest Hours")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.appForeground)

            let maxCount = cells.map { $0.count }.max() ?? 1
            let cellMap = Dictionary(uniqueKeysWithValues: cells.map { ("\($0.day)-\($0.hour)", $0.count) })

            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 2) {
                    // Header row
                    HStack(spacing: 2) {
                        Text("").frame(width: 30)
                        ForEach(0..<7, id: \.self) { d in
                            Text(days[d])
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(Color.slate400)
                                .frame(width: 28, height: 16)
                        }
                    }
                    // Hour rows
                    ForEach(hours, id: \.self) { hour in
                        HStack(spacing: 2) {
                            Text(hour == 12 ? "12" : hour > 12 ? "\(hour-12)P" : "\(hour)A")
                                .font(.system(size: 8))
                                .foregroundColor(Color.slate400)
                                .frame(width: 30, alignment: .trailing)
                            ForEach(0..<7, id: \.self) { day in
                                let count = cellMap["\(day)-\(hour)"] ?? 0
                                let intensity = maxCount > 0 ? Double(count) / Double(maxCount) : 0
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(heatColor(intensity: intensity))
                                    .frame(width: 28, height: 18)
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
    }

    private func heatColor(intensity: Double) -> Color {
        if intensity == 0 { return Color.slate100 }
        return Color.appPrimary.opacity(0.15 + intensity * 0.85)
    }
}
