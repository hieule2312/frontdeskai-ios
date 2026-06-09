import SwiftUI

struct CustomerListView: View {
    @StateObject private var viewModel = CustomersViewModel()
    @EnvironmentObject var authViewModel: AuthViewModel

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            if viewModel.isLoading {
                VStack(spacing: 16) {
                    ProgressView().tint(Color.appPrimary).scaleEffect(1.2)
                    Text("Loading customers…")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Color.slate400)
                }
            } else {
                ScrollView {
                    VStack(spacing: 0) {

                        // ── KPI Cards ──────────────────────────────────────
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                KPICard(
                                    icon: "person.2.fill",
                                    label: "Total",
                                    value: "\(viewModel.kpis.total)",
                                    accent: .badgeSkyBg, accentFg: .badgeSkyText
                                )
                                KPICard(
                                    icon: "person.badge.plus",
                                    label: "New This Month",
                                    value: "\(viewModel.kpis.newThisMonth)",
                                    accent: .badgeEmeraldBg, accentFg: .badgeEmeraldText
                                )
                                KPICard(
                                    icon: "eurosign.circle.fill",
                                    label: "Avg Spend",
                                    value: String(format: "€%.2f", viewModel.kpis.avgSpend),
                                    accent: .badgeVioletBg, accentFg: .badgeVioletText
                                )
                                if let name = viewModel.kpis.topSpenderName {
                                    KPICard(
                                        icon: "crown.fill",
                                        label: "Top Spender",
                                        value: name,
                                        sub: String(format: "€%.2f", viewModel.kpis.topSpenderAmount),
                                        accent: .badgeAmberBg, accentFg: .badgeAmberText
                                    )
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 16)
                        }

                        // ── Filter chips ───────────────────────────────────
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(CustomerFilter.allCases, id: \.self) { filter in
                                    let isActive = viewModel.activeFilter == filter
                                    Button { viewModel.activeFilter = filter } label: {
                                        Text(filter.rawValue)
                                            .font(.system(size: 11, weight: isActive ? .bold : .semibold))
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 7)
                                            .background(isActive ? Color.appPrimary : Color.appCard)
                                            .foregroundColor(isActive ? .white : Color.slate500)
                                            .overlay(
                                                Capsule().stroke(isActive ? Color.clear : Color.appBorder, lineWidth: 1)
                                            )
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                        }

                        // ── Search bar ─────────────────────────────────────
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Color.slate400)
                            TextField("Search by name, phone…", text: $viewModel.searchText)
                                .font(.system(size: 14))
                                .foregroundColor(.appForeground)
                            if !viewModel.searchText.isEmpty {
                                Button { viewModel.searchText = "" } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(Color.slate300)
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(Color.appCard)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.appBorder, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)

                        // ── Customer rows ──────────────────────────────────
                        if viewModel.filtered.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "person.slash")
                                    .font(.system(size: 36))
                                    .foregroundColor(Color.slate200)
                                Text("No customers found")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Color.slate400)
                            }
                            .padding(.top, 40)
                        } else {
                            LazyVStack(spacing: 8) {
                                ForEach(viewModel.filtered) { row in
                                    CustomerRowCard(row: row)
                                        .onTapGesture { viewModel.selectedRow = row }
                                        .padding(.horizontal, 16)
                                }
                            }
                            .padding(.bottom, 24)
                        }
                    }
                }
            }
        }
        .navigationTitle("Customers")
        .navigationBarTitleDisplayMode(.large)
        .onAppear {
            if let salon = authViewModel.selectedSalon, viewModel.rows.isEmpty {
                Task { await viewModel.load(salonId: salon.id) }
            }
        }
        .sheet(item: $viewModel.selectedRow) { row in
            CustomerDetailView(row: row, viewModel: viewModel)
        }
    }
}

// MARK: - KPI Card
struct KPICard: View {
    let icon: String
    let label: String
    let value: String
    var sub: String? = nil
    let accent: Color
    let accentFg: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(label.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Color.slate400)
                    .tracking(0.5)
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(accent)
                        .frame(width: 36, height: 36)
                    Image(systemName: icon)
                        .font(.system(size: 15))
                        .foregroundColor(accentFg)
                }
            }
            Text(value)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(Color.slate900)
                .lineLimit(1)
            if let sub = sub {
                Text(sub)
                    .font(.system(size: 11))
                    .foregroundColor(Color.slate400)
            }
        }
        .padding(18)
        .frame(width: 160)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.03), radius: 8, x: 0, y: 4)
    }
}

// MARK: - Customer Row Card
struct CustomerRowCard: View {
    let row: CustomerRow

    var body: some View {
        HStack(spacing: 12) {
            // Avatar — initials with hash color
            let pair = AvatarColorPalette.pair(for: row.id.uuidString)
            ZStack {
                Circle()
                    .fill(pair.bg)
                    .frame(width: 44, height: 44)
                Text(initials(row.name))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(pair.fg)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(row.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Color.slate900)
                    if row.isBlacklisted {
                        Image(systemName: "slash.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(Color.badgeRoseText)
                    }
                    Spacer()
                    Text(relativeDate(row.lastVisit))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color.slate400)
                }
                HStack(spacing: 8) {
                    Text(row.phoneNumber)
                        .font(.system(size: 12))
                        .foregroundColor(Color.slate400)
                    Spacer()
                    // Churn risk badge
                    HStack(spacing: 3) {
                        Text(row.churnRisk.dot)
                            .font(.system(size: 9))
                        Text(row.churnRisk.rawValue.capitalized)
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(row.churnRisk.bgColor)
                    .foregroundColor(row.churnRisk.fgColor)
                    .clipShape(Capsule())
                }
                HStack(spacing: 12) {
                    Label("\(row.totalVisits) visits", systemImage: "calendar.badge.checkmark")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color.slate500)
                    Label(String(format: "€%.2f", row.totalSpend), systemImage: "eurosign.circle")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color.slate500)
                }
            }
        }
        .padding(14)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 3)
    }

    private func initials(_ name: String) -> String {
        let parts = name.split(separator: " ")
        if parts.count >= 2 {
            return (String(parts[0].prefix(1)) + String(parts[1].prefix(1))).uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }

    private func relativeDate(_ date: Date?) -> String {
        guard let date = date else { return "—" }
        let days = Calendar.current.dateComponents([.day], from: date, to: Date()).day ?? 0
        if days == 0 { return "Today" }
        if days == 1 { return "Yesterday" }
        if days < 7 { return "\(days)d ago" }
        if days < 30 { return "\(days / 7)w ago" }
        if days < 365 { return "\(days / 30)mo ago" }
        return "\(days / 365)y ago"
    }
}

// CustomerRow already conforms to Identifiable (defined in CustomersViewModel.swift)
