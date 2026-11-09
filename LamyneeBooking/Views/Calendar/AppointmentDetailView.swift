import SwiftUI

struct AppointmentDetailView: View {
    @ObservedObject var viewModel: DashboardViewModel
    let isEditing: Bool
    
    // Injected edit models (optional)
    var appointment: Appointment? = nil
    var blockedSlot: BlockedSlot? = nil
    
    // Pre-populated defaults for creation
    var defaultDate: Date? = nil
    var defaultStartTime: String? = nil
    var defaultEmployeeId: UUID? = nil
    
    @Environment(\.dismiss) private var dismiss
    
    // Form States
    @State private var isBlockType = false
    @State private var creationRequestID = UUID()
    @State private var selectedCustomerId: UUID? = nil
    @State private var customerSearchQuery = ""
    @State private var selectedEmployeeId: UUID? = nil
    @State private var selectedServiceIds: Set<UUID> = []
    @State private var selectedDate = Date()
    @State private var startTime = "09:00"
    @State private var endTime = "10:00"
    @State private var notes = ""
    @State private var blockReason = ""
    @State private var isAllStaffBlock = false
    @State private var apptStatus: AppointmentStatus = .confirmed
    
    // Quick Add Customer States
    @State private var showQuickAdd = false
    @State private var newCustName = ""
    @State private var newCustPhone = ""
    @State private var newCustEmail = ""
    
    @State private var isSaving = false
    @State private var confirmDelete = false
    @State private var confirmCreate = false
    @State private var durationOffset = 0
    @State private var showCustomerProfile = false
    @State private var originalSignature: String?
    @State private var confirmDiscard = false
    @State private var isAllDay = false

    private var formSignature: String {
        [String(isBlockType), selectedCustomerId?.uuidString ?? "", selectedEmployeeId?.uuidString ?? "", selectedServiceIds.map(\.uuidString).sorted().joined(), String(selectedDate.timeIntervalSince1970), startTime, endTime, notes, blockReason, String(isAllStaffBlock), apptStatus.rawValue, String(durationOffset), String(isAllDay)].joined(separator: "|")
    }
    private var isDirty: Bool { originalSignature.map { $0 != formSignature } ?? false }

    private var totalDuration: Int {
        let base = appointment.map { Int($0.endTime.timeIntervalSince($0.startTime) / 60) } ?? viewModel.services.filter { selectedServiceIds.contains($0.id) }.reduce(0) { $0 + $1.durationMinutes }
        return max(15, base + durationOffset)
    }
    
    private var timeSlots: [String] {
        Array(Set((0..<96).map { String(format: "%02d:%02d", $0 / 4, ($0 % 4) * 15) } + [startTime, endTime])).sorted()
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: "FFFAFA").ignoresSafeArea()
                
                Form {
                    if !isEditing {
                        // Segmented control to pick item type
                        Section {
                            Picker("Event Type", selection: $isBlockType) {
                                Text("Appointment").tag(false)
                                Text("Blocked Slot").tag(true)
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                    
                    if isBlockType {
                        // MARK: - BLOCK SLOT FORM
                        Section(header: Text("Block details")) {
                            TextField("Reason (e.g. Lunch Break)", text: $blockReason)
                            
                            Toggle("All Staff", isOn: $isAllStaffBlock)
                            Toggle("All day", isOn: $isAllDay)
                            
                            if !isAllStaffBlock {
                                Picker("Staff Member", selection: $selectedEmployeeId) {
                                    Text("Select Staff").tag(nil as UUID?)
                                    ForEach(viewModel.employees) { emp in
                                        Text(emp.name).tag(emp.id as UUID?)
                                    }
                                }
                            }
                        }
                        
                        Section(header: Text("Schedule")) {
                            DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
                            
                            if !isAllDay {
                                Picker("Start Time", selection: $startTime) {
                                    ForEach(timeSlots, id: \.self) { slot in Text(slot).tag(slot) }
                                }
                                Picker("End Time", selection: $endTime) {
                                    ForEach(timeSlots, id: \.self) { slot in Text(slot).tag(slot) }
                                }
                            }
                        }
                    } else {
                        // MARK: - APPOINTMENT FORM
                        if isEditing {
                            Section(header: Text("Client")) {
                                Text(appointment?.customerName ?? "Walk-in")
                                    .font(.headline)
                                    .foregroundColor(Color(hex: "2D1B24"))
                                Button("Customer info & appointment history", systemImage: "person.text.rectangle") { showCustomerProfile = true }
                            }
                            
                            Section(header: Text("Status & Staff")) {
                                Picker("Status", selection: $apptStatus) {
                                    ForEach(AppointmentStatus.allCases, id: \.self) { status in
                                        Text(status.rawValue.capitalized).tag(status)
                                    }
                                }
                                
                                Picker("Assigned Staff", selection: $selectedEmployeeId) {
                                    ForEach(viewModel.employees) { emp in
                                        Text(emp.name).tag(emp.id as UUID?)
                                    }
                                }
                            }
                        } else {
                            Section(header: Text("Search Client")) {
                                if selectedCustomerId == nil {
                                    HStack {
                                        Image(systemName: "magnifyingglass")
                                            .foregroundColor(.gray)
                                        TextField("Type client name...", text: $customerSearchQuery)
                                    }
                                    
                                    let suggestions = searchCustomers(query: customerSearchQuery)
                                    if !suggestions.isEmpty && !customerSearchQuery.isEmpty {
                                        ForEach(suggestions) { cust in
                                            Button {
                                                selectedCustomerId = cust.id
                                                customerSearchQuery = cust.name ?? cust.phoneNumber
                                            } label: {
                                                HStack {
                                                    VStack(alignment: .leading) {
                                                        Text(cust.name ?? "Walk-in")
                                                            .font(.system(size: 14, weight: .bold))
                                                            .foregroundColor(Color(hex: "2D1B24"))
                                                        Text(cust.phoneNumber)
                                                            .font(.system(size: 11))
                                                            .foregroundColor(.gray)
                                                    }
                                                    Spacer()
                                                    Image(systemName: "plus.circle")
                                                        .foregroundColor(Color(hex: "936674"))
                                                }
                                            }
                                        }
                                    }
                                    
                                    Button {
                                        showQuickAdd.toggle()
                                    } label: {
                                        Label(showQuickAdd ? "Cancel Add Client" : "Add New Client Card", systemImage: "person.badge.plus")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(Color(hex: "936674"))
                                    }
                                    
                                    if showQuickAdd {
                                        TextField("Full Name", text: $newCustName)
                                        TextField("Phone Number", text: $newCustPhone)
                                            .keyboardType(.phonePad)
                                        TextField("Email Address", text: $newCustEmail)
                                            .keyboardType(.emailAddress)
                                        
                                        Button {
                                            performQuickAdd()
                                        } label: {
                                            Text("Save New Client")
                                                .font(.system(size: 13, weight: .black))
                                                .foregroundColor(.white)
                                                .padding(.vertical, 8)
                                                .frame(maxWidth: .infinity)
                                                .background(Color(hex: "936674"))
                                                .cornerRadius(8)
                                        }
                                        .buttonStyle(PlainButtonStyle())
                                        .disabled(newCustName.isEmpty || newCustPhone.isEmpty)
                                    }
                                } else {
                                    HStack {
                                        VStack(alignment: .leading) {
                                            let cust = viewModel.customers.first(where: { $0.id == selectedCustomerId })
                                            Text(cust?.name ?? "Selected client")
                                                .font(.headline)
                                                .foregroundColor(Color(hex: "2D1B24"))
                                            Text(cust?.phoneNumber ?? "")
                                                .font(.subheadline)
                                                .foregroundColor(.gray)
                                        }
                                        Spacer()
                                        Button {
                                            selectedCustomerId = nil
                                            customerSearchQuery = ""
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundColor(.gray)
                                        }
                                    }
                                }
                            }
                            
                            Section(header: Text("Assign Staff & Date")) {
                                Picker("Staff Member", selection: $selectedEmployeeId) {
                                    Text("Select Staff").tag(nil as UUID?)
                                    ForEach(viewModel.employees) { emp in
                                        Text(emp.name).tag(emp.id as UUID?)
                                    }
                                }
                                
                                DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
                                
                                Picker("Start Time", selection: $startTime) {
                                    ForEach(timeSlots, id: \.self) { slot in
                                        Text(slot).tag(slot)
                                    }
                                }
                            }
                            
                            Section(header: Text("Select Services")) {
                                ForEach(viewModel.services) { service in
                                    Button {
                                        if selectedServiceIds.contains(service.id) {
                                            selectedServiceIds.remove(service.id)
                                        } else {
                                            selectedServiceIds.insert(service.id)
                                        }
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading) {
                                                Text(service.name)
                                                    .font(.system(size: 14, weight: .bold))
                                                    .foregroundColor(Color(hex: "2D1B24"))
                                                Text("\(service.durationMinutes) min - Category: \(service.category)")
                                                    .font(.system(size: 11))
                                                    .foregroundColor(.gray)
                                            }
                                            Spacer()
                                            Text("€\(String(format: "%.2f", service.price))")
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(Color(hex: "936674"))
                                                .padding(.trailing, 8)
                                            
                                            Image(systemName: selectedServiceIds.contains(service.id) ? "checkmark.circle.fill" : "circle")
                                                .foregroundColor(selectedServiceIds.contains(service.id) ? Color(hex: "936674") : .gray)
                                        }
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                }
                            }
                        }
                        
                        Section("Schedule & total") {
                            if isEditing {
                                DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
                                Picker("Start time", selection: $startTime) {
                                    ForEach(timeSlots, id: \.self) { Text($0).tag($0) }
                                }
                            }
                            LabeledContent("Duration", value: "\(totalDuration) min")
                            HStack {
                                Button("−15 min") { durationOffset -= 15 }
                                    .disabled(totalDuration <= 15)
                                Spacer()
                                Button("+15 min") { durationOffset += 15 }
                            }
                            .buttonStyle(.bordered)
                            if let price = appointment?.totalPrice {
                                LabeledContent("Total", value: price.formatted(.currency(code: "EUR")))
                            } else {
                                LabeledContent("Total", value: viewModel.services.filter { selectedServiceIds.contains($0.id) }.reduce(0) { $0 + $1.effectivePrice }.formatted(.currency(code: "EUR")))
                            }
                            if appointment?.customerIsBlacklisted == true {
                                Label("This customer is blacklisted", systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.statusNoShow)
                            }
                            if let phone = appointment?.customerPhone, let url = URL(string: "tel:\(phone.filter { $0.isNumber || $0 == "+" })") {
                                Link("Call customer", destination: url)
                            }
                        }
                        Section(header: Text("Client Notes")) {
                            TextEditor(text: $notes)
                                .frame(height: 80)
                        }
                    }
                    
                    if isEditing {
                        Section {
                            Button(role: .destructive) {
                                confirmDelete = true
                            } label: {
                                HStack {
                                    Spacer()
                                    if isBlockType {
                                        Text("Delete Blocked Slot")
                                    } else {
                                        Text("Delete appointment")
                                    }
                                    Spacer()
                                }
                                .font(.system(size: 15, weight: .bold))
                            }
                        }
                    }
                }
                
                if isSaving {
                    Color.black.opacity(0.15)
                        .ignoresSafeArea()
                    ProgressView()
                        .tint(Color(hex: "936674"))
                        .scaleEffect(1.2)
                }
            }
            .navigationTitle(isEditing ? "Edit Event" : "Create Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel", role: .cancel) {
                        if isDirty { confirmDiscard = true } else { dismiss() }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        if isEditing || isBlockType { performSave() } else { confirmCreate = true }
                    }
                    .bold()
                    .disabled(isSaveDisabled)
                }
            }
            .onAppear {
                guard originalSignature == nil else { return }
                setupEditForm()
                originalSignature = formSignature
            }
            .disabled(isSaving)
            .interactiveDismissDisabled(isDirty || isSaving)
            .confirmationDialog("Discard your changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard changes", role: .destructive) { dismiss() }
            }
            .sheet(isPresented: $showCustomerProfile) {
                if let customer = viewModel.customers.first(where: { $0.id == selectedCustomerId }) {
                    CustomerProfileSheet(customer: customer)
                }
            }
            .confirmationDialog("Delete this event? This cannot be undone.", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { performDelete() }
            }
            .confirmationDialog("Create appointment for \(selectedDate.formatted(date: .abbreviated, time: .omitted)) at \(startTime)?", isPresented: $confirmCreate, titleVisibility: .visible) {
                Button("Create appointment") { performSave() }
            }
            .alert("Couldn't save event", isPresented: Binding(get: { viewModel.loadError != nil }, set: { if !$0 { viewModel.loadError = nil } })) {
                Button("OK") { viewModel.loadError = nil }
            } message: { Text(viewModel.loadError ?? "") }
            .presentationDragIndicator(.visible)
        }
    }
    
    // MARK: - Logic & Actions
    
    private var isSaveDisabled: Bool {
        if isSaving { return true }
        if isBlockType {
            return blockReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (!isAllStaffBlock && selectedEmployeeId == nil) || (!isAllDay && CalendarLayout.minutes(endTime) <= CalendarLayout.minutes(startTime))
        } else {
            if isEditing {
                return false
            } else {
                return selectedCustomerId == nil || selectedServiceIds.isEmpty
            }
        }
    }
    
    private func searchCustomers(query: String) -> [Customer] {
        if query.isEmpty { return [] }
        let q = query.lowercased()
        return viewModel.customers.filter { cust in
            (cust.name ?? "").lowercased().contains(q) ||
            cust.phoneNumber.lowercased().contains(q)
        }
    }
    
    private func performQuickAdd() {
        isSaving = true
        Task {
            if let newCust = await viewModel.quickAddCustomer(name: newCustName, phone: newCustPhone, email: newCustEmail) {
                self.selectedCustomerId = newCust.id
                self.customerSearchQuery = newCust.name ?? newCust.phoneNumber
                self.showQuickAdd = false
                self.newCustName = ""
                self.newCustPhone = ""
                self.newCustEmail = ""
            }
            isSaving = false
        }
    }
    
    private func performSave() {
        guard !isSaveDisabled else { return }
        isSaving = true
        Task {
            var success = false
            if isEditing {
                if isBlockType {
                    // Updating blocked slot time/reason
                    // Fallback to true for UI editing demo if DB connection fails
                    if let block = blockedSlot {
                        success = await viewModel.updateBlockedSlot(block, employeeId: isAllStaffBlock ? nil : selectedEmployeeId, date: selectedDate, startTime: isBlockType && isAllDay ? "00:00" : startTime, endTime: isAllDay ? "23:59" : endTime, reason: blockReason)
                    }
                } else {
                    // Update appointment status & notes
                    if let appointment {
                        success = await viewModel.saveAppointment(appointment, employeeId: selectedEmployeeId, date: selectedDate, startTime: isBlockType && isAllDay ? "00:00" : startTime, status: apptStatus, notes: notes, durationMinutes: totalDuration)
                    }
                }
            } else {
                if isBlockType {
                    success = await viewModel.createBlockedSlot(
                        employeeId: isAllStaffBlock ? nil : selectedEmployeeId,
                        date: selectedDate,
                        startTime: isBlockType && isAllDay ? "00:00" : startTime,
                        endTime: isAllDay ? "23:59" : endTime,
                        reason: blockReason,
                        requestId: creationRequestID
                    )
                } else {
                    success = await viewModel.createAppointment(
                        customerId: selectedCustomerId!,
                        employeeId: selectedEmployeeId,
                        serviceIds: Array(selectedServiceIds),
                        date: selectedDate,
                        startTime: isBlockType && isAllDay ? "00:00" : startTime,
                        notes: notes,
                        durationMinutes: totalDuration,
                        requestId: creationRequestID
                    )
                }
            }
            isSaving = false
            if success {
                dismiss()
            }
        }
    }
    
    private func performDelete() {
        isSaving = true
        Task {
            var success = false
            if let appt = appointment {
                success = await viewModel.deleteAppointment(appt.id)
            } else if let block = blockedSlot {
                success = await viewModel.deleteBlockedSlot(block.id)
            }
            isSaving = false
            if success {
                dismiss()
            }
        }
    }
    
    private func setupEditForm() {
        if let appt = appointment {
            isBlockType = false
            selectedCustomerId = appt.customerId
            selectedEmployeeId = appt.employeeId
            selectedDate = appt.startTime
            notes = appt.customerNotes ?? ""
            apptStatus = appt.status
            
            // Format start time
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            startTime = formatter.string(from: appt.startTime)
            
            if let svcIds = appt.serviceIds {
                selectedServiceIds = Set(svcIds)
            }
        } else if let block = blockedSlot {
            isBlockType = true
            blockReason = block.reason ?? ""
            selectedEmployeeId = block.employeeId
            isAllStaffBlock = (block.employeeId == nil)
            selectedDate = block.startTime
            
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            startTime = formatter.string(from: block.startTime)
            endTime = formatter.string(from: block.endTime)
            isAllDay = startTime == "00:00" && endTime == "23:59"
        } else {
            // New event defaults
            if let defDate = defaultDate {
                selectedDate = defDate
            }
            if let defTime = defaultStartTime {
                startTime = defTime
                
                // Set default end time as 1 hour later
                let parts = defTime.split(separator: ":").compactMap { Int($0) }
                if parts.count == 2 {
                    let nextHour = (parts[0] + 1) % 24
                    endTime = String(format: "%02d:%02d", nextHour, parts[1])
                }
            }
            if let defEmpId = defaultEmployeeId {
                selectedEmployeeId = defEmpId
            } else if let firstEmp = viewModel.employees.first {
                selectedEmployeeId = firstEmp.id
            }
        }
    }
}

// Add simple extension to safely extract customerNotes from Appointment if needed
extension Appointment {
    var customerNotes: String? {
        // Expose notes for form binding
        return decodedCustomerNotes
    }
}
