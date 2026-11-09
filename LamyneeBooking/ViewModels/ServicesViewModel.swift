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
    @Published var formSalePrice = ""
    @Published var formDuration = ""
    @Published var formDescription = ""
    @Published var formEmployeeIds: [UUID] = []
    @Published var isSavingForm = false
    @Published var formError: String? = nil

    private let apiService = LamyneeAPIService.shared
    private var creationRequestID = UUID()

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
        
        let salePrice: Double? = formSalePrice.isEmpty ? nil : Double(formSalePrice)
        
        isSavingForm = true
        formError = nil

        do {
            let payload = CreateServicePayload(
                salonId: salonId,
                name: formName.trimmingCharacters(in: .whitespaces),
                category: formCategory.trimmingCharacters(in: .whitespaces).isEmpty ? "General" : formCategory.trimmingCharacters(in: .whitespaces),
                price: price,
                salePrice: salePrice,
                durationMinutes: duration,
                description: formDescription.isEmpty ? nil : formDescription,
                employeeIds: formEmployeeIds.isEmpty ? nil : formEmployeeIds,
                id: selectedService == nil ? creationRequestID : nil
            )

            if let editing = selectedService {
                _ = try await apiService.updateService(id: editing.id, payload: payload)
            } else {
                _ = try await apiService.createService(payload)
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
            try await apiService.deleteService(id: service.id)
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
        formSalePrice = service.salePrice.map { String($0) } ?? ""
        formDuration = String(service.durationMinutes)
        formDescription = service.description ?? ""
        formEmployeeIds = service.employeeIds ?? []
        isAddSheetOpen = true
    }

    func openAddSheet() {
        selectedService = nil
        clearForm()
        isAddSheetOpen = true
    }

    func clearForm() {
        creationRequestID = UUID()
        formName = ""; formCategory = ""; formPrice = ""; formSalePrice = ""
        formDuration = ""; formDescription = ""; formEmployeeIds = []
        formError = nil
    }
}
