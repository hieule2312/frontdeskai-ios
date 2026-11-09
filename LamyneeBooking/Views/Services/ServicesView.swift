import SwiftUI

struct ServicesView: View {
    @StateObject private var viewModel = ServicesViewModel()
    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var pendingDelete: Service?
    @State private var searchText = ""

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()

            if viewModel.isLoading {
                ProgressView().tint(Color.appPrimary).scaleEffect(1.2)
            } else if viewModel.services.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "scissors").font(.system(size: 48)).foregroundColor(Color.appAccent.opacity(0.3))
                    Text("No services yet").font(.system(size: 16, weight: .bold)).foregroundColor(Color.slate400)
                    Text("Tap + to add your first service").font(.system(size: 13)).foregroundColor(Color.slate400)
                }
            } else {
                List {
                    Group {
                        ForEach(viewModel.grouped, id: \.category) { group in
                            Section {
                                ForEach(group.services.filter { searchText.isEmpty || $0.name.localizedCaseInsensitiveContains(searchText) || $0.category.localizedCaseInsensitiveContains(searchText) }) { service in
                                    ServiceCard(service: service)
                                        .onTapGesture { viewModel.openEditSheet(service) }
                                        .listRowBackground(Color.clear)
                                        .listRowSeparator(.hidden)
                                        .swipeActions(allowsFullSwipe: false) {
                                            Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = service }
                                            Button("Edit", systemImage: "pencil") { viewModel.openEditSheet(service) }.tint(.appPrimary)
                                        }
                                        .contextMenu {
                                            Button("Edit", systemImage: "pencil") { viewModel.openEditSheet(service) }
                                            Button("Duplicate", systemImage: "plus.square.on.square") { viewModel.openEditSheet(service); viewModel.selectedService = nil; viewModel.formName += " (copy)" }
                                            Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = service }
                                        }
                                }
                            } header: {
                                // Category section header — matches web: text-xs font-semibold text-gray-400 uppercase
                                HStack {
                                    Text(group.category.uppercased())
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(Color.slate400)
                                        .tracking(1)
                                    Spacer()
                                    Text("\(group.services.count)")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(Color.slate400)
                                }
                                .padding(.horizontal, 20)
                                .padding(.vertical, 8)
                                .background(Color.appBackground)
                            }
                        }
                        Spacer(minLength: 40)
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Search services")
        .modernSearch()
        .refreshable { if let id = authViewModel.selectedSalon?.id { await viewModel.load(salonId: id) } }
        .confirmationDialog("Delete this service?", isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), titleVisibility: .visible) {
            if let service = pendingDelete {
                Button("Delete", role: .destructive) {
                    if let id = authViewModel.selectedSalon?.id { Task { await viewModel.deleteService(service, salonId: id) } }
                }
            }
        }
        .navigationTitle("Services")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { viewModel.openAddSheet() } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.appPrimary)
                        .frame(width: 36, height: 36)
                        .background(Color.appMuted)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .onAppear {
            if let salon = authViewModel.selectedSalon, viewModel.services.isEmpty {
                Task { await viewModel.load(salonId: salon.id) }
            }
        }
        .sheet(isPresented: $viewModel.isAddSheetOpen) {
            ServiceFormSheet(viewModel: viewModel, salonId: authViewModel.selectedSalon?.id)
        }
    }
}

// MARK: - Service Card
// Left category color bar + name + category chip + duration + price
struct ServiceCard: View {
    let service: Service
    private var catColor: Color { CategoryColorPalette.color(for: service.category) }

    var body: some View {
        HStack(spacing: 0) {
            // Left category indicator bar — matches web exactly
            Rectangle()
                .fill(catColor)
                .frame(width: 4)
                .clipShape(RoundedRectangle(cornerRadius: 3))

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(service.name)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color.slate900)

                        // Category chip — bg-X/10 text-X-600
                        Text(service.category)
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(catColor.opacity(0.12))
                            .foregroundColor(catColor)
                            .clipShape(Capsule())
                    }
                    Spacer()
                    // Price with sale support
                    VStack(alignment: .trailing, spacing: 2) {
                        if service.isOnSale {
                            Text(String(format: "€%.2f", service.price))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Color.slate400)
                                .strikethrough()
                            Text(String(format: "€%.2f", service.effectivePrice))
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(Color.badgeEmeraldText)
                        } else {
                            Text(String(format: "€%.2f", service.price))
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.appPrimary)
                        }
                    }
                }

                // Duration
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                        .font(.system(size: 11))
                        .foregroundColor(Color.slate400)
                    Text("\(service.durationMinutes) min")
                        .font(.system(size: 12))
                        .foregroundColor(Color.slate500)

                    if let desc = service.description, !desc.isEmpty {
                        Text("·")
                            .foregroundColor(Color.slate300)
                        Text(desc)
                            .font(.system(size: 12))
                            .foregroundColor(Color.slate400)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
        }
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.03), radius: 5, x: 0, y: 2)
    }
}

// MARK: - Service Form Sheet
struct ServiceFormSheet: View {
    @ObservedObject var viewModel: ServicesViewModel
    let salonId: UUID?
    @Environment(\.dismiss) private var dismiss

    var isEditing: Bool { viewModel.selectedService != nil }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {

                        // Form card
                        VStack(spacing: 0) {
                            FormRow(icon: "tag.fill", label: "Name", placeholder: "e.g. Haircut") {
                                TextField("Service name", text: $viewModel.formName)
                                    .font(.system(size: 15))
                                    .foregroundColor(.appForeground)
                            }
                            Divider().background(Color.appBorder).padding(.leading, 44)
                            FormRow(icon: "folder.fill", label: "Category", placeholder: "e.g. Hair") {
                                TextField("Category", text: $viewModel.formCategory)
                                    .font(.system(size: 15))
                                    .foregroundColor(.appForeground)
                            }
                            Divider().background(Color.appBorder).padding(.leading, 44)
                            FormRow(icon: "eurosign.circle.fill", label: "Price", placeholder: "0.00") {
                                TextField("Price", text: $viewModel.formPrice)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 15))
                                    .foregroundColor(.appForeground)
                            }
                            Divider().background(Color.appBorder).padding(.leading, 44)
                            FormRow(icon: "tag.fill", label: "Sale Price (optional)", placeholder: "Leave empty for no sale") {
                                TextField("Sale price", text: $viewModel.formSalePrice)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 15))
                                    .foregroundColor(.appForeground)
                            }
                            Divider().background(Color.appBorder).padding(.leading, 44)
                            FormRow(icon: "clock.fill", label: "Duration (min)", placeholder: "45") {
                                TextField("Minutes", text: $viewModel.formDuration)
                                    .keyboardType(.numberPad)
                                    .font(.system(size: 15))
                                    .foregroundColor(.appForeground)
                            }
                            Divider().background(Color.appBorder).padding(.leading, 44)
                            FormRow(icon: "text.alignleft", label: "Description", placeholder: "Optional") {
                                TextField("Optional description", text: $viewModel.formDescription)
                                    .font(.system(size: 15))
                                    .foregroundColor(.appForeground)
                            }
                        }
                        .background(Color.appCard)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))

                        if let err = viewModel.formError {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.badgeRoseText)
                                Text(err).font(.system(size: 13)).foregroundColor(.badgeRoseText)
                            }
                            .padding(14)
                            .background(Color.badgeRoseBg)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }

                        // Save button
                        Button {
                            if let salonId = salonId {
                                Task { await viewModel.saveForm(salonId: salonId) }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if viewModel.isSavingForm {
                                    ProgressView().tint(.white).scaleEffect(0.8)
                                } else {
                                    Image(systemName: isEditing ? "checkmark.circle.fill" : "plus.circle.fill")
                                }
                                Text(isEditing ? "Save Changes" : "Add Service")
                                    .font(.system(size: 16, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(Color.appPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .shadow(color: Color.appPrimary.opacity(0.25), radius: 8, x: 0, y: 4)
                        }
                        .disabled(viewModel.isSavingForm)
                    }
                    .padding(16)
                }
            }
            .navigationTitle(isEditing ? "Edit Service" : "Add Service")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { viewModel.isAddSheetOpen = false; viewModel.clearForm() }
                        .foregroundColor(Color.slate500)
                }
            }
        }
    }
}

// MARK: - Form Row helper
struct FormRow<Content: View>: View {
    let icon: String
    let label: String
    let placeholder: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(Color.slate400)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(Color.slate400)
                    .textCase(.uppercase)
                    .tracking(0.5)
                content()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
