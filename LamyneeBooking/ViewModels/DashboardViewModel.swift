import Foundation
import SwiftUI

enum CalendarViewType: String, CaseIterable {
    case agenda = "Agenda"
    case columns = "Team Grid"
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
    
    @Published var viewType: CalendarViewType = .agenda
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
        self.loadError = nil
        self.isLoading = true
        
        do {
            // Fetch all data in parallel
            async let fetchedEmployees = apiService.fetchEmployees(salonId: salonId)
            async let fetchedServices = apiService.fetchServices(salonId: salonId)
            async let fetchedCustomers = apiService.fetchCustomers(salonId: salonId)
            async let fetchedAppts = apiService.fetchAppointments(salonId: salonId, date: currentDate)
            async let fetchedBlocked = apiService.fetchBlockedSlots(salonId: salonId, date: currentDate)
            
            self.employees = try await fetchedEmployees.filter { $0.role != "admin" }.sorted { $0.name < $1.name }
            self.services = try await fetchedServices
            self.customers = try await fetchedCustomers
            self.appointments = try await fetchedAppts.filter { $0.status != .cancelled }.sorted { $0.startTime < $1.startTime }
            self.blockedSlots = try await fetchedBlocked
            
        } catch {
            self.loadError = "Failed to load calendar: \(error.localizedDescription)"
            print("[DashboardViewModel] error: \(error)")
        }
        
        self.isLoading = false
    }
    
    // MARK: - Appointment Operations
    
    func createAppointment(customerId: UUID, employeeId: UUID?, serviceIds: [UUID], date: Date, startTime: String, notes: String) async -> Bool {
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
        let totalDuration = selectedServices.reduce(0) { $0 + $1.durationMinutes }
        let totalPrice = selectedServices.reduce(0.0) { $0 + $1.price }
        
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
                notes: notes.isEmpty ? nil : notes
            )
            
            _ = try await apiService.createAppointment(payload)
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            self.loadError = "Failed to create appointment: \(error.localizedDescription)"
            return false
        }
    }
    
    func createBlockedSlot(employeeId: UUID?, date: Date, startTime: String, endTime: String, reason: String) async -> Bool {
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
                reason: reason.isEmpty ? nil : reason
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
        
        let todayAppts = appointments.filter { $0.status == .confirmed }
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
