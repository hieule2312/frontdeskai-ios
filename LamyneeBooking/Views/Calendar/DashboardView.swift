import SwiftUI

struct DashboardView: View {
    @StateObject private var viewModel = DashboardViewModel()
    @EnvironmentObject var authViewModel: AuthViewModel
    @EnvironmentObject private var navigation: AppNavigation
    @State private var draft: CalendarDraft?
    @State private var showDatePicker = false
    @State private var showConfig = false
    @State private var confirmComplete = false
    @State private var isCompleting = false

    private var hasCompleteAll: Bool {
        authViewModel.isOwnerOrAdmin && viewModel.viewType == .day && viewModel.appointments.contains {
            $0.status == .confirmed && Calendar.current.isDate($0.startTime, inSameDayAs: viewModel.currentDate)
        }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.white.ignoresSafeArea()
            VStack(spacing: 0) {
                calendarHeader
                if viewModel.isLoading {
                    ProgressView("Loading calendar…").tint(.appPrimary).frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = viewModel.loadError {
                    ContentUnavailableView {
                        Label("Couldn't load calendar", systemImage: "wifi.exclamationmark")
                    } description: { Text(error) } actions: {
                        Button("Retry") { Task { await reload() } }.buttonStyle(.borderedProminent)
                    }
                } else {
                    CalendarGridView(viewModel: viewModel) { day, employee, time in
                        draft = CalendarDraft(date: day, employeeId: employee, time: time)
                    }
                }
            }
            Button {
                draft = CalendarDraft(date: viewModel.currentDate)
            } label: {
                Image(systemName: "plus").font(.title2.bold()).frame(width: 48, height: 48)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.circle)
            .tint(.appPrimary)
            .shadow(color: Color.appPrimary.opacity(0.2), radius: 12, y: 4)
            .padding(20)
            .accessibilityLabel("Create appointment or blocked slot")
        }
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Calendar settings", systemImage: "slider.horizontal.3") { showConfig = true }
                    .labelStyle(.iconOnly)
            }
        }
        .task(id: authViewModel.selectedSalon?.id) {
            if let date = navigation.calendarDate { viewModel.currentDate = date }
            await reload()
        }
        .onChange(of: navigation.calendarDate) { _, date in
            if let date { viewModel.currentDate = date }
        }
        .sheet(item: $draft) { context in
            AppointmentDetailView(viewModel: viewModel, isEditing: false, defaultDate: context.date, defaultStartTime: context.time, defaultEmployeeId: context.employeeId)
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $viewModel.selectedAppointment) { appointment in
            AppointmentDetailView(viewModel: viewModel, isEditing: true, appointment: appointment)
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $viewModel.selectedBlockedSlot) { block in
            AppointmentDetailView(viewModel: viewModel, isEditing: true, blockedSlot: block)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showConfig) { CalendarConfigView().presentationDragIndicator(.visible) }
        .sheet(isPresented: $showDatePicker) { datePicker }
        .confirmationDialog("Complete all confirmed appointments on this date?", isPresented: $confirmComplete, titleVisibility: .visible) {
            Button("Complete all") {
                isCompleting = true
                Task { _ = await viewModel.completeAllTodayConfirmed(); isCompleting = false }
            }
        }
        .sensoryFeedback(.selection, trigger: viewModel.viewType)
    }

    private var calendarHeader: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Button { showDatePicker = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar").foregroundStyle(Color.appPrimary)
                        Text(viewModel.currentDate, format: .dateTime.day().month(.abbreviated).year())
                            .foregroundStyle(Color.slate800)
                        Image(systemName: "chevron.down").font(.caption2)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(Color.slate100, in: RoundedRectangle(cornerRadius: BrandRadius.medium))
                }
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    Button("Previous day", systemImage: "chevron.left") { navigate(-1) }
                    Button("Next day", systemImage: "chevron.right") { navigate(1) }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .controlSize(.large)
                .tint(.slate600)
            }
            HStack {
                Picker("Calendar view", selection: $viewModel.viewType) {
                    ForEach(CalendarViewType.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 190)
                Spacer(minLength: 4)
                if hasCompleteAll {
                    Button { confirmComplete = true } label: {
                        Label("Complete all", systemImage: "checkmark.circle")
                            .font(.caption.bold())
                            .foregroundStyle(Color.statusCompleted)
                    }
                    .buttonStyle(.bordered)
                    .tint(.statusCompleted)
                    .disabled(isCompleting)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.white)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.appBorder).frame(height: 1) }
    }

    private var datePicker: some View {
        NavigationStack {
            DatePicker("Select date", selection: $viewModel.currentDate, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .tint(.appPrimary)
                .padding()
                .navigationTitle("Select date")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { Button("Today") { viewModel.currentDate = Date(); showDatePicker = false } }
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { showDatePicker = false } }
                }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func navigate(_ days: Int) {
        viewModel.currentDate = Calendar.current.date(byAdding: .day, value: days, to: viewModel.currentDate) ?? viewModel.currentDate
    }

    private func reload() async {
        if let salon = authViewModel.selectedSalon { await viewModel.loadCalendarData(salonId: salon.id) }
    }
}

private struct CalendarDraft: Identifiable {
    let id = UUID()
    let date: Date
    var employeeId: UUID? = nil
    var time: String? = nil
}
