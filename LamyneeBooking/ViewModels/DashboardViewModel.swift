import Foundation
import SwiftUI
import Supabase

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
    
    private let supabase = SupabaseService.shared.client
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
        
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: currentDate)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!.addingTimeInterval(-1)
        
        let startISO = isoFormatter.string(from: startOfDay)
        let endISO = isoFormatter.string(from: endOfDay)
        
        do {
            // 1. Fetch Employees
            let fetchedEmployees: [Employee] = try await supabase
                .from("employees")
                .select()
                .eq("salon_id", value: salonId.uuidString)
                .neq("role", value: "admin")
                .order("name", ascending: true)
                .execute()
                .value
            self.employees = fetchedEmployees
            
            // 2. Fetch Services
            let fetchedServices: [Service] = try await supabase
                .from("services")
                .select()
                .eq("salon_id", value: salonId.uuidString)
                .execute()
                .value
            self.services = fetchedServices
            
            // 3. Fetch Customers (for offline selector/autocomplete lookup)
            let fetchedCustomers: [Customer] = try await supabase
                .from("customers")
                .select()
                .or("salon_id.eq.\(salonId.uuidString),salon_id.is.null")
                .execute()
                .value
            self.customers = fetchedCustomers
            
            // 4. Fetch Appointments for the current day
            let fetchedAppts: [Appointment] = try await supabase
                .from("appointments")
                .select("*, customers(name, phone_number), appointment_services(*, services(name))")
                .eq("salon_id", value: salonId.uuidString)
                .neq("status", value: "cancelled")
                .gte("start_time", value: startISO)
                .lte("start_time", value: endISO)
                .order("start_time", ascending: true)
                .execute()
                .value
            self.appointments = fetchedAppts
            
            // 5. Fetch Blocked Slots for the current day
            let fetchedBlocks: [BlockedSlot] = try await supabase
                .from("blocked_slots")
                .select("*, employees(name)")
                .eq("salon_id", value: salonId.uuidString)
                .gte("start_time", value: startISO)
                .lte("start_time", value: endISO)
                .execute()
                .value
            self.blockedSlots = fetchedBlocks
            
        } catch {
            print("[DashboardViewModel] Error loading calendar data: \(error)")
            self.loadError = "Failed to load calendar events: \(error.localizedDescription)"
            
            // Generate elegant mockup data on load failure for offline/preview visual inspection
            generateMockData(salonId: salonId)
        }
        
        self.isLoading = false
    }
    
    // MARK: - Save Operations
    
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
            struct ApptInsertPayload: Encodable {
                let salon_id: UUID
                let customer_id: UUID
                let employee_id: UUID?
                let start_time: String
                let end_time: String
                let status: String
                let total_price: Double
                let booking_source: String
            }
            
            let startISO = isoFormatter.string(from: start)
            let endISO = isoFormatter.string(from: end)
            
            let payload = ApptInsertPayload(
                salon_id: salonId,
                customer_id: customerId,
                employee_id: employeeId,
                start_time: startISO,
                end_time: endISO,
                status: "confirmed",
                total_price: totalPrice,
                booking_source: "owner"
            )
            
            // Insert appointment
            let insertedAppt: Appointment = try await supabase
                .from("appointments")
                .insert(payload)
                .select()
                .single()
                .execute()
                .value
            
            // Link services
            for svcId in serviceIds {
                struct LinkPayload: Encodable {
                    let appointment_id: UUID
                    let service_id: UUID
                }
                
                let link = LinkPayload(appointment_id: insertedAppt.id, service_id: svcId)
                let _: PostgrestResponse = try await supabase
                    .from("appointment_services")
                    .insert(link)
                    .execute()
            }
            
            // Save client notes if any
            if !notes.isEmpty {
                let _: PostgrestResponse = try await supabase
                    .from("customers")
                    .update(["notes": notes])
                    .eq("id", value: customerId.uuidString)
                    .execute()
            }
            
            // Refresh
            await loadCalendarData(salonId: salonId)
            return true
            
        } catch {
            print("[DashboardViewModel] Error creating appointment: \(error)")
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
            struct BlockInsertPayload: Encodable {
                let salon_id: UUID
                let employee_id: UUID?
                let start_time: String
                let end_time: String
                let reason: String
            }
            
            let startISO = isoFormatter.string(from: start)
            let endISO = isoFormatter.string(from: end)
            
            let payload = BlockInsertPayload(
                salon_id: salonId,
                employee_id: employeeId,
                start_time: startISO,
                end_time: endISO,
                reason: reason
            )
            
            let _: PostgrestResponse = try await supabase
                .from("blocked_slots")
                .insert(payload)
                .execute()
            
            // Refresh
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            print("[DashboardViewModel] Error creating block slot: \(error)")
            return false
        }
    }
    
    func updateAppointmentStatus(_ appt: Appointment, status: AppointmentStatus, notes: String) async -> Bool {
        guard let salonId = currentSalonId else { return false }
        
        do {
            let _: PostgrestResponse = try await supabase
                .from("appointments")
                .update(["status": status.rawValue])
                .eq("id", value: appt.id.uuidString)
                .execute()
            
            if !notes.isEmpty {
                let _: PostgrestResponse = try await supabase
                    .from("customers")
                    .update(["notes": notes])
                    .eq("id", value: appt.customerId.uuidString)
                    .execute()
            }
            
            // Refresh
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            print("[DashboardViewModel] Error updating appointment status: \(error)")
            return false
        }
    }
    
    func deleteAppointment(_ id: UUID) async -> Bool {
        guard let salonId = currentSalonId else { return false }
        
        do {
            let _: PostgrestResponse = try await supabase
                .from("appointments")
                .delete()
                .eq("id", value: id.uuidString)
                .execute()
            
            // Refresh
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            print("[DashboardViewModel] Error deleting appointment: \(error)")
            return false
        }
    }
    
    func deleteBlockedSlot(_ id: UUID) async -> Bool {
        guard let salonId = currentSalonId else { return false }
        
        do {
            let _: PostgrestResponse = try await supabase
                .from("blocked_slots")
                .delete()
                .eq("id", value: id.uuidString)
                .execute()
            
            // Refresh
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            print("[DashboardViewModel] Error deleting block slot: \(error)")
            return false
        }
    }
    
    func completeAllTodayConfirmed() async -> Bool {
        guard let salonId = currentSalonId else { return false }
        
        let todayAppts = appointments.filter { appt in
            appt.status == .confirmed
        }
        
        if todayAppts.isEmpty { return true }
        
        do {
            for appt in todayAppts {
                let _: PostgrestResponse = try await supabase
                    .from("appointments")
                    .update(["status": "completed"])
                    .eq("id", value: appt.id.uuidString)
                    .execute()
            }
            
            // Refresh
            await loadCalendarData(salonId: salonId)
            return true
        } catch {
            print("[DashboardViewModel] Error completing all: \(error)")
            return false
        }
    }
    
    func quickAddCustomer(name: String, phone: String, email: String) async -> Customer? {
        guard let salonId = currentSalonId else { return nil }
        
        do {
            struct CustInsertPayload: Encodable {
                let salon_id: UUID
                let name: String
                let phone_number: String
                let email: String
            }
            
            let payload = CustInsertPayload(salon_id: salonId, name: name, phone_number: phone, email: email)
            let newCust: Customer = try await supabase
                .from("customers")
                .insert(payload)
                .select()
                .single()
                .execute()
                .value
            
            self.customers.append(newCust)
            return newCust
        } catch {
            print("[DashboardViewModel] Error quick adding customer: \(error)")
            return nil
        }
    }
    
    // MARK: - Mock Data Generation
    
    private func generateMockData(salonId: UUID) {
        // Pre-seeded mock data if offline or local server is disconnected
        let emp1 = Employee(id: UUID(), userId: nil, salonId: salonId, name: "Minh Hieu", email: "hieu@lamynee.de", role: "owner", workingHours: nil, specialHours: nil, createdAt: Date())
        let emp2 = Employee(id: UUID(), userId: nil, salonId: salonId, name: "Anna Müller", email: "anna@lamynee.de", role: "employee", workingHours: nil, specialHours: nil, createdAt: Date())
        let emp3 = Employee(id: UUID(), userId: nil, salonId: salonId, name: "Thanh Nguyen", email: "thanh@lamynee.de", role: "employee", workingHours: nil, specialHours: nil, createdAt: Date())
        self.employees = [emp1, emp2, emp3]
        
        let svc1 = Service(id: UUID(), salonId: salonId, category: "Hair", name: "Balayage Color", price: 120.0, durationMinutes: 120, description: "Premium hair coloring", createdAt: Date())
        let svc2 = Service(id: UUID(), salonId: salonId, category: "Hair", name: "Women's Cut & Blowdry", price: 55.0, durationMinutes: 60, description: "Precision cut", createdAt: Date())
        let svc3 = Service(id: UUID(), salonId: salonId, category: "Nails", name: "Manicure & Gel Nails", price: 45.0, durationMinutes: 45, description: "Gel shellac nails", createdAt: Date())
        self.services = [svc1, svc2, svc3]
        
        let cust1 = Customer(id: UUID(), phoneNumber: "+4917612345678", name: "Sophie Schmidt", email: "sophie@gmail.com", lastVisit: nil, createdAt: Date(), whatsappPhoneNumberId: nil, salonId: salonId, language: "de", notes: "Prefers milk in her coffee. Very sensitive scalp.", isBlacklisted: false, birthday: "1994-06-12", normalizedPhone: nil, aiHandoffMode: .auto)
        let cust2 = Customer(id: UUID(), phoneNumber: "+4917687654321", name: "Lukas Weber", email: "lukas@gmail.com", lastVisit: nil, createdAt: Date(), whatsappPhoneNumberId: nil, salonId: salonId, language: "de", notes: "Only comes for cuts.", isBlacklisted: false, birthday: nil, normalizedPhone: nil, aiHandoffMode: .manual)
        self.customers = [cust1, cust2]
        
        let calendar = Calendar.current
        let baseDate = calendar.startOfDay(for: currentDate)
        
        // Block 1: 9 AM - 11 AM Balayage for Sophie on emp1
        let start1 = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: baseDate)!
        let end1 = calendar.date(bySettingHour: 11, minute: 0, second: 0, of: baseDate)!
        
        let app1 = Appointment(
            id: UUID(), salonId: salonId, customerId: cust1.id, employeeId: emp1.id,
            startTime: start1, endTime: end1, status: AppointmentStatus.confirmed, totalPrice: 120.0,
            createdAt: Date(), reminderSentAt: nil as Date?, bookingSource: BookingSource.ai,
            customerName: cust1.name, customerPhone: cust1.phoneNumber,
            services: [svc1.name], serviceIds: [svc1.id]
        )
        
        // Block 2: 10:30 AM - 11:30 AM Cut for Lukas on emp2
        let start2 = calendar.date(bySettingHour: 10, minute: 30, second: 0, of: baseDate)!
        let end2 = calendar.date(bySettingHour: 11, minute: 30, second: 0, of: baseDate)!
        
        let app2 = Appointment(
            id: UUID(), salonId: salonId, customerId: cust2.id, employeeId: emp2.id,
            startTime: start2, endTime: end2, status: AppointmentStatus.pending, totalPrice: 55.0,
            createdAt: Date(), reminderSentAt: nil as Date?, bookingSource: BookingSource.customerBooking,
            customerName: cust2.name, customerPhone: cust2.phoneNumber,
            services: [svc2.name], serviceIds: [svc2.id]
        )
        
        // Block 3: Lunch block for Anna (emp2) 12 PM - 1 PM
        let start3 = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: baseDate)!
        let end3 = calendar.date(bySettingHour: 13, minute: 0, second: 0, of: baseDate)!
        let block1 = BlockedSlot(id: UUID(), salonId: salonId, employeeId: emp2.id, startTime: start3, endTime: end3, reason: "Lunch Break", createdAt: Date(), employeeName: emp2.name)
        
        // Block 4: Salon Closed exception overlay (for Thanh - emp3) 1 PM - 3 PM
        let start4 = calendar.date(bySettingHour: 13, minute: 0, second: 0, of: baseDate)!
        let end4 = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: baseDate)!
        let block2 = BlockedSlot(id: UUID(), salonId: salonId, employeeId: emp3.id, startTime: start4, endTime: end4, reason: "Dentist Appointment", createdAt: Date(), employeeName: emp3.name)
        
        self.appointments = [app1, app2]
        self.blockedSlots = [block1, block2]
    }
}
