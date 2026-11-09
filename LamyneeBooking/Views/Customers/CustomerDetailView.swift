import SwiftUI

struct CustomerDetailView: View {
    let row: CustomerRow
    @ObservedObject var viewModel: CustomersViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var editingName: String = ""
    @State private var editingPhone: String = ""
    @State private var editingEmail: String = ""
    @State private var editingBirthday: String = ""
    @State private var editingNotes: String = ""
    @State private var activeField: String? = nil
    @State private var isSaving = false
    @State private var appointmentHistory: [CustomerAppointmentRecord] = []
    @State private var isLoadingHistory = false

    var current: CustomerRow { viewModel.rows.first(where: { $0.id == row.id }) ?? row }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 0) {

                        // ── Profile header ─────────────────────────────────
                        VStack(spacing: 12) {
                            let pair = AvatarColorPalette.pair(for: row.id.uuidString)
                            ZStack {
                                Circle().fill(pair.bg).frame(width: 72, height: 72)
                                Text(initials(current.name))
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundColor(pair.fg)
                            }
                            Text(current.name)
                                .font(.system(size: 20, weight: .black))
                                .foregroundColor(.appForeground)
                            Text(current.phoneNumber)
                                .font(.system(size: 13))
                                .foregroundColor(Color.slate400)
                        }
                        .padding(.vertical, 24)

                        // ── Quick stats row ────────────────────────────────
                        HStack(spacing: 12) {
                            QuickStat(label: "Visits", value: "\(current.totalVisits)")
                            QuickStat(label: "Spend", value: String(format: "€%.0f", current.totalSpend))
                            QuickStat(label: "No-shows", value: "\(current.noShows)")
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)

                        // ── Churn risk banner ──────────────────────────────
                        HStack(spacing: 8) {
                            Text(current.churnRisk.dot)
                            Text("Churn Risk: \(current.churnRisk.rawValue.capitalized)")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(current.churnRisk.fgColor)
                            Spacer()
                            if let svc = current.preferredService {
                                HStack(spacing: 4) {
                                    Image(systemName: "star.fill").font(.system(size: 10))
                                    Text(svc).font(.system(size: 11, weight: .semibold))
                                }
                                .foregroundColor(Color.badgeAmberText)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(current.churnRisk.bgColor)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                        // ── Editable fields ────────────────────────────────
                        sectionCard {
                            InlineEditField(icon: "person.fill", label: "Name", value: current.name, activeField: $activeField, fieldKey: "name") { val in
                                await viewModel.updateField(row.id, field: "name", value: val)
                            }
                            Divider().background(Color.appBorder).padding(.leading, 44)
                            InlineEditField(icon: "phone.fill", label: "Phone", value: current.phoneNumber, activeField: $activeField, fieldKey: "phone_number") { val in
                                await viewModel.updateField(row.id, field: "phone_number", value: val)
                            }
                            if let email = current.email {
                                Divider().background(Color.appBorder).padding(.leading, 44)
                                InlineEditField(icon: "envelope.fill", label: "Email", value: email, activeField: $activeField, fieldKey: "email") { val in
                                    await viewModel.updateField(row.id, field: "email", value: val)
                                }
                            }
                            if let bday = current.birthday {
                                Divider().background(Color.appBorder).padding(.leading, 44)
                                InlineEditField(icon: "birthday.cake.fill", label: "Birthday", value: bday, activeField: $activeField, fieldKey: "birthday") { val in
                                    await viewModel.updateField(row.id, field: "birthday", value: val)
                                }
                            }
                            Divider().background(Color.appBorder).padding(.leading, 44)
                            InlineEditField(icon: "note.text", label: "Notes", value: current.notes ?? "", placeholder: "Add notes…", activeField: $activeField, fieldKey: "notes") { val in
                                await viewModel.updateField(row.id, field: "notes", value: val)
                            }
                        }

                        // ── AI + Blacklist toggles ─────────────────────────
                        sectionCard {
                            HStack(spacing: 14) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8).fill(Color.badgeEmeraldBg).frame(width: 32, height: 32)
                                    Image(systemName: "cpu.fill").font(.system(size: 13)).foregroundColor(Color.badgeEmeraldText)
                                }
                                Text("AI Auto-Pilot")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.appForeground)
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { current.aiHandoffMode == .auto },
                                    set: { _ in Task { await viewModel.toggleHandoff(current) } }
                                ))
                                .tint(Color.appPrimary)
                                .labelsHidden()
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)

                            Divider().background(Color.appBorder).padding(.leading, 56)

                            HStack(spacing: 14) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8).fill(Color.badgeRoseBg).frame(width: 32, height: 32)
                                    Image(systemName: "slash.circle.fill").font(.system(size: 13)).foregroundColor(Color.badgeRoseText)
                                }
                                Text("Blacklisted")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.appForeground)
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { current.isBlacklisted },
                                    set: { _ in Task { await viewModel.toggleBlacklist(current) } }
                                ))
                                .tint(Color.badgeRoseText)
                                .labelsHidden()
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }

                        // ── Appointment History ──────────────────────────────
                        sectionCard {
                            HStack(spacing: 10) {
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.appPrimary)
                                Text("customers.detail.history".localized)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.appForeground)
                                Spacer()
                                if isLoadingHistory {
                                    ProgressView().scaleEffect(0.7)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            
                            if appointmentHistory.isEmpty && !isLoadingHistory {
                                Text("No appointment history")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(Color.slate400)
                                    .padding(.horizontal, 16)
                                    .padding(.bottom, 12)
                            } else {
                                ForEach(appointmentHistory.prefix(10)) { appt in
                                    Divider().background(Color.appBorder).padding(.leading, 16)
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(appt.services.map { $0.name }.joined(separator: ", "))
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundColor(.appForeground)
                                                .lineLimit(1)
                                            Text(formatAppointmentDate(appt.startTime))
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundColor(Color.slate400)
                                        }
                                        Spacer()
                                        VStack(alignment: .trailing, spacing: 2) {
                                            Text(String(format: "€%.0f", appt.totalPrice))
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(.appForeground)
                                            Text(appt.status.capitalized)
                                                .font(.system(size: 10, weight: .bold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(statusColor(appt.status).opacity(0.12))
                                                .foregroundColor(statusColor(appt.status))
                                                .clipShape(Capsule())
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                }
                            }
                        }
                        .padding(.bottom, 40)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") { dismiss() }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.appPrimary)
                }
            }
            .task {
                await loadAppointmentHistory()
            }
        }
    }
    
    private func loadAppointmentHistory() async {
        isLoadingHistory = true
        if let detail = try? await LamyneeAPIService.shared.fetchCustomerDetail(id: row.id) {
            appointmentHistory = detail.appointments
        }
        isLoadingHistory = false
    }
    
    private func formatAppointmentDate(_ dateStr: String) -> String {
        let isoFmt = ISO8601DateFormatter()
        isoFmt.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = isoFmt.date(from: dateStr) ?? ISO8601DateFormatter().date(from: dateStr) else {
            return dateStr
        }
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short
        return df.string(from: date)
    }
    
    private func statusColor(_ status: String) -> Color {
        switch status {
        case "completed": return Color.badgeEmeraldText
        case "confirmed": return Color.badgeEmeraldText
        case "cancelled": return Color.badgeRoseText
        case "no_show": return Color.slate500
        case "pending": return Color.badgeAmberText
        default: return Color.slate400
        }
    }

    @ViewBuilder
    private func sectionCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
    }

    private func initials(_ name: String) -> String {
        let parts = name.split(separator: " ")
        if parts.count >= 2 { return (String(parts[0].prefix(1)) + String(parts[1].prefix(1))).uppercased() }
        return String(name.prefix(2)).uppercased()
    }
}

// MARK: - Quick Stat pill
struct QuickStat: View {
    let label: String
    let value: String
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.appForeground)
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(Color.slate400)
                .textCase(.uppercase)
                .tracking(0.5)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color.appCard)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.appBorder, lineWidth: 1))
    }
}

// MARK: - Inline Edit Field
// Matches web InlineField component exactly
struct InlineEditField: View {
    let icon: String
    let label: String
    let value: String
    var placeholder: String = ""
    @Binding var activeField: String?
    let fieldKey: String
    let onSave: (String) async -> Void

    @State private var draft = ""
    @State private var isSaving = false

    private var isEditing: Bool { activeField == fieldKey }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.slate100)
                    .frame(width: 28, height: 28)
                Image(systemName: icon)
                    .font(.system(size: 12))
                    .foregroundColor(Color.slate400)
            }
            .padding(.top, 2)

            VStack(alignment: .leading, spacing: 3) {
                Text(label.uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Color.slate400)
                    .tracking(0.8)

                if isEditing {
                    HStack(spacing: 6) {
                        TextField(placeholder.isEmpty ? label : placeholder, text: $draft)
                            .font(.system(size: 14))
                            .foregroundColor(.appForeground)

                        // Save
                        Button {
                            Task {
                                isSaving = true
                                await onSave(draft)
                                isSaving = false
                                activeField = nil
                            }
                        } label: {
                            Image(systemName: isSaving ? "hourglass" : "checkmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 28, height: 28)
                                .background(Color.appPrimary)
                                .clipShape(Circle())
                        }
                        .disabled(isSaving)

                        // Cancel
                        Button {
                            draft = value
                            activeField = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Color.slate400)
                                .frame(width: 28, height: 28)
                                .background(Color.slate100)
                                .clipShape(Circle())
                        }
                    }
                } else {
                    HStack {
                        Text(value.isEmpty ? (placeholder.isEmpty ? "—" : placeholder) : value)
                            .font(.system(size: 14))
                            .foregroundColor(value.isEmpty ? Color.slate300 : .appForeground)
                        Spacer()
                        // Edit pencil (shows on hover / always visible for touch)
                        Button {
                            draft = value
                            activeField = fieldKey
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 11))
                                .foregroundColor(Color.slate400)
                                .frame(width: 28, height: 28)
                                .background(Color.slate50)
                                .clipShape(Circle())
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
