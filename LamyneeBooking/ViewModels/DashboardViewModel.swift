import Foundation
import SwiftUI

enum CalendarViewType: String, CaseIterable {
    case day = "Day"
    case threeDay = "3-Day"
}

@MainActor
class DashboardViewModel: ObservableObject {
    @Published var appointments: [Appointment] = []
    @Published var blockedSlots: [BlockedSlot] = []
    @Published var employees: [Employee] = []
    @Published var services: [Service] = []
    @Published var customers: [Customer] = []
    @Published var isLoading = false
    @Published var loadError: String? = nil
    
    @Published var currentDate: Date = Date() {
        didSet {
            if let salonId = currentSalonId {
                Task {
                    await loadCalendarData(salonId: salonId)
                }
            }
        }
    }
    
    @Published var viewType: CalendarViewType = .day {
        didSet {
            if let id = currentSalonId { Task { await loadCalendarData(salonId: id) } }
        }
    }
    @Published var salon: Salon?
    private var loadGeneration = 0

    var daysInView: [Date] {
        (0..<(viewType == .day ? 1 : 3)).compactMap {
            Calendar.current.date(byAdding: .day, value: $0, to: currentDate)
        }
    }
    @Published var searchText = ""
    @Published var selectedAppointment: Appointment? = nil
    @Published var selectedBlockedSlot: BlockedSlot? = nil
    
    private let apiService = LamyneeAPIService.shared
    private var currentSalonId: UUID? = nil
    
    private let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
    
    var filteredAppointments: [Appointment] {
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return appointments
        }
        let query = searchText.lowercased()
        return appointments.filter { appt in
            (appt.customerName ?? "").lowercased().contains(query) ||
            (appt.customerPhone ?? "").lowercased().contains(query) ||
            (appt.services ?? []).joined(separator: " ").lowercased().contains(query)
        }
    }
    
    func setSalonId(_ salonId: UUID) {
        self.currentSalonId = salonId
    }
    
    // MARK: - Fetch Data
    
    func loadCalendarData(salonId: UUID) async {
        self.currentSalonId = salonId
        loadGeneration += 1
        let generation = loadGeneration
        let days = daysInView
        self.loadError = nil
        self.isLoading = appointments.isEmpty
        defer { if generation == loadGeneration { isLoading = false } }
        
        do {
            // Fetch all data in parallel
            async let fetchedEmployees = apiService.fetchEmployees(salonId: salonId)
            async let fetchedServices = apiService.fetchServices(salonId: salonId)
            async let fetchedCustomers = apiService.fetchCustomers(salonId: salonId)
            async let fetchedSalon = apiService.fetchSalon(id: salonId)
            var allAppointments: [Appointment] = []
            var allBlocks: [BlockedSlot] = []
            for day in days {
                async let appts = apiService.fetchAppointments(salonId: salonId, date: day)
                async let blocks = apiService.fetchBlockedSlots(salonId: salonId, date: day)
                allAppointments += try await appts
                allBlocks += try await blocks
            }
            let loadedEmployees = try await fetchedEmployees
            let loadedServices = try await fetchedServices
            let loadedCustomers = try await fetchedCustomers
            let loadedSalon = try await fetchedSalon
            guard generation == loadGeneration else { return }
            self.salon = loadedSalon
            self.employees = loadedEmployees.filter { $0.role != "admin" }.sorted { $0.name < $1.name }
            self.services = loadedServices
            self.customers = loadedCustomers
            self.appointments = Array(Dictionary(allAppointments.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }).values).sorted { $0.startTime < $1.startTime }
            self.blockedSlots = Array(Dictionary(allBlocks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }).values)
            
        } catch {
            guard generation == loadGeneration else { return }
            self.loadError = "Failed to load calendar: \(error.localizedDescription)"
            print("[DashboardViewModel] error: \(error)")
        }
        
        self.isLoading = false
    }
    
    // MARK: - Appointment Operations
    
    func createAppointment(customerId: UUID, employeeId: UUID?, serviceIds: [UUID], date: Date, startTime: String, notes: String, durationMinutes: Int? = nil, requestId: UUID = UUID()) async -> Bool {
        guard let salonId = currentSalonId else { return false }
        
        let calendar = Calendar.current
        let timeParts = startTime.split(separator: ":").compactMap { Int($0) }
        guard timeParts.count == 2 else { return false }
        
        var dateComponents = calendar.dateComponents([.year, .month, .day], from: date)
        dateComponents.hour = timeParts[0]
        dateComponents.minute = timeParts[1]
        
        guard let start = calendar.date(from: dateComponents) else { return false }
        
        // Sum durations
        let selectedServices = services.filter { serviceIds.contains($0.id) }
        let totalDuration = durationMinutes ?? selectedServices.reduce(0) { $0 + $1.durationMinutes }
        let totalPrice = selectedServices.reduce(0.0) { $0 + $1.effectivePrice }
        
        let end = calendar.date(byAdding: .minute, value: totalDuration, to: start)!
        
        do {
            let payload = CreateAppointmentPayload(
                salonId: salonId,
                customerId: customerId,
                employeeId: employeeId,
                startTime: start,
                endTime: end,
                status: "confirmed",
                totalPrice: totalPrice,
                bookingSource: "owner",
                serviceIds: serviceIds.isEmpty ? nil : serviceIds,
                notes: notes.isEmpty ? nil : notes,
                id: requestId
            )
            
            _ = try await apiService.createAppointment(payload)
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            self.loadError = "Failed to create appointment: \(error.localizedDescription)"
            return false
        }
    }
    
    func saveAppointment(_ appointment: Appointment, employeeId: UUID?, date: Date, startTime: String, status: AppointmentStatus, notes: String, durationMinutes: Int) async -> Bool {
        guard let start = Calendar.current.date(bySettingHour: CalendarLayout.minutes(startTime) / 60, minute: CalendarLayout.minutes(startTime) % 60, second: 0, of: date),
              let end = Calendar.current.date(byAdding: .minute, value: durationMinutes, to: start), durationMinutes >= 15 else { return false }
        do {
            var fields: [String: Any] = ["status": status.rawValue]
            if start != appointment.startTime || end != appointment.endTime || employeeId != appointment.employeeId {
                fields["start_time"] = isoFormatter.string(from: start)
                fields["end_time"] = isoFormatter.string(from: end)
                fields["employee_id"] = employeeId?.uuidString ?? NSNull()
            }
            let updated = try await apiService.updateAppointment(id: appointment.id, fields: fields)
            guard updated.startTime == start, updated.endTime == end, updated.employeeId == employeeId else {
                loadError = "The server did not apply the schedule change. Please contact your administrator."
                return false
            }
            if notes != appointment.customerNotes {
                _ = try await apiService.updateCustomer(id: appointment.customerId, fields: ["notes": notes])
            }
            if let id = currentSalonId { await loadCalendarData(salonId: id) }
            return true
        } catch { loadError = error.localizedDescription; return false }
    }

    func updateBlockedSlot(_ block: BlockedSlot, employeeId: UUID?, date: Date, startTime: String, endTime: String, reason: String) async -> Bool {
        let startMinutes = CalendarLayout.minutes(startTime)
        let endMinutes = CalendarLayout.minutes(endTime)
        guard endMinutes > startMinutes,
              let start = Calendar.current.date(bySettingHour: startMinutes / 60, minute: startMinutes % 60, second: 0, of: date),
              let end = Calendar.current.date(bySettingHour: endMinutes / 60, minute: endMinutes % 60, second: 0, of: date),
              let salonId = currentSalonId else { return false }
        do {
            let updated = try await apiService.updateBlockedSlot(id: block.id, payload: CreateBlockedSlotPayload(salonId: salonId, employeeId: employeeId, startTime: start, endTime: end, reason: reason))
            guard updated.employeeId == employeeId, updated.startTime == start, updated.endTime == end else {
                loadError = "The server did not apply the time-off change. Please refresh and try again."
                return false
            }
            await loadCalendarData(salonId: salonId)
            return true
        } catch { loadError = error.localizedDescription; return false }
    }

    func createBlockedSlot(employeeId: UUID?, date: Date, startTime: String, endTime: String, reason: String, requestId: UUID = UUID()) async -> Bool {
        guard let salonId = currentSalonId else { return false }
        
        let calendar = Calendar.current
        let startParts = startTime.split(separator: ":").compactMap { Int($0) }
        let endParts = endTime.split(separator: ":").compactMap { Int($0) }
        
        guard startParts.count == 2, endParts.count == 2 else { return false }
        
        var startComponents = calendar.dateComponents([.year, .month, .day], from: date)
        startComponents.hour = startParts[0]
        startComponents.minute = startParts[1]
        
        var endComponents = calendar.dateComponents([.year, .month, .day], from: date)
        endComponents.hour = endParts[0]
        endComponents.minute = endParts[1]
        
        guard let start = calendar.date(from: startComponents),
              let end = calendar.date(from: endComponents) else { return false }
        
        do {
            let payload = CreateBlockedSlotPayload(
                salonId: salonId,
                employeeId: employeeId,
                startTime: start,
                endTime: end,
                reason: reason.isEmpty ? nil : reason,
                id: requestId
            )
            _ = try await apiService.createBlockedSlot(payload)
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            self.loadError = "Failed to create blocked slot: \(error.localizedDescription)"
            return false
        }
    }
    
    func updateAppointmentStatus(_ appt: Appointment, status: AppointmentStatus, notes: String) async -> Bool {
        guard let salonId = currentSalonId else { return false }
        
        do {
            _ = try await apiService.updateAppointmentStatus(id: appt.id, status: status)
            
            // Update customer notes if provided
            if !notes.isEmpty {
                _ = try? await apiService.updateCustomer(id: appt.customerId, fields: ["notes": notes])
            }
            
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            self.loadError = "Failed to update appointment: \(error.localizedDescription)"
            return false
        }
    }
    
    func deleteAppointment(_ id: UUID) async -> Bool {
        guard let salonId = currentSalonId else { return false }
        
        do {
            try await apiService.deleteAppointment(id: id)
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            self.loadError = "Failed to delete appointment: \(error.localizedDescription)"
            return false
        }
    }
    
    func deleteBlockedSlot(_ id: UUID) async -> Bool {
        guard let salonId = currentSalonId else { return false }
        
        do {
            try await apiService.deleteBlockedSlot(id: id)
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            self.loadError = "Failed to delete blocked slot: \(error.localizedDescription)"
            return false
        }
    }
    
    func completeAllTodayConfirmed() async -> Bool {
        guard let salonId = currentSalonId else { return false }
        
        let todayAppts = appointments.filter { $0.status == .confirmed && Calendar.current.isDate($0.startTime, inSameDayAs: currentDate) }
        if todayAppts.isEmpty { return true }
        
        do {
            for appt in todayAppts {
                _ = try await apiService.updateAppointmentStatus(id: appt.id, status: .completed)
            }
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            self.loadError = "Failed to complete all: \(error.localizedDescription)"
            return false
        }
    }
    
    func quickAddCustomer(name: String, phone: String, email: String) async -> Customer? {
        guard let salonId = currentSalonId else { return nil }
        
        do {
            let payload = CreateCustomerPayload(
                salonId: salonId,
                name: name.isEmpty ? nil : name,
                phoneNumber: phone,
                email: email.isEmpty ? nil : email
            )
            let newCust = try await apiService.createCustomer(payload)
            self.customers.append(newCust)
            return newCust
        } catch {
            self.loadError = "Failed to add customer: \(error.localizedDescription)"
            return nil
        }
    }
}
