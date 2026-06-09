import Foundation
import SwiftUI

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

    private let apiService = LamyneeAPIService.shared

    var grouped: [(category: String, services: [Service])] {
        let dict = Dictionary(grouping: services, by: { $0.category })
        return dict.keys.sorted().map { cat in (category: cat, services: dict[cat]!) }
    }

    func load(salonId: UUID) async {
        isLoading = true
        loadError = nil
        do {
            let fetched = try await apiService.fetchServices(salonId: salonId)
            services = fetched.sorted { $0.category == $1.category ? $0.name < $1.name : $0.category < $1.category }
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
                // Note: Service update and insert will need to be implemented in LamyneeAPIService
                print("Service save functionality not yet implemented in LamyneeAPIService")
            } else {
                // Note: Service insert will need to be implemented in LamyneeAPIService
                print("Service insert functionality not yet implemented in LamyneeAPIService")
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
            // Note: Service deletion will need to be implemented in LamyneeAPIService
            print("Service deletion functionality not yet implemented in LamyneeAPIService")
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
