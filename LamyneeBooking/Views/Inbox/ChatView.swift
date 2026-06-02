import SwiftUI

struct ChatView: View {
    @ObservedObject var viewModel: InboxViewModel
    let customer: Customer
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        let currentCustomer = viewModel.selectedCustomer ?? customer
        
        ZStack {
            // Soft slate-champagne background
            Color(hex: "F8F6F4")
                .ignoresSafeArea()
            
            // Vector Background Pattern Overlay
            WallpaperPatternView()
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Messages List (Auto scrollable)
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(Array(viewModel.messages.enumerated()), id: \.element.id) { index, msg in
                                // Separator for calendar days
                                if index == 0 || isDifferentDay(msg.createdAt, previousDate: viewModel.messages[index - 1].createdAt) {
                                    DateSeparator(date: msg.createdAt)
                                }
                                
                                MessageBubble(message: msg)
                                    .id(msg.id)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 24)
                    }
                    .onChange(of: viewModel.messages) { _ in
                        if let last = viewModel.messages.last {
                            withAnimation(.easeOut(duration: 0.25)) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                    .onAppear {
                        if let last = viewModel.messages.last {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
                
                // Bottom Input Composer
                ChatComposerBar(viewModel: viewModel)
                    .background(Color.white)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HStack(spacing: 8) {
                    Button {
                        dismiss()
                    } label: {
                        HStack(spacing: 2) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 18, weight: .bold))
                            Text("Chats")
                                .font(.system(size: 16))
                        }
                        .foregroundColor(Color(hex: "D18A90"))
                    }
                    
                    // Avatar letter circle
                    ZStack {
                        Circle()
                            .fill(Color(hex: "D18A90").opacity(0.1))
                            .frame(width: 36, height: 36)
                        
                        Text(avatarLetter(for: currentCustomer))
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color(hex: "D18A90"))
                    }
                    
                    // User Info
                    VStack(alignment: .leading, spacing: 2) {
                        Text(currentCustomer.name ?? currentCustomer.phoneNumber)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color(hex: "1E293B"))
                            .lineLimit(1)
                        
                        HStack(spacing: 4) {
                            Circle()
                                .fill(currentCustomer.aiHandoffMode == .manual ? Color(hex: "F59E0B") : Color(hex: "10B981"))
                                .frame(width: 6, height: 6)
                            
                            Text(currentCustomer.aiHandoffMode == .manual ? "Manual Control" : "AI Auto-Pilot")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(Color(hex: "64748B"))
                        }
                    }
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    viewModel.toggleHandoffMode()
                } label: {
                    HStack(spacing: 4) {
                        if viewModel.isHandoffLoading {
                            ProgressView()
                                .tint(Color(hex: "D18A90"))
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: currentCustomer.aiHandoffMode == .manual ? "cpu" : "person.text.rectangle")
                                .font(.system(size: 12, weight: .bold))
                            Text(currentCustomer.aiHandoffMode == .manual ? "AI" : "Takeover")
                                .font(.system(size: 12, weight: .bold))
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(currentCustomer.aiHandoffMode == .manual ? Color(hex: "D18A90").opacity(0.1) : Color(hex: "475569").opacity(0.1))
                    .foregroundColor(currentCustomer.aiHandoffMode == .manual ? Color(hex: "D18A90") : Color(hex: "475569"))
                    .clipShape(Capsule())
                }
                .disabled(viewModel.isHandoffLoading)
            }
        }
    }
    
    private func avatarLetter(for customer: Customer) -> String {
        if let name = customer.name, !name.isEmpty {
            return String(name.prefix(1)).uppercased()
        }
        return "#"
    }
    
    private func isDifferentDay(_ date: Date, previousDate: Date) -> Bool {
        return !Calendar.current.isDate(date, inSameDayAs: previousDate)
    }
}

// MARK: - Date Separator
struct DateSeparator: View {
    let date: Date
    
    var body: some View {
        Text(formatDate(date))
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(Color(hex: "94A3B8"))
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Color(hex: "E2E8F0").opacity(0.7))
            .clipShape(Capsule())
            .padding(.vertical, 8)
    }
    
    private func formatDate(_ date: Date) -> String {
        let calendar = Calendar.current
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)
        let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday)!
        let dateDay = calendar.startOfDay(for: date)
        
        if dateDay == startOfToday {
            return "Today"
        } else if dateDay == startOfYesterday {
            return "Yesterday"
        } else {
            let daysDifference = calendar.dateComponents([.day], from: dateDay, to: startOfToday).day ?? 0
            if daysDifference < 7 {
                let formatter = DateFormatter()
                formatter.dateFormat = "EEEE" // Full weekday
                return formatter.string(from: date)
            } else {
                let formatter = DateFormatter()
                formatter.dateFormat = "MMMM d, yyyy" // e.g. June 2, 2026
                return formatter.string(from: date)
            }
        }
    }
}

// MARK: - Wallpaper Pattern Background
struct WallpaperPatternView: View {
    var body: some View {
        Canvas { context, size in
            let stepX: CGFloat = 30
            let stepY: CGFloat = 30
            
            for x in stride(from: CGFloat(0), to: size.width + stepX, by: stepX) {
                for y in stride(from: CGFloat(0), to: size.height + stepY, by: stepY) {
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: y))
                    path.addLine(to: CGPoint(x: x + 4, y: y + 4))
                    context.stroke(path, with: .color(Color(hex: "D18A90").opacity(0.04)), lineWidth: 1.5)
                }
            }
        }
    }
}

// MARK: - Message Bubble Component
struct MessageBubble: View {
    let message: Message
    
    var body: some View {
        HStack {
            if message.direction == .outbound { Spacer() }
            
            VStack(alignment: message.direction == .outbound ? .trailing : .leading, spacing: 4) {
                // Main Bubble
                HStack(alignment: .bottom, spacing: 8) {
                    if message.direction == .outbound && message.senderType == .bot {
                        Image(systemName: "cpu.fill")
                            .font(.system(size: 10))
                            .foregroundColor(Color.white.opacity(0.8))
                            .padding(4)
                            .background(Color.white.opacity(0.15))
                            .clipShape(Circle())
                    } else if message.direction == .outbound && message.senderType == .owner {
                        Image(systemName: "person.fill")
                            .font(.system(size: 10))
                            .foregroundColor(Color.white.opacity(0.8))
                            .padding(4)
                            .background(Color.white.opacity(0.15))
                            .clipShape(Circle())
                    }
                    
                    Text(message.content)
                        .font(.system(size: 15, weight: .regular))
                        .lineSpacing(3)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .padding(message.direction == .outbound ? .trailing : .leading, 6)
                .background(bubbleColor)
                .foregroundColor(bubbleTextColor)
                .clipShape(RoundedBubbleShape(isOutbound: message.direction == .outbound))
                .shadow(color: Color.black.opacity(0.02), radius: 3, x: 0, y: 1)
                
                // Timestamp
                Text(formatTime(message.createdAt))
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Color(hex: "94A3B8"))
                    .padding(.horizontal, 4)
            }
            
            if message.direction == .inbound { Spacer() }
        }
    }
    
    private var bubbleColor: Color {
        if message.direction == .inbound {
            return Color.white
        } else if message.senderType == .bot {
            return Color(hex: "D18A90") // Rose Gold
        } else {
            return Color(hex: "475569") // Slate Gray
        }
    }
    
    private var bubbleTextColor: Color {
        return message.direction == .inbound ? Color(hex: "1E293B") : Color.white
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - Custom Chat Bubble Shape (WhatsApp tail style)
struct RoundedBubbleShape: Shape {
    let isOutbound: Bool
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = rect.width
        let height = rect.height
        let cornerRadius: CGFloat = 16
        let tailWidth: CGFloat = 6
        let tailHeight: CGFloat = 8
        
        if isOutbound {
            // Outbound tail at top-right
            path.move(to: CGPoint(x: cornerRadius, y: 0))
            path.addLine(to: CGPoint(x: width - cornerRadius - tailWidth, y: 0))
            path.addLine(to: CGPoint(x: width, y: 0)) // tip
            path.addLine(to: CGPoint(x: width - tailWidth, y: tailHeight))
            path.addLine(to: CGPoint(x: width - tailWidth, y: height - cornerRadius))
            path.addArc(center: CGPoint(x: width - tailWidth - cornerRadius, y: height - cornerRadius),
                        radius: cornerRadius,
                        startAngle: Angle(degrees: 0),
                        endAngle: Angle(degrees: 90),
                        clockwise: false)
            path.addLine(to: CGPoint(x: cornerRadius, y: height))
            path.addArc(center: CGPoint(x: cornerRadius, y: height - cornerRadius),
                        radius: cornerRadius,
                        startAngle: Angle(degrees: 90),
                        endAngle: Angle(degrees: 180),
                        clockwise: false)
            path.addLine(to: CGPoint(x: 0, y: cornerRadius))
            path.addArc(center: CGPoint(x: cornerRadius, y: cornerRadius),
                        radius: cornerRadius,
                        startAngle: Angle(degrees: 180),
                        endAngle: Angle(degrees: 270),
                        clockwise: false)
        } else {
            // Inbound tail at top-left
            path.move(to: CGPoint(x: 0, y: 0)) // tip
            path.addLine(to: CGPoint(x: tailWidth + cornerRadius, y: 0))
            path.addLine(to: CGPoint(x: width - cornerRadius, y: 0))
            path.addArc(center: CGPoint(x: width - cornerRadius, y: cornerRadius),
                        radius: cornerRadius,
                        startAngle: Angle(degrees: 270),
                        endAngle: Angle(degrees: 360),
                        clockwise: false)
            path.addLine(to: CGPoint(x: width, y: height - cornerRadius))
            path.addArc(center: CGPoint(x: width - cornerRadius, y: height - cornerRadius),
                        radius: cornerRadius,
                        startAngle: Angle(degrees: 0),
                        endAngle: Angle(degrees: 90),
                        clockwise: false)
            path.addLine(to: CGPoint(x: tailWidth + cornerRadius, y: height))
            path.addArc(center: CGPoint(x: tailWidth + cornerRadius, y: height - cornerRadius),
                        radius: cornerRadius,
                        startAngle: Angle(degrees: 90),
                        endAngle: Angle(degrees: 180),
                        clockwise: false)
            path.addLine(to: CGPoint(x: tailWidth, y: tailHeight))
            path.closeSubpath()
        }
        
        return path
    }
}

// MARK: - Input Composer Bar
struct ChatComposerBar: View {
    @ObservedObject var viewModel: InboxViewModel
    
    var body: some View {
        VStack(spacing: 0) {
            Divider()
                .background(Color(hex: "E2E8F0"))
            
            HStack(spacing: 12) {
                // Input Text Field
                TextField("Type a message…", text: $viewModel.newMessageText)
                    .font(.system(size: 15, weight: .medium))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(Color(hex: "F8FAFC"))
                    .cornerRadius(24)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(Color(hex: "E2E8F0"), lineWidth: 1)
                    )
                    .disabled(viewModel.isSending)
                
                // Send Circle Button
                Button {
                    viewModel.sendManualMessage()
                } label: {
                    ZStack {
                        Circle()
                            .fill(viewModel.newMessageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color(hex: "CBD5E1") : Color(hex: "D18A90"))
                            .frame(width: 44, height: 44)
                        
                        if viewModel.isSending {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "paperplane.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                }
                .disabled(viewModel.newMessageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isSending)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }
}
