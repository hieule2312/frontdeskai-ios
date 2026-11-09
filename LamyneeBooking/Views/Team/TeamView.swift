import SwiftUI

struct TeamView: View {
    @StateObject private var viewModel = TeamViewModel()
    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var pendingDelete: Employee?

    private let weekdayOrder = ["monday","tuesday","wednesday","thursday","friday","saturday","sunday"]

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            if viewModel.isLoading {
                ProgressView().tint(Color.appPrimary).scaleEffect(1.2)
            } else if viewModel.employees.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "person.2.slash").font(.system(size: 48)).foregroundColor(Color.appAccent.opacity(0.3))
                    Text("No team members yet").font(.system(size: 16, weight: .bold)).foregroundColor(Color.slate400)
                }
            } else {
                List {
                    Group {
                        ForEach(viewModel.employees) { emp in
                            EmployeeCard(
                                employee: emp,
                                isOwner: authViewModel.userRole == "owner" || authViewModel.userRole == "admin",
                                onEdit: { viewModel.openEditSheet(emp) },
                                onDelete: {
                                    if let salonId = authViewModel.selectedSalon?.id {
                                        Task { await viewModel.deleteEmployee(emp, salonId: salonId) }
                                    }
                                }
                            )
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .swipeActions(allowsFullSwipe: false) {
                                if authViewModel.isOwnerOrAdmin {
                                    Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = emp }
                                    Button("Edit", systemImage: "pencil") { viewModel.openEditSheet(emp) }.tint(.appPrimary)
                                }
                            }
                            .contextMenu {
                                if authViewModel.isOwnerOrAdmin {
                                    Button("Edit", systemImage: "pencil") { viewModel.openEditSheet(emp) }
                                    Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = emp }
                                }
                            }
                        }
                        Spacer(minLength: 40)
                    }
                    .padding(.top, 16)
                }
            }
        }
        .refreshable { if let id = authViewModel.selectedSalon?.id { await viewModel.load(salonId: id) } }
        .confirmationDialog("Remove this team member?", isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), titleVisibility: .visible) {
            if let employee = pendingDelete {
                Button("Remove", role: .destructive) { if let id = authViewModel.selectedSalon?.id { Task { await viewModel.deleteEmployee(employee, salonId: id) } } }
            }
        }
        .navigationTitle("Team")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if authViewModel.userRole == "owner" || authViewModel.userRole == "admin" {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { viewModel.openAddSheet() } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.appPrimary)
                            .frame(width: 36, height: 36)
                            .background(Color.appMuted)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
        }
        .onAppear {
            if let salon = authViewModel.selectedSalon, viewModel.employees.isEmpty {
                Task { await viewModel.load(salonId: salon.id) }
            }
        }
        .sheet(isPresented: $viewModel.isAddSheetOpen) {
            TeamMemberFormSheet(viewModel: viewModel, salonId: authViewModel.selectedSalon?.id)
        }
        .alert("Error", isPresented: .constant(viewModel.loadError != nil)) {
            Button("OK") { viewModel.loadError = nil }
        } message: {
            Text(viewModel.loadError ?? "")
        }
    }
}

// MARK: - Employee Card
struct EmployeeCard: View {
    let employee: Employee
    let isOwner: Bool
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var showDeleteAlert = false
    private let weekdayOrder = ["monday","tuesday","wednesday","thursday","friday","saturday","sunday"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                // Avatar — initials with appMuted bg and appPrimary border
                let pair = AvatarColorPalette.pair(for: employee.id.uuidString)
                ZStack {
                    Circle()
                        .fill(Color.appMuted)
                        .frame(width: 52, height: 52)
                        .overlay(Circle().stroke(Color.appBorder, lineWidth: 2))
                    Text(String(employee.name.prefix(1)).uppercased())
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(pair.fg)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(employee.name)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.appForeground)

                    // Role chip — owner: bg-appMuted text-appPrimary, employee: bg-slate50 text-slate600
                    HStack(spacing: 4) {
                        Image(systemName: employee.role == "owner" ? "crown.fill" : "person.fill")
                            .font(.system(size: 9))
                        Text(employee.role.capitalized)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(employee.role == "owner" ? Color.appMuted : Color.slate50)
                    .foregroundColor(employee.role == "owner" ? Color.appPrimary : Color.slate600)
                    .clipShape(Capsule())

                    if let email = employee.email, !email.isEmpty {
                        Text(email)
                            .font(.system(size: 12))
                            .foregroundColor(Color.slate400)
                    }
                }
                Spacer()

                // Edit / Delete buttons (owner only)
                if isOwner {
                    HStack(spacing: 8) {
                        Button(action: onEdit) {
                            Image(systemName: "pencil")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Color.appPrimary)
                                .frame(width: 34, height: 34)
                                .background(Color.appMuted)
                                .clipShape(Circle())
                        }
                        Button { showDeleteAlert = true } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Color.badgeRoseText)
                                .frame(width: 34, height: 34)
                                .background(Color.badgeRoseBg)
                                .clipShape(Circle())
                        }
                    }
                }
            }

            // Working hours summary
            if let hours = employee.workingHours {
                let workingDays = weekdayOrder.filter { day in
                    guard let p = hours[day] else { return false }
                    return !(p.closed ?? true)
                }
                if !workingDays.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "clock").font(.system(size: 10)).foregroundColor(Color.slate400)
                        Text(workingDaySummary(workingDays: workingDays, hours: hours))
                            .font(.system(size: 11))
                            .foregroundColor(Color.slate500)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(16)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.03), radius: 6, x: 0, y: 3)
        .alert("Remove \(employee.name)?", isPresented: $showDeleteAlert) {
            Button("Remove", role: .destructive) { onDelete() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will remove the team member from the salon. Their past appointments won't be affected.")
        }
    }

    private func workingDaySummary(workingDays: [String], hours: [String: OpeningPeriod]) -> String {
        let short = ["monday":"Mon","tuesday":"Tue","wednesday":"Wed","thursday":"Thu","friday":"Fri","saturday":"Sat","sunday":"Sun"]
        let days = workingDays.prefix(3).compactMap { short[$0] }.joined(separator: ", ")
        let suffix = workingDays.count > 3 ? " +\(workingDays.count - 3)" : ""
        if let first = workingDays.first, let p = hours[first], let open = p.open, let close = p.close {
            return "\(days)\(suffix) · \(open)–\(close)"
        }
        return days + suffix
    }
}

// MARK: - Team Member Form Sheet
struct TeamMemberFormSheet: View {
    @ObservedObject var viewModel: TeamViewModel
    let salonId: UUID?
    @Environment(\.dismiss) private var dismiss

    private let weekdays = ["monday","tuesday","wednesday","thursday","friday","saturday","sunday"]
    private let dayLabels = ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"]

    var isEditing: Bool { viewModel.selectedEmployee != nil }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {

                        // Personal info card
                        VStack(spacing: 0) {
                            FormRow(icon: "person.fill", label: "Full Name", placeholder: "Jane Smith") {
                                TextField("Name", text: $viewModel.formName)
                                    .font(.system(size: 15)).foregroundColor(.appForeground)
                            }
                            Divider().background(Color.appBorder).padding(.leading, 44)
                            FormRow(icon: "envelope.fill", label: "Email", placeholder: "jane@salon.com") {
                                TextField("Email", text: $viewModel.formEmail)
                                    .keyboardType(.emailAddress)
                                    .autocapitalization(.none)
                                    .font(.system(size: 15)).foregroundColor(.appForeground)
                            }
                        }
                        .background(Color.appCard)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))

                        // Role picker
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Role".uppercased())
                                .font(.system(size: 11, weight: .semibold)).foregroundColor(Color.slate400).tracking(1)

                            HStack(spacing: 8) {
                                ForEach(["employee","owner"], id: \.self) { role in
                                    let isActive = viewModel.formRole == role
                                    Button { viewModel.formRole = role } label: {
                                        Text(role.capitalized)
                                            .font(.system(size: 14, weight: isActive ? .bold : .medium))
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 40)
                                            .background(isActive ? Color.appPrimary : Color.appCard)
                                            .foregroundColor(isActive ? .white : Color.slate500)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(isActive ? Color.clear : Color.appBorder, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(16)
                        .background(Color.appCard)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))

                        // Working hours card
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Working Hours".uppercased())
                                .font(.system(size: 11, weight: .semibold)).foregroundColor(Color.slate400).tracking(1)

                            ForEach(Array(weekdays.enumerated()), id: \.element) { i, day in
                                WorkingDayRow(
                                    day: day,
                                    label: dayLabels[i],
                                    period: Binding(
                                        get: { viewModel.formWorkingHours[day] ?? OpeningPeriod(open: "09:00", close: "18:00", closed: true) },
                                        set: { viewModel.formWorkingHours[day] = $0 }
                                    )
                                )
                                if i < weekdays.count - 1 {
                                    Divider().background(Color.appBorder)
                                }
                            }
                        }
                        .padding(16)
                        .background(Color.appCard)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))

                        if let err = viewModel.formError {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.badgeRoseText)
                                Text(err).font(.system(size: 13)).foregroundColor(.badgeRoseText)
                            }
                            .padding(14)
                            .background(Color.badgeRoseBg)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }

                        // Save
                        Button {
                            if let salonId = salonId {
                                Task { await viewModel.saveForm(salonId: salonId) }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if viewModel.isSavingForm {
                                    ProgressView().tint(.white).scaleEffect(0.8)
                                } else {
                                    Image(systemName: isEditing ? "checkmark.circle.fill" : "person.badge.plus")
                                }
                                Text(isEditing ? "Save Changes" : "Add Member")
                                    .font(.system(size: 16, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity).frame(height: 52)
                            .background(Color.appPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .shadow(color: Color.appPrimary.opacity(0.25), radius: 8, x: 0, y: 4)
                        }
                        .disabled(viewModel.isSavingForm)
                    }
                    .padding(16)
                }
            }
            .navigationTitle(isEditing ? "Edit Member" : "Add Member")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { viewModel.isAddSheetOpen = false; viewModel.clearForm() }
                        .foregroundColor(Color.slate500)
                }
            }
        }
    }
}

// MARK: - Working Day Row
struct WorkingDayRow: View {
    let day: String
    let label: String
    @Binding var period: OpeningPeriod

    var isWorking: Bool { !(period.closed ?? true) }

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(isWorking ? .appForeground : Color.slate400)
                .frame(width: 34, alignment: .leading)

            if isWorking {
                HStack(spacing: 6) {
                    TimeTextField(value: openBinding, placeholder: "09:00")
                    Text("–").foregroundColor(Color.slate400)
                    TimeTextField(value: closeBinding, placeholder: "18:00")
                }
            } else {
                Text("Closed")
                    .font(.system(size: 13))
                    .foregroundColor(Color.slate400)
                    .italic()
                Spacer()
            }

            Spacer()

            // On/Off toggle
            Toggle("", isOn: Binding(
                get: { isWorking },
                set: { on in
                    period = OpeningPeriod(
                        open: on ? (period.open ?? "09:00") : period.open,
                        close: on ? (period.close ?? "18:00") : period.close,
                        closed: !on
                    )
                }
            ))
            .tint(Color.appPrimary)
            .labelsHidden()
            .scaleEffect(0.85)
        }
    }

    private var openBinding: Binding<String> {
        Binding(get: { period.open ?? "09:00" }, set: { v in
            period = OpeningPeriod(open: v, close: period.close, closed: period.closed)
        })
    }
    private var closeBinding: Binding<String> {
        Binding(get: { period.close ?? "18:00" }, set: { v in
            period = OpeningPeriod(open: period.open, close: v, closed: period.closed)
        })
    }
}

struct TimeTextField: View {
    @Binding var value: String
    let placeholder: String
    var body: some View {
        TextField(placeholder, text: $value)
            .font(.system(size: 13, weight: .medium).monospacedDigit())
            .foregroundColor(.appForeground)
            .keyboardType(.numbersAndPunctuation)
            .frame(width: 56)
            .padding(.horizontal, 8).padding(.vertical, 6)
            .background(Color.slate50)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.appBorder, lineWidth: 1))
            .multilineTextAlignment(.center)
    }
}
