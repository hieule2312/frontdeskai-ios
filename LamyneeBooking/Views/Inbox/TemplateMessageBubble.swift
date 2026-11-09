import SwiftUI

struct TemplateMessageBubble: View {
    let message: Message

    static func templateName(_ content: String) -> String? {
        guard let match = content.range(of: #"^\[Template:\s*(\w+)\]$"#, options: .regularExpression) else { return nil }
        return String(content[match]).replacingOccurrences(of: #"^\[Template:\s*|\]$"#, with: "", options: .regularExpression).lowercased()
    }

    var body: some View {
        let name = Self.templateName(message.content) ?? "notification"
        let confirmed = name == "confirm"
        let cancelled = name == "cancel"
        let tint: Color = confirmed ? .statusCompleted : cancelled ? .statusNoShow : .slate500
        HStack {
            Spacer(minLength: 48)
            VStack(alignment: .leading, spacing: 0) {
                Label((confirmed ? "Booking confirmed" : cancelled ? "Booking cancelled" : "Booking notification").localized, systemImage: confirmed ? "checkmark.circle" : cancelled ? "xmark.circle" : "bell")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(tint)
                VStack(alignment: .leading, spacing: 8) {
                    Text(confirmed ? "An appointment confirmation was sent to this customer." : cancelled ? "An appointment cancellation was sent to this customer." : "An automated booking notification was sent to this customer.")
                        .font(.subheadline)
                    Text(message.createdAt, format: .dateTime.hour().minute())
                        .font(.caption2)
                        .foregroundStyle(Color.slate400)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(16)
            }
            .background(tint.opacity(0.08))
            .foregroundStyle(tint)
            .clipShape(RoundedRectangle(cornerRadius: BrandRadius.large))
            .overlay(RoundedRectangle(cornerRadius: BrandRadius.large).stroke(tint.opacity(0.2)))
            .contextMenu { Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = message.content } }
        }
    }
}
