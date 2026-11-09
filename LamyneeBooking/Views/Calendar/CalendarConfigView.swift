import SwiftUI

struct CalendarConfigView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @Environment(\.dismiss) var dismiss
    
    @State private var bufferTime: Int = 15
    @State private var leadTimeHours: Int = 2
    @State private var maxAdvanceDays: Int = 30
    @State private var multiEmployeeEnabled: Bool = false
    @State private var categoryBufferMinutes: Int = 15
    @State private var isLoading = false
    @State private var hasLoadedConfig = false
    @State private var isSaving = false
    @State private var saveError: String? = nil
    
    private let apiService = LamyneeAPIService.shared
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        // Buffer Time
                        configCard(title: "settings.bufferTime".localized, icon: "clock.fill", color: Color(hex: "6A9DA0")) {
                            Stepper(value: $bufferTime, in: 0...60, step: 5) {
                                Text("\(bufferTime) min")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.appForeground)
                            }
                            Text("Time between consecutive appointments")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Color.slate400)
                        }
                        
                        // Lead Time
                        configCard(title: "settings.leadTime".localized, icon: "hourglass", color: Color(hex: "E8A838")) {
                            Stepper(value: $leadTimeHours, in: 0...48, step: 1) {
                                Text("\(leadTimeHours) hours")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.appForeground)
                            }
                            Text("Minimum time before a booking can be made")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Color.slate400)
                        }
                        
                        // Max Advance
                        configCard(title: "settings.maxAdvance".localized, icon: "calendar", color: Color(hex: "7A9E87")) {
                            Stepper(value: $maxAdvanceDays, in: 1...365, step: 7) {
                                Text("\(maxAdvanceDays) days")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.appForeground)
                            }
                            Text("How far in advance customers can book")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Color.slate400)
                        }
                        
                        // Multi-Employee
                        configCard(title: "settings.multiEmployee".localized, icon: "person.2.fill", color: Color(hex: "9B7EA6")) {
                            Toggle(isOn: $multiEmployeeEnabled) {
                                Text("Enable multi-employee booking")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.appForeground)
                            }
                            .tint(Color.appPrimary)
                            
                            if multiEmployeeEnabled {
                                Stepper(value: $categoryBufferMinutes, in: 0...120, step: 5) {
                                    Text("Category buffer: \(categoryBufferMinutes) min")
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundColor(.appForeground)
                                }
                            }
                        }
                        
                        if let error = saveError {
                            Text(error)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.red)
                                .padding()
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("settings.calendarConfig".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("common.cancel".localized) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await saveConfig() }
                    } label: {
                        if isSaving {
                            ProgressView().scaleEffect(0.8)
                        } else {
                            Text("common.save".localized).bold()
                        }
                    }
                    .disabled(isSaving || isLoading || !hasLoadedConfig)
                }
            }
            .task { await loadConfig() }
        }
    }
    
    @ViewBuilder
    private func configCard(title: String, icon: String, color: Color, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(color.opacity(0.12))
                        .frame(width: 32, height: 32)
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(color)
                }
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.appForeground)
            }
            
            content()
        }
        .padding(16)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
    }
    
    private func loadConfig() async {
        guard let salonId = authViewModel.selectedSalon?.id else { return }
        isLoading = true
        hasLoadedConfig = false
        saveError = nil
        do {
            let config = try await apiService.fetchSalonConfig(salonId: salonId)
            bufferTime = config.bufferTimeMinutes ?? 15
            leadTimeHours = config.minBookingLeadTimeHours ?? 2
            maxAdvanceDays = config.maxBookingAdvanceDays ?? 30
            multiEmployeeEnabled = config.multiEmployeeEnabled ?? false
            categoryBufferMinutes = config.categoryBufferMinutes ?? 15
            hasLoadedConfig = true
        } catch {
            saveError = error.localizedDescription
            // Use salon defaults
            if let salon = authViewModel.selectedSalon {
                bufferTime = salon.bufferTimeMinutes
                leadTimeHours = salon.minBookingLeadTimeHours
                maxAdvanceDays = salon.maxBookingAdvanceDays
            }
        }
        isLoading = false
    }
    
    private func saveConfig() async {
        guard !isSaving, hasLoadedConfig, authViewModel.isOwnerOrAdmin, let salonId = authViewModel.selectedSalon?.id else { return }
        isSaving = true
        saveError = nil
        do {
            let config = SalonConfig(
                salonId: salonId,
                multiEmployeeEnabled: multiEmployeeEnabled,
                categoryBufferMinutes: categoryBufferMinutes,
                bufferTimeMinutes: bufferTime,
                minBookingLeadTimeHours: leadTimeHours,
                maxBookingAdvanceDays: maxAdvanceDays
            )
            _ = try await apiService.updateSalonConfig(salonId: salonId, config: config)
            dismiss()
        } catch {
            saveError = "Failed to save: \(error.localizedDescription)"
        }
        isSaving = false
    }
}
