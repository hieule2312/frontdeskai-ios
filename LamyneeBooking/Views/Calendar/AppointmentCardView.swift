import SwiftUI

struct AppointmentTimeCard: View {
    let appt: Appointment
    let startHour: Int
    let ppm: CGFloat
    let columnWidth: CGFloat
    var unavailable = false
    @State private var pulse = false

    var body: some View {
        let height = max(appt.endTime.timeIntervalSince(appt.startTime) / 60 * ppm, 40)
        let border = appt.bookingGroupId.map { EmployeeColorPalette.color(for: $0) } ?? (unavailable ? Color.badgeAmberText : appt.status.borderColor)
        VStack(alignment: .leading, spacing: 2) {
            Label("\(appt.startTime.formatted(date: .omitted, time: .shortened)) – \(appt.endTime.formatted(date: .omitted, time: .shortened))", systemImage: "clock")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Color.slate500)
                .lineLimit(1)
            HStack(spacing: 3) {
                Text(appt.customerName ?? "Walk-in").font(.system(size: 11, weight: .black)).lineLimit(1)
                if unavailable { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.badgeAmberText) }
                if appt.bookingGroupId != nil { Image(systemName: "link").foregroundStyle(border) }
                if appt.customerIsBlacklisted { Text("B").bold().foregroundStyle(Color.statusNoShow) }
            }
            .font(.system(size: 9))
            .foregroundStyle(Color.slate900)
            if let services = appt.services {
                ForEach(Array(services.enumerated()), id: \.offset) { index, service in
                    HStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(CategoryColorPalette.color(for: appt.serviceCategories.indices.contains(index) ? appt.serviceCategories[index] : ""))
                            .frame(width: 4)
                        Text(service).font(.system(size: 10, weight: .bold)).lineLimit(2)
                    }
                    .foregroundStyle(Color.slate600)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            if height > 60, let price = appt.totalPrice {
                Spacer(minLength: 0)
                Text(price.formatted(.currency(code: "EUR"))).font(.system(size: 9, weight: .bold)).foregroundStyle(Color.slate700)
            }
        }
        .padding(height < 50 ? 6 : 8)
        .frame(width: max(1, columnWidth - 2), height: height, alignment: .topLeading)
        .background(appt.status.bgColor)
        .clipShape(RoundedRectangle(cornerRadius: BrandRadius.medium))
        .overlay(RoundedRectangle(cornerRadius: BrandRadius.medium).stroke(border, style: StrokeStyle(lineWidth: 2, dash: appt.status == .pending ? [4, 3] : [])))
        .grayscale(appt.status == .cancelled ? 1 : 0)
        .opacity(appt.status == .pending && pulse ? 0.65 : 1)
        .onAppear {
            if appt.status == .pending { withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) { pulse = true } }
        }
        .shadow(color: .black.opacity(0.05), radius: 2, y: 1)
        .offset(x: 1, y: CGFloat(CalendarLayout.minutes(appt.startTime) - startHour * 60) * ppm)
        .accessibilityElement(children: .combine)
    }
}

struct BlockSlotCard: View {
    let block: BlockedSlot
    let startHour: Int
    let ppm: CGFloat
    let columnWidth: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Label("\(block.startTime.formatted(date: .omitted, time: .shortened)) – \(block.endTime.formatted(date: .omitted, time: .shortened))", systemImage: "clock")
                .font(.system(size: 9, weight: .bold)).lineLimit(1)
            Text("BLOCKED").font(.system(size: 11, weight: .black))
            if let reason = block.reason { Text(reason).font(.system(size: 10, weight: .bold)).italic().lineLimit(2) }
        }
        .foregroundStyle(Color.slate500)
        .padding(6)
        .frame(width: columnWidth, height: max(40, block.endTime.timeIntervalSince(block.startTime) / 60 * ppm), alignment: .topLeading)
        .background { Color.slate100.opacity(0.8); StripedBackground() }
        .clipShape(RoundedRectangle(cornerRadius: BrandRadius.medium))
        .overlay(RoundedRectangle(cornerRadius: BrandRadius.medium).stroke(Color.slate300))
        .offset(y: CGFloat(CalendarLayout.minutes(block.startTime) - startHour * 60) * ppm)
    }
}
