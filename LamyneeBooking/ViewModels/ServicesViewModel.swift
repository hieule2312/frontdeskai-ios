import Foundation
import SwiftUI
import Supabase

@MainActor
class ServicesViewModel: ObservableObject {
    @Published var services: [Service] = []
    @Published var isLoading = false
    @Published var loadError: String? = nil
    @Published var selectedService: Service? = nil
    @Published var isAddSheetOpen = false

    // Form fields for add/edit sheet
    @Published var formName = ""
    @Published var formCategory = ""
    @Published var formPrice = ""
    @Published var formDuration = ""
    @Published var formDescription = ""
    @Published var isSavingForm = false
    @Published var formError: String? = nil

    private let supabase = SupabaseService.shared.client

    var grouped: [(category: String, services: [Service])] {
        let dict = Dictionary(grouping: services, by: { $0.category })
        return dict.keys.sorted().map { cat in (category: cat, services: dict[cat]!) }
    }

    func load(salonId: UUID) async {
        isLoading = true
        loadError = nil
        do {
            let fetched: [Service] = try await supabase
                .from("services")
                .select()
                .eq("salon_id", value: salonId.uuidString)
                .order("category", ascending: true)
                .order("name", ascending: true)
                .execute()
                .value
            services = fetched
        } catch {
            loadError = error.localizedDescription
        }
        isLoading = false
    }

    func saveForm(salonId: UUID) async {
        guard !formName.trimmingCharacters(in: .whitespaces).isEmpty,
              let price = Double(formPrice),
              let duration = Int(formDuration) else {
            formError = "Please fill in all required fields correctly."
            return
        }
        isSavingForm = true
        formError = nil

        do {
            struct Payload: Encodable {
                let salon_id: String
                let name: String
                let category: String
                let price: Double
                let duration_minutes: Int
                let description: String?
            }
            let payload = Payload(
                salon_id: salonId.uuidString,
                name: formName.trimmingCharacters(in: .whitespaces),
                category: formCategory.trimmingCharacters(in: .whitespaces).isEmpty ? "General" : formCategory.trimmingCharacters(in: .whitespaces),
                price: price,
                duration_minutes: duration,
                description: formDescription.isEmpty ? nil : formDescription
            )

            if let editing = selectedService {
                try await supabase
                    .from("services")
                    .update(payload)
                    .eq("id", value: editing.id.uuidString)
                    .execute()
            } else {
                try await supabase
                    .from("services")
                    .insert(payload)
                    .execute()
            }
            await load(salonId: salonId)
            isAddSheetOpen = false
            selectedService = nil
            clearForm()
        } catch {
            formError = error.localizedDescription
        }
        isSavingForm = false
    }

    func deleteService(_ service: Service, salonId: UUID) async {
        do {
            try await supabase
                .from("services")
                .delete()
                .eq("id", value: service.id.uuidString)
                .execute()
            services.removeAll { $0.id == service.id }
        } catch {
            loadError = error.localizedDescription
        }
    }

    func openEditSheet(_ service: Service) {
        selectedService = service
        formName = service.name
        formCategory = service.category
        formPrice = String(service.price)
        formDuration = String(service.durationMinutes)
        formDescription = service.description ?? ""
        isAddSheetOpen = true
    }

    func openAddSheet() {
        selectedService = nil
        clearForm()
        isAddSheetOpen = true
    }

    func clearForm() {
        formName = ""; formCategory = ""; formPrice = ""; formDuration = ""; formDescription = ""
        formError = nil
    }
}
