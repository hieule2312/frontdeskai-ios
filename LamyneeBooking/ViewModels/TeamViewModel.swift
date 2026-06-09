import Foundation
import SwiftUI
import Supabase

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

    private let supabase = SupabaseService.shared.client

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
            let fetched: [Employee] = try await supabase
                .from("employees")
                .select()
                .eq("salon_id", value: salonId.uuidString)
                .neq("role", value: "admin")
                .order("name", ascending: true)
                .execute()
                .value
            employees = fetched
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
                try await supabase
                    .from("employees")
                    .update(payload)
                    .eq("id", value: editing.id.uuidString)
                    .execute()
            } else {
                try await supabase
                    .from("employees")
                    .insert(payload)
                    .execute()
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
            try await supabase
                .from("employees")
                .delete()
                .eq("id", value: employee.id.uuidString)
                .execute()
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
