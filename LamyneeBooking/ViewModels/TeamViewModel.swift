import Foundation
import SwiftUI

@MainActor
class TeamViewModel: ObservableObject {
    @Published var employees: [Employee] = []
    @Published var isLoading = false
    @Published var loadError: String? = nil
    @Published var selectedEmployee: Employee? = nil
    @Published var isAddSheetOpen = false
    @Published var isSavingForm = false
    @Published var formError: String? = nil
    @Published var deleteConfirmId: UUID? = nil

    // Form fields for add/edit
    @Published var formName = ""
    @Published var formEmail = ""
    @Published var formRole = "employee"
    // Working hours: key = "monday" … "sunday", value = OpeningPeriod
    @Published var formWorkingHours: [String: OpeningPeriod] = defaultHours()

    private let apiService = LamyneeAPIService.shared

    static func defaultHours() -> [String: OpeningPeriod] {
        let weekdays = ["monday","tuesday","wednesday","thursday","friday"]
        let weekend = ["saturday","sunday"]
        var h: [String: OpeningPeriod] = [:]
        for d in weekdays { h[d] = OpeningPeriod(open: "09:00", close: "18:00", closed: false) }
        for d in weekend { h[d] = OpeningPeriod(open: "09:00", close: "18:00", closed: true) }
        return h
    }

    func load(salonId: UUID) async {
        isLoading = true
        loadError = nil
        do {
            let fetched = try await apiService.fetchEmployees(salonId: salonId)
            employees = fetched.filter { $0.role != "admin" }.sorted { $0.name < $1.name }
        } catch {
            loadError = error.localizedDescription
        }
        isLoading = false
    }

    func saveForm(salonId: UUID) async {
        guard !formName.trimmingCharacters(in: .whitespaces).isEmpty else {
            formError = "Name is required."; return
        }
        isSavingForm = true
        formError = nil

        do {
            struct Payload: Encodable {
                let salon_id: String
                let name: String
                let email: String?
                let role: String
                let working_hours: [String: OpeningPeriod]
            }
            let payload = Payload(
                salon_id: salonId.uuidString,
                name: formName.trimmingCharacters(in: .whitespaces),
                email: formEmail.isEmpty ? nil : formEmail.trimmingCharacters(in: .whitespaces),
                role: formRole,
                working_hours: formWorkingHours
            )

            if let editing = selectedEmployee {
                // Note: Employee update and insert will need to be implemented in LamyneeAPIService
                print("Employee save functionality not yet implemented in LamyneeAPIService")
            } else {
                // Note: Employee insert will need to be implemented in LamyneeAPIService
                print("Employee insert functionality not yet implemented in LamyneeAPIService")
            }
            await load(salonId: salonId)
            isAddSheetOpen = false
            selectedEmployee = nil
            clearForm()
        } catch {
            formError = error.localizedDescription
        }
        isSavingForm = false
    }

    func deleteEmployee(_ employee: Employee, salonId: UUID) async {
        do {
            // Note: Employee deletion will need to be implemented in LamyneeAPIService
            print("Employee deletion functionality not yet implemented in LamyneeAPIService")
            employees.removeAll { $0.id == employee.id }
        } catch {
            loadError = error.localizedDescription
        }
    }

    func openEditSheet(_ employee: Employee) {
        selectedEmployee = employee
        formName = employee.name
        formEmail = employee.email ?? ""
        formRole = employee.role
        formWorkingHours = employee.workingHours ?? TeamViewModel.defaultHours()
        isAddSheetOpen = true
    }

    func openAddSheet() {
        selectedEmployee = nil
        clearForm()
        isAddSheetOpen = true
    }

    func clearForm() {
        formName = ""; formEmail = ""; formRole = "employee"
        formWorkingHours = TeamViewModel.defaultHours()
        formError = nil
    }
}
