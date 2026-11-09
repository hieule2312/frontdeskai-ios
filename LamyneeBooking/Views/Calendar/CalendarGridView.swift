import SwiftUI

struct CalendarGridView: View {
    @ObservedObject var viewModel: DashboardViewModel
    let onCreate: (Date, UUID, String) -> Void
    @EnvironmentObject private var auth: AuthViewModel
    @EnvironmentObject private var navigation: AppNavigation
    @State private var successCount = 0
    @Environment(\.openURL) private var openURL
    @State private var scrollOffset = CGPoint.zero
    @State private var pendingCancellation: Appointment?
    @State private var actionInProgress = false
    private let gutter: CGFloat = 48
    private let header: CGFloat = 64
    private let height: CGFloat = 1680

    private var columns: [CalendarColumn] {
        CalendarLayout.columns(days: viewModel.daysInView, employees: viewModel.employees)
    }

    var body: some View {
        GeometryReader { geometry in
            let width = columns.count > 3 ? CGFloat(120) : max(80, (geometry.size.width - gutter) / CGFloat(max(1, columns.count)))
            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    HStack(spacing: 0) {
                        Color.clear.frame(width: gutter)
                        ForEach(columns) { column in
                            columnBody(column, width: width)
                        }
                    }
                    .padding(.top, header)
                    timeGutter
                        .offset(x: max(0, scrollOffset.x), y: header)
                        .zIndex(2)
                    columnHeaders(width: width)
                        .offset(y: max(0, scrollOffset.y))
                        .zIndex(3)
                    Color.slate50.frame(width: gutter, height: header)
                        .offset(x: max(0, scrollOffset.x), y: max(0, scrollOffset.y))
                        .zIndex(4)
                }
                .frame(width: gutter + width * CGFloat(columns.count), height: height + header, alignment: .topLeading)
            }
            .onScrollGeometryChange(for: CGPoint.self) { $0.contentOffset } action: { _, offset in scrollOffset = offset }
            .simultaneousGesture(DragGesture(minimumDistance: 45).onEnded { value in
                guard columns.count <= 3, abs(value.translation.width) > abs(value.translation.height) * 2 else { return }
                viewModel.currentDate = Calendar.current.date(byAdding: .day, value: value.translation.width < 0 ? 1 : -1, to: viewModel.currentDate) ?? viewModel.currentDate
            })
        }
        .confirmationDialog("Cancel this appointment?", isPresented: Binding(get: { pendingCancellation != nil }, set: { if !$0 { pendingCancellation = nil } }), titleVisibility: .visible) {
            if let appointment = pendingCancellation {
                Button("Cancel appointment", role: .destructive) { setStatus(appointment, .cancelled) }
            }
        }
        .sensoryFeedback(.selection, trigger: viewModel.currentDate)
    }

    private var timeGutter: some View {
        ZStack(alignment: .topTrailing) {
            Color.slate50
            ForEach(0..<28) { slot in
                Text(timeLabel(slot))
                    .font(.system(size: slot.isMultiple(of: 2) ? 10 : 8, weight: .bold))
                    .foregroundStyle(slot.isMultiple(of: 2) ? Color.slate900 : .slate400)
                    .padding(.trailing, 6)
                    .offset(y: CGFloat(slot * 60) + 2)
            }
        }
        .frame(width: gutter, height: height)
        .overlay(alignment: .trailing) { Rectangle().fill(Color.slate400).frame(width: 0.5) }
    }

    private func columnHeaders(width: CGFloat) -> some View {
        HStack(spacing: 0) {
            Color.slate50.frame(width: gutter)
            ForEach(viewModel.daysInView, id: \.self) { day in
                let dayColumns = columns.filter { Calendar.current.isDate($0.day, inSameDayAs: day) }
                VStack(spacing: 0) {
                    HStack(spacing: 6) {
                        Text(day, format: .dateTime.weekday(.abbreviated)).textCase(.uppercase)
                        Text(day, format: .dateTime.day())
                    }
                    .font(.caption2.bold())
                    .foregroundStyle(Calendar.current.isDateInToday(day) ? Color.appPrimary : .slate500)
                    .frame(height: 26)
                    .frame(maxWidth: .infinity)
                    .background(Calendar.current.isDateInToday(day) ? Color.appMuted : .white)
                    HStack(spacing: 0) {
                        ForEach(dayColumns) { column in
                            let color = column.employee.map { EmployeeColorPalette.color(for: $0.id) } ?? .slate400
                            VStack(spacing: 3) {
                                Text(column.employee?.name ?? "—").font(.system(size: 10, weight: .black)).textCase(.uppercase).lineLimit(1)
                                Capsule().frame(width: 16, height: 2)
                            }
                            .foregroundStyle(color)
                            .frame(width: width, height: 38)
                            .background(color.opacity(0.1))
                            .overlay(alignment: .trailing) { Rectangle().fill(Color.slate400).frame(width: 0.5) }
                        }
                    }
                }
                .frame(width: width * CGFloat(dayColumns.count))
            }
        }
        .frame(height: header)
        .background(.white)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.appBorder).frame(height: 1) }
    }

    private func columnBody(_ column: CalendarColumn, width: CGFloat) -> some View {
        let appointments = viewModel.appointments.filter { $0.employeeId == column.employee?.id && Calendar.current.isDate($0.startTime, inSameDayAs: column.day) }
        let blocks = viewModel.blockedSlots.filter { ($0.employeeId == nil || $0.employeeId == column.employee?.id) && Calendar.current.isDate($0.startTime, inSameDayAs: column.day) }
        let ranges = CalendarLayout.closedRanges(column.employee?.specialHours, day: column.day) + CalendarLayout.closedRanges(viewModel.salon?.specialHours, day: column.day)
        return ZStack(alignment: .topLeading) {
            (column.employee.map { EmployeeColorPalette.color(for: $0.id).opacity(0.1) } ?? Color.slate50)
            if column.isExceptionDay { Color.slate100; StripedBackground(opacity: 0.35) }
            ForEach(0..<28) { slot in
                Rectangle().fill(.clear)
                    .frame(width: width, height: 60)
                    .overlay(alignment: .top) {
                        Line().stroke(Color.appBorder.opacity(slot.isMultiple(of: 2) ? 0.4 : 0.1), style: StrokeStyle(lineWidth: 1, dash: slot.isMultiple(of: 2) ? [] : [3, 3]))
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        let minute = 480 + slot * 30
                        guard let employee = column.employee, !column.isExceptionDay, !ranges.contains(where: { $0.start <= minute && minute < $0.end }) else { return }
                        onCreate(column.day, employee.id, String(format: "%02d:%02d", minute / 60, minute % 60))
                    }
                    .offset(y: CGFloat(slot * 60))
            }
            ForEach(Array(ranges.enumerated()), id: \.offset) { _, range in
                let start = max(480, range.start)
                let end = min(1320, range.end)
                if end > start {
                    ZStack(alignment: .topLeading) {
                        Color.slate100.opacity(0.6)
                        StripedBackground()
                        Text("Time unavailable").font(.caption2.bold()).foregroundStyle(Color.slate500).padding(6)
                    }
                    .frame(width: width, height: CGFloat(end - start) * 2)
                    .offset(y: CGFloat(start - 480) * 2)
                    .allowsHitTesting(false)
                }
            }
            ForEach(blocks) { block in
                BlockSlotCard(block: block, startHour: 8, ppm: 2, columnWidth: width)
                    .onTapGesture { viewModel.selectedBlockedSlot = block }
            }
            ForEach(CalendarLayout.layout(appointments)) { placement in
                let appointment = placement.appointment
                AppointmentTimeCard(appt: appointment, startHour: 8, ppm: 2, columnWidth: width / CGFloat(placement.totalColumns), unavailable: column.isExceptionDay || !ranges.isEmpty || blocks.contains(where: { $0.startTime < appointment.endTime && appointment.startTime < $0.endTime }))
                    .offset(x: CGFloat(placement.column) * width / CGFloat(placement.totalColumns))
                    .onTapGesture { viewModel.selectedAppointment = appointment }
                    .contextMenu {
                        Button("Details", systemImage: "info.circle") { viewModel.selectedAppointment = appointment }
                        if auth.isOwnerOrAdmin {
                            Button("Complete", systemImage: "checkmark.circle") { setStatus(appointment, .completed) }
                            Button("No-show", systemImage: "person.slash") { setStatus(appointment, .noShow) }
                            Button("Cancel appointment", systemImage: "xmark.circle", role: .destructive) { pendingCancellation = appointment }
                        }
                        if let phone = appointment.customerPhone, let url = URL(string: "tel:\(phone.filter { $0.isNumber || $0 == "+" })") {
                            Link("Call customer", destination: url)
                        }
                        if auth.isOwnerOrAdmin {
                            Button("Open chat", systemImage: "bubble.left") { navigation.customerId = appointment.customerId; navigation.selectedTab = 1 }
                        }
                        Button("Copy details", systemImage: "doc.on.doc") { UIPasteboard.general.string = "\(appointment.customerName ?? "Walk-in") · \(appointment.startTime.formatted())" }
                    }
                    .disabled(actionInProgress)
            }
        }
        .frame(width: width, height: height)
        .clipped()
        .overlay(alignment: .trailing) { Rectangle().fill(Color.slate400).frame(width: 0.5) }
    }

    private func setStatus(_ appointment: Appointment, _ status: AppointmentStatus) {
        guard !actionInProgress else { return }
        actionInProgress = true
        Task {
            _ = await viewModel.updateAppointmentStatus(appointment, status: status, notes: "")
            actionInProgress = false
        }
    }

    private func timeLabel(_ slot: Int) -> String {
        let hour = 8 + slot / 2
        return slot.isMultiple(of: 2) ? "\(hour > 12 ? hour - 12 : hour) \(hour >= 12 ? "PM" : "AM")" : "\(hour > 12 ? hour - 12 : hour):30"
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: rect.width, y: 0)) }
    }
}
