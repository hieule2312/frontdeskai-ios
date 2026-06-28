import SwiftUI

struct DashboardView: View {
    @StateObject private var viewModel = DashboardViewModel()
    @EnvironmentObject var authViewModel: AuthViewModel

    @State private var isCreateSheetOpen = false
    @State private var selectedCellEmployeeId: UUID? = nil
    @State private var selectedCellTime: String? = nil

    // 2 pts per minute = 120 pts per hour — matches web PIXELS_PER_MINUTE = 2
    private let pointsPerMinute: CGFloat = 2.0
    private let startHour = 8
    private let endHour = 22

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Web-aligned mobile calendar header ─────────────────────
                CalendarHeaderView(viewModel: viewModel, onAdd: { isCreateSheetOpen = true })
                    .background(Color.appCard)
                    .overlay(
                        Rectangle()
                            .frame(height: 1)
                            .foregroundColor(Color.appBorder),
                        alignment: .bottom
                    )

                if viewModel.isLoading {
                    Spacer()
                    ProgressView()
                        .tint(Color.appPrimary)
                        .scaleEffect(1.2)
                    Spacer()
                } else if let error = viewModel.loadError {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 40))
                            .foregroundColor(.orange)
                        Text(error)
                            .font(.system(size: 14))
                            .foregroundColor(.slate600)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                        Button("Retry") {
                            if let salon = authViewModel.selectedSalon {
                                Task { await viewModel.loadCalendarData(salonId: salon.id) }
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    Spacer()
                } else {
                    if viewModel.viewType == .agenda {
                        AgendaListView(viewModel: viewModel)
                    } else {
                        TeamTimeGridView(
                            viewModel: viewModel,
                            startHour: startHour,
                            endHour: endHour,
                            pointsPerMinute: pointsPerMinute,
                            selectedCellEmployeeId: $selectedCellEmployeeId,
                            selectedCellTime: $selectedCellTime,
                            isCreateSheetOpen: $isCreateSheetOpen
                        )
                    }
                }
            }
        }
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if let salon = authViewModel.selectedSalon {
                viewModel.setSalonId(salon.id)
                Task { await viewModel.loadCalendarData(salonId: salon.id) }
            }
        }
        .sheet(isPresented: $isCreateSheetOpen) {
            AppointmentDetailView(
                viewModel: viewModel,
                isEditing: false,
                defaultDate: viewModel.currentDate,
                defaultStartTime: selectedCellTime,
                defaultEmployeeId: selectedCellEmployeeId
            )
            .onDisappear {
                selectedCellEmployeeId = nil
                selectedCellTime = nil
            }
        }
        .sheet(item: $viewModel.selectedAppointment) { appt in
            AppointmentDetailView(viewModel: viewModel, isEditing: true, appointment: appt)
        }
        .sheet(item: $viewModel.selectedBlockedSlot) { block in
            AppointmentDetailView(viewModel: viewModel, isEditing: true, blockedSlot: block)
        }
    }
}

// MARK: - Web-aligned Calendar Header
// Matches CalendarHeader.tsx mobile layout exactly
struct CalendarHeaderView: View {
    @ObservedObject var viewModel: DashboardViewModel
    let onAdd: () -> Void

    @State private var showDatePicker = false

    private var hasCompleteAll: Bool {
        guard viewModel.viewType == .agenda else { return false }
        let cal = Calendar.current
        return viewModel.appointments.contains {
            cal.isDate($0.startTime, inSameDayAs: viewModel.currentDate) &&
            $0.status == .confirmed
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // ── Row 1: DatePicker + Prev/Next + Add ────────────────────────
            HStack(spacing: 8) {
                // DatePicker button — "9 Jun 2026" style
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showDatePicker.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.appPrimary)
                        Text(formatDisplayDate(viewModel.currentDate))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Color.slate800)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color.slate500)
                            .rotationEffect(.degrees(showDatePicker ? 180 : 0))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color.slate100)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.slate200, lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                // Prev/Next navigation pills
                HStack(spacing: 2) {
                    Button { viewModel.currentDate = Calendar.current.date(byAdding: .day, value: -1, to: viewModel.currentDate)! } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Color.slate600)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    Button { viewModel.currentDate = Calendar.current.date(byAdding: .day, value: 1, to: viewModel.currentDate)! } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Color.slate600)
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                }
                .background(Color.slate100)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.slate200, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 10))

                Spacer()

                // + Add button
                Button(action: onAdd) {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.appPrimary)
                        .frame(width: 40, height: 40)
                        .background(Color.appMuted)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 8)

            // ── Row 2: View toggle + Complete All ─────────────────────────
            HStack(spacing: 10) {
                // Day / 3-Day segmented toggle
                HStack(spacing: 2) {
                    ForEach([CalendarViewType.agenda, CalendarViewType.columns], id: \.self) { type in
                        let isActive = viewModel.viewType == type
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) { viewModel.viewType = type }
                        } label: {
                            Text(type == .agenda ? "Day" : "Team")
                                .font(.system(size: 10, weight: .bold))
                                .textCase(.uppercase)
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
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.slate200, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 10))

                // Complete All — emerald pill, only when applicable
                if hasCompleteAll {
                    Button {
                        Task { _ = await viewModel.completeAllTodayConfirmed() }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 12))
                            Text("Complete All")
                                .font(.system(size: 10, weight: .bold))
                                .textCase(.uppercase)
                                .tracking(0.5)
                        }
                        .foregroundColor(Color.badgeEmeraldText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.badgeEmeraldBg)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: "A7F3D0"), lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
        // ── Calendar Popover (drops below header) ─────────────────────────
        .overlay(alignment: .topLeading) {
            if showDatePicker {
                CalendarPickerPopover(
                    currentDate: $viewModel.currentDate,
                    isPresented: $showDatePicker
                )
                .offset(x: 12, y: 94)
                .zIndex(100)
                .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .topLeading)))
            }
        }
    }

    private func formatDisplayDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "d MMM yyyy"
        return f.string(from: date)
    }
}

// MARK: - Calendar Picker Popover
// Matches DatePicker.tsx exactly
struct CalendarPickerPopover: View {
    @Binding var currentDate: Date
    @Binding var isPresented: Bool

    @State private var viewMonth: Date

    private let calendar = Calendar.current

    init(currentDate: Binding<Date>, isPresented: Binding<Bool>) {
        _currentDate = currentDate
        _isPresented = isPresented
        _viewMonth = State(initialValue: currentDate.wrappedValue)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Month navigation
            HStack {
                Button {
                    viewMonth = calendar.date(byAdding: .month, value: -1, to: viewMonth)!
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Color.slate600)
                        .padding(8)
                        .background(Color.slate100.opacity(0))
                        .contentShape(Rectangle())
                }

                Spacer()
                Text(monthYearString(viewMonth))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color.slate800)
                Spacer()

                Button {
                    viewMonth = calendar.date(byAdding: .month, value: 1, to: viewMonth)!
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Color.slate600)
                        .padding(8)
                        .contentShape(Rectangle())
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 10)
            .padding(.bottom, 6)

            // Day-of-week headers
            let daySymbols = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
            HStack(spacing: 0) {
                ForEach(daySymbols, id: \.self) { sym in
                    Text(sym)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color.slate400)
                        .frame(maxWidth: .infinity)
                        .textCase(.uppercase)
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 4)

            // Days grid
            let days = buildDays()
            let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day = day {
                        let isSelected = calendar.isDate(day, inSameDayAs: currentDate)
                        let isToday = calendar.isDateInToday(day)
                        Button {
                            currentDate = day
                            isPresented = false
                        } label: {
                            Text("\(calendar.component(.day, from: day))")
                                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                                .frame(maxWidth: .infinity)
                                .aspectRatio(1, contentMode: .fit)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(isSelected ? Color.appPrimary : Color.clear)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(isToday && !isSelected ? Color.appPrimary : Color.clear, lineWidth: 1)
                                )
                                .foregroundColor(isSelected ? .white : isToday ? Color.appPrimary : Color.slate700)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Color.clear.aspectRatio(1, contentMode: .fit)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)

            // Today button footer
            Divider().background(Color.appBorder)
            Button {
                currentDate = Date()
                viewMonth = Date()
                isPresented = false
            } label: {
                Text("Today")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.appPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .background(Color.slate50)
        }
        .frame(width: 280)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.12), radius: 20, x: 0, y: 8)
    }

    private func monthYearString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f.string(from: date)
    }

    private func buildDays() -> [Date?] {
        let year = calendar.component(.year, from: viewMonth)
        let month = calendar.component(.month, from: viewMonth)
        let firstDay = calendar.date(from: DateComponents(year: year, month: month, day: 1))!
        let daysInMonth = calendar.range(of: .day, in: .month, for: firstDay)!.count
        // Monday-first weekday offset
        var weekday = calendar.component(.weekday, from: firstDay) - 2
        if weekday < 0 { weekday = 6 }

        var days: [Date?] = Array(repeating: nil, count: weekday)
        for d in 1...daysInMonth {
            days.append(calendar.date(from: DateComponents(year: year, month: month, day: d)))
        }
        return days
    }
}

// MARK: - Agenda Item Model Helper
struct AgendaItem: Identifiable {
    let id: UUID
    let startTime: Date
    let appointment: Appointment?
    let blockedSlot: BlockedSlot?
}

// MARK: - Agenda List View
struct AgendaListView: View {
    @ObservedObject var viewModel: DashboardViewModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                let items = buildAgendaItems()

                if items.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 48))
                            .foregroundColor(Color.appAccent.opacity(0.3))
                        Text("No schedule for this day")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color.appForeground.opacity(0.4))
                    }
                    .padding(.top, 80)
                } else {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        HStack(alignment: .top, spacing: 0) {
                            // Time column
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(formatTime(item.startTime))
                                    .font(.system(size: 14, weight: .black))
                                    .foregroundColor(.appForeground)
                                if let appt = item.appointment {
                                    Text(formatTime(appt.endTime))
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(Color.appForeground.opacity(0.4))
                                } else if let block = item.blockedSlot {
                                    Text(formatTime(block.endTime))
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(Color.appForeground.opacity(0.4))
                                }
                            }
                            .frame(width: 52, alignment: .trailing)
                            .padding(.trailing, 12)

                            // Timeline dot + line
                            VStack(spacing: 0) {
                                Circle()
                                    .fill(statusColor(for: item))
                                    .frame(width: 10, height: 10)
                                    .background(Circle().fill(Color.appCard).frame(width: 14, height: 14))
                                if index < items.count - 1 {
                                    Rectangle()
                                        .fill(Color.appBorder)
                                        .frame(width: 2)
                                        .frame(maxHeight: .infinity)
                                }
                            }
                            .frame(width: 16)

                            // Card
                            Button {
                                if let appt = item.appointment {
                                    viewModel.selectedAppointment = appt
                                } else if let block = item.blockedSlot {
                                    viewModel.selectedBlockedSlot = block
                                }
                            } label: {
                                AgendaCard(item: item)
                            }
                            .buttonStyle(.plain)
                            .padding(.leading, 12)
                            .padding(.bottom, index < items.count - 1 ? 20 : 0)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
        }
    }

    private func buildAgendaItems() -> [AgendaItem] {
        var items: [AgendaItem] = []
        for appt in viewModel.filteredAppointments {
            items.append(AgendaItem(id: appt.id, startTime: appt.startTime, appointment: appt, blockedSlot: nil))
        }
        for block in viewModel.blockedSlots {
            items.append(AgendaItem(id: block.id, startTime: block.startTime, appointment: nil, blockedSlot: block))
        }
        return items.sorted { $0.startTime < $1.startTime }
    }

    private func statusColor(for item: AgendaItem) -> Color {
        if let appt = item.appointment { return appt.status.color }
        return Color.slate600
    }

    private func formatTime(_ date: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: date)
    }
}

// MARK: - Agenda Card (web-aligned)
struct AgendaCard: View {
    let item: AgendaItem

    var body: some View {
        HStack(spacing: 0) {
            // Left accent bar — employee color for appointments, slate for blocks
            Rectangle()
                .fill(accentColor)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 6) {
                if let appt = item.appointment {
                    HStack {
                        Text(appt.customerName ?? "Walk-in")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.appForeground)
                        Spacer()
                        // Status badge
                        Text(appt.status.rawValue.uppercased())
                            .font(.system(size: 8, weight: .black))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(appt.status.bgColor)
                            .foregroundColor(appt.status.color)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }

                    if let services = appt.services, !services.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(services.prefix(3), id: \.self) { svc in
                                Text(svc)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(Color.slate600)
                                    .lineLimit(1)
                            }
                        }
                    }

                    HStack(spacing: 12) {
                        if let phone = appt.customerPhone {
                            HStack(spacing: 4) {
                                Image(systemName: "phone.fill")
                                    .font(.system(size: 9))
                                    .foregroundColor(Color.slate400)
                                Text(phone)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(Color.slate400)
                            }
                        }
                        if let price = appt.totalPrice, price > 0 {
                            Text(String(format: "€%.2f", price))
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(Color.slate700)
                        }
                        if let source = appt.bookingSource {
                            BookingSourceBadge(source: source)
                        }
                    }
                } else if let block = item.blockedSlot {
                    Text("BLOCKED")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(Color.slate600)
                        .textCase(.uppercase)
                        .tracking(0.5)
                    if let reason = block.reason, !reason.isEmpty {
                        Text(reason)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Color.slate500)
                            .italic()
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(cardBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 4, x: 0, y: 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var accentColor: Color {
        if let appt = item.appointment {
            if let empId = appt.employeeId {
                return EmployeeColorPalette.color(for: empId)
            }
            return appt.status.color
        }
        return Color.slate400
    }

    private var cardBg: Color {
        if let appt = item.appointment { return appt.status.bgColor }
        return Color(hex: "F1F5F9").opacity(0.8)
    }

    private var cardBorder: Color {
        if let appt = item.appointment { return appt.status.borderColor }
        return Color.slate300
    }
}

// MARK: - Booking Source Badge
struct BookingSourceBadge: View {
    let source: BookingSource
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: iconName)
                .font(.system(size: 8))
            Text(label)
                .font(.system(size: 8, weight: .bold))
                .textCase(.uppercase)
                .tracking(0.3)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(bgColor)
        .foregroundColor(fgColor)
        .clipShape(Capsule())
    }

    private var iconName: String {
        switch source {
        case .ai: return "cpu.fill"
        case .customerBooking: return "globe"
        case .owner: return "person.fill"
        }
    }
    private var label: String {
        switch source {
        case .ai: return "AI"
        case .customerBooking: return "Online"
        case .owner: return "Owner"
        }
    }
    private var bgColor: Color {
        switch source {
        case .ai: return Color.badgeEmeraldBg
        case .customerBooking: return Color.badgeSkyBg
        case .owner: return Color.appMuted
        }
    }
    private var fgColor: Color {
        switch source {
        case .ai: return Color.badgeEmeraldText
        case .customerBooking: return Color.badgeSkyText
        case .owner: return Color.appPrimary
        }
    }
}

// MARK: - Team Time Grid View
// Column-based view matching web CalendarGrid layout
struct TeamTimeGridView: View {
    @ObservedObject var viewModel: DashboardViewModel
    let startHour: Int
    let endHour: Int
    let pointsPerMinute: CGFloat
    @Binding var selectedCellEmployeeId: UUID?
    @Binding var selectedCellTime: String?
    @Binding var isCreateSheetOpen: Bool

    private var timeSlots: [(hour: Int, minute: Int, totalMinutes: Int)] {
        var slots: [(Int, Int, Int)] = []
        for h in startHour..<endHour {
            slots.append((h, 0, (h - startHour) * 60))
            slots.append((h, 30, (h - startHour) * 60 + 30))
        }
        return slots
    }

    private let timeColumnWidth: CGFloat = 56
    private let minColumnWidth: CGFloat = 110
    private let headerHeight: CGFloat = 60

    var body: some View {
        ScrollView([.horizontal, .vertical], showsIndicators: false) {
            ZStack(alignment: .topLeading) {
                let totalHeight = CGFloat((endHour - startHour) * 60) * pointsPerMinute
                let employees = viewModel.employees
                let columnCount = max(employees.count, 1)
                let gridWidth = timeColumnWidth + CGFloat(columnCount) * minColumnWidth

                // ── Column header row (sticky via ScrollView offset trick) ──
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        // Time gutter placeholder
                        Color.slate50
                            .frame(width: timeColumnWidth)
                            .overlay(Rectangle().frame(width: 1).foregroundColor(Color.slate300), alignment: .trailing)

                        // Employee headers
                        ForEach(employees) { emp in
                            let empColor = EmployeeColorPalette.color(for: emp.id)
                            VStack(spacing: 4) {
                                Text(emp.name)
                                    .font(.system(size: 10, weight: .black))
                                    .textCase(.uppercase)
                                    .tracking(0.3)
                                    .foregroundColor(empColor)
                                    .lineLimit(1)
                                Rectangle()
                                    .fill(empColor)
                                    .frame(width: 24, height: 2)
                                    .clipShape(Capsule())
                            }
                            .frame(width: minColumnWidth, height: headerHeight)
                            .background(empColor.opacity(0.1))
                            .overlay(Rectangle().frame(width: 1).foregroundColor(Color.slate300), alignment: .trailing)
                        }
                    }
                    .background(Color.appCard)
                    .overlay(Rectangle().frame(height: 1).foregroundColor(Color.appBorder), alignment: .bottom)

                    Spacer()
                }
                .frame(width: gridWidth, height: totalHeight + headerHeight)

                // ── Time gutter labels ─────────────────────────────────────
                VStack(spacing: 0) {
                    Color.clear.frame(height: headerHeight)
                    ZStack(alignment: .topTrailing) {
                        Color.slate50
                            .overlay(Rectangle().frame(width: 1).foregroundColor(Color.slate300), alignment: .trailing)
                        ForEach(timeSlots, id: \.totalMinutes) { slot in
                            Group {
                                if slot.minute == 0 {
                                    Text(hourLabel(slot.hour))
                                        .font(.system(size: 11, weight: .black))
                                        .foregroundColor(Color.slate900)
                                } else {
                                    Text("\(slot.hour > 12 ? slot.hour - 12 : slot.hour):30")
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundColor(Color.slate400)
                                }
                            }
                            .padding(.trailing, 6)
                            .offset(y: CGFloat(slot.totalMinutes) * pointsPerMinute - 10)
                        }
                    }
                    .frame(width: timeColumnWidth, height: totalHeight)
                }
                .frame(width: gridWidth, height: totalHeight + headerHeight, alignment: .topLeading)

                // ── Employee columns ───────────────────────────────────────
                HStack(spacing: 0) {
                    Color.clear.frame(width: timeColumnWidth)

                    ForEach(Array(employees.enumerated()), id: \.element.id) { _, emp in
                        let empColor = EmployeeColorPalette.color(for: emp.id)
                        let empAppts = viewModel.appointments.filter { $0.employeeId == emp.id }
                        let empBlocks = viewModel.blockedSlots.filter {
                            $0.employeeId == emp.id || $0.employeeId == nil
                        }

                        ZStack(alignment: .topLeading) {
                            // Column background + grid lines
                            Rectangle()
                                .fill(empColor.opacity(0.05))
                                .overlay(Rectangle().frame(width: 1).foregroundColor(Color.slate300), alignment: .trailing)

                            ForEach(timeSlots, id: \.totalMinutes) { slot in
                                Rectangle()
                                    .fill(Color.clear)
                                    .frame(width: minColumnWidth, height: CGFloat(30) * pointsPerMinute)
                                    .overlay(
                                        Rectangle()
                                            .frame(height: 1)
                                            .foregroundColor(slot.minute == 0 ? Color.appBorder.opacity(0.8) : Color.appBorder.opacity(0.3))
                                            .opacity(slot.minute == 0 ? 0.8 : 0.4),
                                        alignment: .top
                                    )
                                    .offset(y: CGFloat(slot.totalMinutes) * pointsPerMinute)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        let h = slot.hour
                                        let m = slot.minute
                                        selectedCellEmployeeId = emp.id
                                        selectedCellTime = String(format: "%02d:%02d", h, m)
                                        isCreateSheetOpen = true
                                    }
                            }

                            // Blocked slots
                            ForEach(empBlocks) { block in
                                BlockSlotCard(block: block, startHour: startHour, ppm: pointsPerMinute, columnWidth: minColumnWidth)
                                    .onTapGesture { viewModel.selectedBlockedSlot = block }
                            }

                            // Appointments
                            ForEach(empAppts) { appt in
                                AppointmentTimeCard(appt: appt, startHour: startHour, ppm: pointsPerMinute, columnWidth: minColumnWidth)
                                    .onTapGesture { viewModel.selectedAppointment = appt }
                            }
                        }
                        .frame(width: minColumnWidth)
                        .frame(height: totalHeight)
                        .offset(y: headerHeight)
                    }
                }
                .frame(width: gridWidth, height: totalHeight + headerHeight, alignment: .topLeading)
            }
        }
    }

    private func hourLabel(_ hour: Int) -> String {
        if hour == 12 { return "12 PM" }
        return hour > 12 ? "\(hour - 12) PM" : "\(hour) AM"
    }
}

// MARK: - Appointment card in time grid
struct AppointmentTimeCard: View {
    let appt: Appointment
    let startHour: Int
    let ppm: CGFloat
    let columnWidth: CGFloat

    var body: some View {
        let top = minutesFromStart * ppm
        let height = max(durationMinutes * ppm, 40)
        let empColor: Color = appt.employeeId.map { EmployeeColorPalette.color(for: $0) } ?? .appPrimary

        VStack(alignment: .leading, spacing: 2) {
            // Time row
            HStack(spacing: 3) {
                Image(systemName: "clock")
                    .font(.system(size: 7))
                Text(timeRange)
                    .font(.system(size: 9, weight: .bold))
            }
            .foregroundColor(Color.slate500)

            // Customer name
            Text(appt.customerName ?? "Walk-in")
                .font(.system(size: 11, weight: .black))
                .foregroundColor(Color.slate900)
                .lineLimit(1)

            // Services
            if let services = appt.services, !services.isEmpty {
                ForEach(services.prefix(2), id: \.self) { svc in
                    HStack(spacing: 4) {
                        // Category indicator bar — colored 4pt bar matching web
                        Rectangle()
                            .fill(CategoryColorPalette.color(for: svc))
                            .frame(width: 3)
                            .clipShape(Capsule())
                        Text(svc)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(Color.slate600)
                            .lineLimit(1)
                    }
                }
            }

            // Price (only if tall enough)
            if height > 70, let price = appt.totalPrice, price > 0 {
                Spacer(minLength: 0)
                Text(String(format: "€%.2f", price))
                    .font(.system(size: 9, weight: .bold))
                    .textCase(.uppercase)
                    .tracking(0.5)
                    .foregroundColor(Color.slate700)
            }
        }
        .padding(height < 50 ? 6 : 8)
        .frame(width: columnWidth - 4, height: height, alignment: .topLeading)
        .background(appt.status.bgColor)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(appt.status == .confirmed ? empColor.opacity(0.5) : appt.status.borderColor, lineWidth: appt.status == .pending ? 1 : 1)
        )
        .overlay(
            // Left accent bar matching web
            HStack {
                Rectangle()
                    .fill(empColor)
                    .frame(width: 3)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                Spacer()
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .shadow(color: Color.black.opacity(0.05), radius: 3, x: 0, y: 2)
        .offset(x: 2, y: top)
    }

    private var minutesFromStart: CGFloat {
        let cal = Calendar.current
        let h = cal.component(.hour, from: appt.startTime)
        let m = cal.component(.minute, from: appt.startTime)
        return CGFloat((h - startHour) * 60 + m)
    }

    private var durationMinutes: CGFloat {
        appt.endTime.timeIntervalSince(appt.startTime) / 60
    }

    private var timeRange: String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"
        return "\(f.string(from: appt.startTime))–\(f.string(from: appt.endTime))"
    }
}

// MARK: - Blocked Slot card in time grid
struct BlockSlotCard: View {
    let block: BlockedSlot
    let startHour: Int
    let ppm: CGFloat
    let columnWidth: CGFloat

    var body: some View {
        let top = minutesFromStart * ppm
        let height = max(durationMinutes * ppm, 40)

        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 3) {
                Image(systemName: "clock")
                    .font(.system(size: 7))
                Text(timeRange)
                    .font(.system(size: 9, weight: .bold))
            }
            .foregroundColor(Color.slate500)

            Text("BLOCKED")
                .font(.system(size: 11, weight: .black))
                .foregroundColor(Color.slate600)
                .tracking(0.5)

            if let reason = block.reason, !reason.isEmpty {
                Text(reason)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(Color.slate500)
                    .italic()
                    .lineLimit(2)
            }
        }
        .padding(6)
        .frame(width: columnWidth - 4, height: height, alignment: .topLeading)
        .background(
            ZStack {
                Color(hex: "F1F5F9").opacity(0.8)
                // Diagonal stripe pattern matching web
                Canvas { ctx, size in
                    var path = Path()
                    let step: CGFloat = 12
                    var x: CGFloat = -size.height
                    while x < size.width + size.height {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                        x += step
                    }
                    ctx.stroke(path, with: .color(Color.slate300.opacity(0.35)), lineWidth: 1.5)
                }
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.slate300, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 3, x: 0, y: 2)
        .offset(x: 2, y: top)
    }

    private var minutesFromStart: CGFloat {
        let cal = Calendar.current
        let h = cal.component(.hour, from: block.startTime)
        let m = cal.component(.minute, from: block.startTime)
        return CGFloat((h - startHour) * 60 + m)
    }

    private var durationMinutes: CGFloat {
        block.endTime.timeIntervalSince(block.startTime) / 60
    }

    private var timeRange: String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"
        return "\(f.string(from: block.startTime))–\(f.string(from: block.endTime))"
    }
}
