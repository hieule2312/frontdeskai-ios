import SwiftUI

struct DashboardView: View {
    @StateObject private var viewModel = DashboardViewModel()
    @EnvironmentObject var authViewModel: AuthViewModel
    
    @State private var isCreateSheetOpen = false
    @State private var selectedCellEmployeeId: UUID? = nil
    @State private var selectedCellTime: String? = nil
    
    // Scale factor for time heights: 2 points per minute = 120 points per hour
    private let pointsPerMinute: CGFloat = 2.0
    private let startHour = 8
    private let endHour = 22
    
    var body: some View {
        ZStack {
            // Snow White background with a hint of rose (from globals.css)
            Color(hex: "FFFAFA")
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Sleek, Minimalist Date Selector Header
                DateSelectorHeader(currentDate: $viewModel.currentDate)
                    .background(Color.white)
                    .shadow(color: Color.black.opacity(0.015), radius: 5, x: 0, y: 3)
                
                if viewModel.isLoading {
                    Spacer()
                    ProgressView()
                        .tint(Color(hex: "936674"))
                        .scaleEffect(1.2)
                    Spacer()
                } else {
                    if viewModel.viewType == .agenda {
                        // Chronological Modern Timeline List View
                        AgendaListView(viewModel: viewModel)
                    } else {
                        // Sticky Header side-by-side staff columns grid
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
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    Task {
                        _ = await viewModel.completeAllTodayConfirmed()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle")
                        Text("Complete All")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundColor(Color(hex: "936674"))
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: 14) {
                    // View Toggle Button (Agenda vs Columns)
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            viewModel.viewType = (viewModel.viewType == .agenda) ? .columns : .agenda
                        }
                    } label: {
                        Image(systemName: viewModel.viewType == .agenda ? "calendar.day.timeline.left" : "list.bullet.rectangle.portrait")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(Color(hex: "936674"))
                    }
                    
                    // Add Event Button
                    Button {
                        isCreateSheetOpen = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(Color(hex: "936674"))
                    }
                }
            }
        }
        .onAppear {
            if let salon = authViewModel.selectedSalon {
                viewModel.setSalonId(salon.id)
                Task {
                    await viewModel.loadCalendarData(salonId: salon.id)
                }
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

// MARK: - Date Selector Header
struct DateSelectorHeader: View {
    @Binding var currentDate: Date
    private let calendar = Calendar.current
    
    var body: some View {
        VStack(spacing: 8) {
            // Month & Year controls
            HStack {
                Button {
                    adjustDate(by: -7) // Go back 1 week
                } label: {
                    Image(systemName: "chevron.left.double")
                        .foregroundColor(Color(hex: "936674").opacity(0.6))
                        .font(.system(size: 14, weight: .bold))
                }
                
                Button {
                    adjustDate(by: -1) // Go back 1 day
                } label: {
                    Image(systemName: "chevron.left")
                        .foregroundColor(Color(hex: "936674"))
                        .font(.system(size: 16, weight: .bold))
                        .padding(.horizontal, 8)
                }
                
                Spacer()
                
                // Tap month name to jump to today
                Button {
                    currentDate = Date()
                } label: {
                    Text(formatMonthYear(currentDate))
                        .font(.system(size: 16, weight: .black))
                        .foregroundColor(Color(hex: "2D1B24"))
                }
                
                Spacer()
                
                Button {
                    adjustDate(by: 1) // Go forward 1 day
                } label: {
                    Image(systemName: "chevron.right")
                        .foregroundColor(Color(hex: "936674"))
                        .font(.system(size: 16, weight: .bold))
                        .padding(.horizontal, 8)
                }
                
                Button {
                    adjustDate(by: 7) // Go forward 1 week
                } label: {
                    Image(systemName: "chevron.right.double")
                        .foregroundColor(Color(hex: "936674").opacity(0.6))
                        .font(.system(size: 14, weight: .bold))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            
            // Horizontal sliding week calendar (minimum clutter, sleek indicator)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(-3...3, id: \.self) { offset in
                        let day = calendar.date(byAdding: .day, value: offset, to: currentDate)!
                        let isSelected = calendar.isDate(day, inSameDayAs: currentDate)
                        let isToday = calendar.isDateInToday(day)
                        
                        Button {
                            currentDate = day
                        } label: {
                            VStack(spacing: 4) {
                                Text(formatWeekday(day))
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(isSelected ? Color(hex: "936674") : Color(hex: "2D1B24").opacity(0.4))
                                
                                Text("\(calendar.component(.day, from: day))")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(isSelected ? .white : Color(hex: "2D1B24"))
                                    .frame(width: 32, height: 32)
                                    .background(isSelected ? Color(hex: "936674") : Color.clear)
                                    .clipShape(Circle())
                                    .overlay(
                                        Circle()
                                            .stroke(Color(hex: "936674"), lineWidth: isToday && !isSelected ? 1.5 : 0)
                                    )
                            }
                            .padding(.vertical, 6)
                            .padding(.horizontal, 6)
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 10)
        }
    }
    
    private func adjustDate(by days: Int) {
        if let newDate = calendar.date(byAdding: .day, value: days, to: currentDate) {
            currentDate = newDate
        }
    }
    
    private func formatMonthYear(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: date)
    }
    
    private func formatWeekday(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date).uppercased()
    }
}

// MARK: - Agenda Item Model Helper
struct AgendaItem: Identifiable {
    let id: UUID
    let startTime: Date
    let appointment: Appointment?
    let blockedSlot: BlockedSlot?
}

// MARK: - Modern Chronological Timeline List View
struct AgendaListView: View {
    @ObservedObject var viewModel: DashboardViewModel
    
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                let agendaItems = getAgendaItems()
                
                if agendaItems.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 48))
                            .foregroundColor(Color(hex: "D4A5B2").opacity(0.3))
                        Text("No schedule for this day")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color(hex: "2D1B24").opacity(0.4))
                    }
                    .padding(.top, 80)
                } else {
                    ForEach(Array(agendaItems.enumerated()), id: \.element.id) { index, item in
                        HStack(alignment: .top, spacing: 0) {
                            // Timeline clock left-side labels
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(formatTime(item.startTime))
                                    .font(.system(size: 14, weight: .black))
                                    .foregroundColor(Color(hex: "2D1B24"))
                                
                                if let appt = item.appointment {
                                    Text(formatTime(appt.endTime))
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(Color(hex: "2D1B24").opacity(0.4))
                                } else if let block = item.blockedSlot {
                                    Text(formatTime(block.endTime))
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(Color(hex: "2D1B24").opacity(0.4))
                                }
                            }
                            .frame(width: 52, alignment: .trailing)
                            .padding(.trailing, 12)
                            
                            // Vertical Timeline line with node bullet dot
                            VStack(spacing: 0) {
                                Circle()
                                    .fill(statusColor(for: item))
                                    .frame(width: 10, height: 10)
                                    .background(Circle().fill(Color.white).frame(width: 14, height: 14))
                                
                                // Clean line separator connecting node bullets
                                if index < agendaItems.count - 1 {
                                    Rectangle()
                                        .fill(Color(hex: "F2E9EB"))
                                        .frame(width: 2)
                                        .frame(maxHeight: .infinity)
                                }
                            }
                            .frame(width: 16)
                            
                            // Elegant pastel card content
                            Button {
                                if let appt = item.appointment {
                                    viewModel.selectedAppointment = appt
                                } else if let block = item.blockedSlot {
                                    viewModel.selectedBlockedSlot = block
                                }
                            } label: {
                                ModernAgendaCard(item: item, statusColor: statusColor(for: item))
                            }
                            .buttonStyle(PlainButtonStyle())
                            .padding(.leading, 12)
                            .padding(.bottom, index < agendaItems.count - 1 ? 20 : 0)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
        }
    }
    
    private func getAgendaItems() -> [AgendaItem] {
        var items: [AgendaItem] = []
        for appt in viewModel.filteredAppointments {
            items.append(AgendaItem(id: appt.id, startTime: appt.startTime, appointment: appt, blockedSlot: nil))
        }
        for block in viewModel.blockedSlots {
            items.append(AgendaItem(id: block.id, startTime: block.startTime, appointment: nil, blockedSlot: block))
        }
        return items.sorted(by: { $0.startTime < $1.startTime })
    }
    
    private func statusColor(for item: AgendaItem) -> Color {
        if let appt = item.appointment {
            switch appt.status {
            case .pending: return Color.orange
            case .confirmed: return Color(hex: "936674") // Brand rosewood primary
            case .completed: return Color.blue
            case .cancelled: return Color.gray
            case .noShow: return Color.red
            }
        }
        return Color(hex: "475569") // Blocked slot slate
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - Modern Agenda Card View (Google Calendar Style)
struct ModernAgendaCard: View {
    let item: AgendaItem
    let statusColor: Color
    
    var body: some View {
        HStack(spacing: 0) {
            // Solid leading accent indicator bar
            Rectangle()
                .fill(statusColor)
                .frame(width: 4)
            
            VStack(alignment: .leading, spacing: 6) {
                if let appt = item.appointment {
                    HStack {
                        Text(appt.customerName ?? "Walk-in")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color(hex: "2D1B24"))
                        Spacer()
                        
                        Text(appt.status.rawValue.uppercased())
                            .font(.system(size: 8, weight: .black))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(statusColor.opacity(0.12))
                            .foregroundColor(statusColor)
                            .cornerRadius(4)
                    }
                    
                    HStack {
                        Text(appt.services?.joined(separator: ", ") ?? "No service")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Color(hex: "2D1B24").opacity(0.6))
                            .lineLimit(1)
                        Spacer()
                        
                        if let price = appt.totalPrice {
                            Text("€\(String(format: "%.2f", price))")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Color(hex: "936674"))
                        }
                    }
                } else if let block = item.blockedSlot {
                    HStack {
                        Text("Blocked Time")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color(hex: "2D1B24").opacity(0.7))
                        Spacer()
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(Color(hex: "2D1B24").opacity(0.3))
                            .font(.system(size: 13))
                    }
                    
                    Text(block.reason ?? "Blocked")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Color(hex: "2D1B24").opacity(0.5))
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
        }
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(cardBackgroundColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color(hex: "F2E9EB"), lineWidth: 1)
        )
    }
    
    private var cardBackgroundColor: Color {
        if let appt = item.appointment {
            switch appt.status {
            case .pending: return Color.orange.opacity(0.06)
            case .confirmed: return Color(hex: "936674").opacity(0.06)
            case .completed: return Color.blue.opacity(0.06)
            case .cancelled: return Color.gray.opacity(0.06)
            case .noShow: return Color.red.opacity(0.06)
            }
        }
        return Color(hex: "475569").opacity(0.05)
    }
}

// MARK: - Sticky Header side-by-side staff columns grid
struct TeamTimeGridView: View {
    @ObservedObject var viewModel: DashboardViewModel
    let startHour: Int
    let endHour: Int
    let pointsPerMinute: CGFloat
    
    @Binding var selectedCellEmployeeId: UUID?
    @Binding var selectedCellTime: String?
    @Binding var isCreateSheetOpen: Bool
    
    var body: some View {
        let hourHeight = 60.0 * pointsPerMinute
        let gridHeight = CGFloat(endHour - startHour + 1) * hourHeight
        let columnWidth: CGFloat = 130.0
        let sidebarWidth: CGFloat = 52.0
        let columnsTotalWidth = CGFloat(viewModel.employees.count) * columnWidth
        
        // Pinned Header & Horizontal/Vertical scroll synchronization layout
        ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                // STICKY COLUMN HEADERS (aligned with scrollable columns body)
                HStack(spacing: 0) {
                    // Top-Left corner empty spacer
                    Color.clear.frame(width: sidebarWidth, height: 44)
                    
                    ForEach(viewModel.employees) { employee in
                        let empColor = getEmployeeColor(for: employee.id)
                        VStack(spacing: 4) {
                            Text(employee.name)
                                .font(.system(size: 13, weight: .black))
                                .foregroundColor(empColor)
                                .lineLimit(1)
                            
                            // Bottom color accent bar indicator instead of heavy headers backgrounds
                            RoundedRectangle(cornerRadius: 2)
                                .fill(empColor)
                                .frame(width: 24, height: 2.5)
                        }
                        .frame(width: columnWidth, height: 44)
                        .background(Color.white)
                        .border(Color(hex: "F2E9EB"), width: 0.5)
                    }
                }
                .shadow(color: Color.black.opacity(0.015), radius: 3, x: 0, y: 2)
                .zIndex(10)
                
                // VERTICALLY SCROLLABLE TIMELINE BODY
                ScrollView(.vertical, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 0) {
                        // 1. Time Label Column (Sidebar)
                        VStack(spacing: 0) {
                            ForEach(startHour...endHour, id: \.self) { hour in
                                Text(String(format: "%02d:00", hour))
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(Color(hex: "2D1B24").opacity(0.4))
                                    .frame(width: sidebarWidth - 6, height: hourHeight, alignment: .topTrailing)
                                    .padding(.trailing, 6)
                            }
                        }
                        .frame(width: sidebarWidth)
                        .padding(.top, 4) // offset for starting grid alignment
                        
                        // 2. Multi-Employee Column Grid area
                        ZStack(alignment: .topLeading) {
                            // Faint Horizontal dividing lines (Google Calendar Style)
                            VStack(spacing: 0) {
                                ForEach(startHour...endHour, id: \.self) { _ in
                                    Divider()
                                        .background(Color(hex: "F2E9EB"))
                                        .frame(height: hourHeight, alignment: .top)
                                }
                            }
                            .frame(width: columnsTotalWidth, height: gridHeight)
                            
                            // Vertical column dividers
                            HStack(spacing: 0) {
                                ForEach(0..<viewModel.employees.count, id: \.self) { _ in
                                    Spacer(minLength: 0)
                                    Rectangle()
                                        .fill(Color(hex: "F2E9EB"))
                                        .frame(width: 1)
                                        .frame(maxHeight: .infinity)
                                }
                            }
                            .frame(width: columnsTotalWidth, height: gridHeight)
                            
                            // Interactive empty slot click cells
                            HStack(spacing: 0) {
                                ForEach(viewModel.employees) { employee in
                                    VStack(spacing: 0) {
                                        ForEach(startHour...endHour, id: \.self) { hour in
                                            // Split into 30 minute cells
                                            Color.clear
                                                .frame(width: columnWidth, height: hourHeight / 2)
                                                .contentShape(Rectangle())
                                                .onTapGesture {
                                                    selectedCellEmployeeId = employee.id
                                                    selectedCellTime = String(format: "%02d:00", hour)
                                                    isCreateSheetOpen = true
                                                }
                                            Color.clear
                                                .frame(width: columnWidth, height: hourHeight / 2)
                                                .contentShape(Rectangle())
                                                .onTapGesture {
                                                    selectedCellEmployeeId = employee.id
                                                    selectedCellTime = String(format: "%02d:30", hour)
                                                    isCreateSheetOpen = true
                                                }
                                        }
                                    }
                                }
                            }
                            
                            // Render overlapping appointments for each staff column
                            HStack(spacing: 0) {
                                ForEach(viewModel.employees) { employee in
                                    let positionedAppts = layoutAppointments(viewModel.appointments.filter { $0.employeeId == employee.id })
                                    
                                    ZStack(alignment: .topLeading) {
                                        ForEach(positionedAppts) { item in
                                            AppointmentCell(
                                                appt: item.appointment,
                                                column: item.column,
                                                totalColumns: item.totalColumns,
                                                topOffset: calculateTopOffset(for: item.appointment.startTime),
                                                height: calculateHeight(from: item.appointment.startTime, to: item.appointment.endTime),
                                                colWidth: columnWidth
                                            )
                                            .onTapGesture {
                                                viewModel.selectedAppointment = item.appointment
                                            }
                                        }
                                    }
                                    .frame(width: columnWidth, height: gridHeight)
                                }
                            }
                            
                            // Render Blocked Slots overlays
                            HStack(spacing: 0) {
                                ForEach(viewModel.employees) { employee in
                                    let dayBlocks = viewModel.blockedSlots.filter { $0.employeeId == employee.id || $0.employeeId == nil }
                                    
                                    ZStack(alignment: .topLeading) {
                                        ForEach(dayBlocks) { block in
                                            BlockedSlotCell(
                                                block: block,
                                                topOffset: calculateTopOffset(for: block.startTime),
                                                height: calculateHeight(from: block.startTime, to: block.endTime),
                                                colWidth: columnWidth
                                            )
                                            .onTapGesture {
                                                viewModel.selectedBlockedSlot = block
                                            }
                                        }
                                    }
                                    .frame(width: columnWidth, height: gridHeight)
                                }
                            }
                            
                            // RED CURRENT TIME INDICATOR LINE
                            CurrentTimeLine(pointsPerMinute: pointsPerMinute, startHour: startHour)
                                .frame(width: columnsTotalWidth)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Layout Math Helpers
    
    private func calculateTopOffset(for startTime: Date) -> CGFloat {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: startTime)
        let minute = calendar.component(.minute, from: startTime)
        
        let startMinutesFrom8AM = (hour - startHour) * 60 + minute
        return CGFloat(startMinutesFrom8AM) * pointsPerMinute
    }
    
    private func calculateHeight(from startTime: Date, to endTime: Date) -> CGFloat {
        let durationMinutes = endTime.timeIntervalSince(startTime) / 60.0
        return max(CGFloat(durationMinutes) * pointsPerMinute, 36.0)
    }
    
    private struct PositionedAppointment: Identifiable {
        let id: UUID
        let appointment: Appointment
        var column: Int
        var totalColumns: Int
    }
    
    private func layoutAppointments(_ appts: [Appointment]) -> [PositionedAppointment] {
        if appts.isEmpty { return [] }
        let sorted = appts.sorted(by: { $0.startTime < $1.startTime })
        
        var clusters: [[Appointment]] = []
        var currentCluster: [Appointment] = []
        var clusterEnd = Date.distantPast
        
        for appt in sorted {
            if appt.startTime < clusterEnd {
                currentCluster.append(appt)
                if appt.endTime > clusterEnd {
                    clusterEnd = appt.endTime
                }
            } else {
                if !currentCluster.isEmpty {
                    clusters.append(currentCluster)
                }
                currentCluster = [appt]
                clusterEnd = appt.endTime
            }
        }
        if !currentCluster.isEmpty {
            clusters.append(currentCluster)
        }
        
        var positioned: [PositionedAppointment] = []
        for cluster in clusters {
            var columns: [[Appointment]] = []
            for appt in cluster {
                var colIndex = columns.firstIndex { col in
                    let last = col.last!
                    return appt.startTime >= last.endTime
                }
                if let index = colIndex {
                    columns[index].append(appt)
                    positioned.append(PositionedAppointment(id: appt.id, appointment: appt, column: index, totalColumns: 0))
                } else {
                    let newIndex = columns.count
                    columns.append([appt])
                    positioned.append(PositionedAppointment(id: appt.id, appointment: appt, column: newIndex, totalColumns: 0))
                }
            }
            for i in 0..<positioned.count {
                if cluster.contains(where: { $0.id == positioned[i].id }) {
                    positioned[i].totalColumns = columns.count
                }
            }
        }
        return positioned
    }
}

// MARK: - Red Current Time Line Indicator
struct CurrentTimeLine: View {
    let pointsPerMinute: CGFloat
    let startHour: Int
    
    @State private var currentOffset: CGFloat = -100
    private let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()
    
    var body: some View {
        HStack(spacing: 0) {
            // Small red circle node
            Circle()
                .fill(Color.red)
                .frame(width: 6, height: 6)
                .offset(x: -3)
            
            // Faint red line
            Rectangle()
                .fill(Color.red)
                .frame(height: 1.5)
        }
        .opacity(currentOffset < 0 ? 0 : 1)
        .offset(y: currentOffset)
        .onAppear {
            updateOffset()
        }
        .onReceive(timer) { _ in
            updateOffset()
        }
    }
    
    private func updateOffset() {
        let calendar = Calendar.current
        let now = Date()
        let hour = calendar.component(.hour, from: now)
        let minute = calendar.component(.minute, from: now)
        
        if hour >= startHour && hour < 22 {
            let minutesFrom8AM = (hour - startHour) * 60 + minute
            currentOffset = CGFloat(minutesFrom8AM) * pointsPerMinute
        } else {
            currentOffset = -100
        }
    }
}

// MARK: - Refined Modern Grid Appointment Cell
struct AppointmentCell: View {
    let appt: Appointment
    let column: Int
    let totalColumns: Int
    let topOffset: CGFloat
    let height: CGFloat
    let colWidth: CGFloat
    
    var body: some View {
        let subWidth = colWidth / CGFloat(totalColumns)
        let leftOffset = CGFloat(column) * subWidth
        let statusCol = statusColor
        
        HStack(spacing: 0) {
            // Vertical solid colored bar on the leading edge
            Rectangle()
                .fill(statusCol)
                .frame(width: 3)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(appt.customerName ?? "Walk-in")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Color(hex: "2D1B24"))
                    .lineLimit(1)
                
                Text(appt.services?.joined(separator: ", ") ?? "No service")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(Color(hex: "2D1B24").opacity(0.5))
                    .lineLimit(height < 50 ? 1 : 2)
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            
            Spacer(minLength: 0)
        }
        .frame(width: subWidth - 4, height: height - 4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(cardBackgroundColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color(hex: "F2E9EB"), lineWidth: 1)
        )
        .offset(x: leftOffset + 2, y: topOffset + 2)
    }
    
    private var cardBackgroundColor: Color {
        switch appt.status {
        case .pending: return Color.orange.opacity(0.08)
        case .confirmed: return Color(hex: "936674").opacity(0.08) // Rosewood soft tint
        case .completed: return Color.blue.opacity(0.08)
        case .cancelled: return Color.gray.opacity(0.08)
        case .noShow: return Color.red.opacity(0.08)
        }
    }
    
    private var statusColor: Color {
        switch appt.status {
        case .pending: return Color.orange
        case .confirmed: return Color(hex: "936674")
        case .completed: return Color.blue
        case .cancelled: return Color.gray
        case .noShow: return Color.red
        }
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - Refined Blocked Slot Grid Cell
struct BlockedSlotCell: View {
    let block: BlockedSlot
    let topOffset: CGFloat
    let height: CGFloat
    let colWidth: CGFloat
    
    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(Color(hex: "475569"))
                .frame(width: 3)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("BLOCKED")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(Color(hex: "2D1B24").opacity(0.4))
                
                Text(block.reason ?? "Blocked")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(Color(hex: "2D1B24").opacity(0.5))
                    .lineLimit(1)
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            
            Spacer(minLength: 0)
        }
        .frame(width: colWidth - 4, height: height - 4)
        .background(
            ZStack {
                Color(hex: "F2E9EB").opacity(0.6)
                Canvas { context, size in
                    let step: CGFloat = 16
                    for offset in stride(from: CGFloat(-size.height), to: size.width, by: step) {
                        var path = Path()
                        path.move(to: CGPoint(x: offset, y: 0))
                        path.addLine(to: CGPoint(x: offset + size.height, y: size.height))
                        context.stroke(path, with: .color(Color(hex: "936674").opacity(0.06)), lineWidth: 1.2)
                    }
                }
            }
        )
        .cornerRadius(6)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color(hex: "936674").opacity(0.12), lineWidth: 1)
        )
        .offset(x: 2, y: topOffset + 2)
    }
}

// Dynamic Employee Hash color loader
func getEmployeeColor(for id: UUID) -> Color {
    let colors = [
        "936674", "C47B6E", "C9954A", "7A9E87", "9B7EA6",
        "6A9DA0", "B89B72", "7A8FB5", "A07055", "D4A5B2"
    ]
    let index = abs(id.hashValue) % colors.count
    return Color(hex: colors[index])
}
