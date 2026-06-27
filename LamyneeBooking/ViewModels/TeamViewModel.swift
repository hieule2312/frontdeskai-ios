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
            let payload = CreateEmployeePayload(
                salonId: salonId,
                name: formName.trimmingCharacters(in: .whitespaces),
                email: formEmail.isEmpty ? nil : formEmail.trimmingCharacters(in: .whitespaces),
                role: formRole,
                workingHours: formWorkingHours
            )

            if let editing = selectedEmployee {
                _ = try await apiService.updateEmployee(id: editing.id, payload: payload)
            } else {
                _ = try await apiService.createEmployee(payload)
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
            try await apiService.deleteEmployee(id: employee.id)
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
