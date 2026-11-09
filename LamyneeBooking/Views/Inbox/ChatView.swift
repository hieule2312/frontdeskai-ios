import SwiftUI

struct ChatView: View {
    @ObservedObject var viewModel: InboxViewModel
    let customer: Customer
    @Environment(\.dismiss) private var dismiss
    @FocusState private var composerFocused: Bool
    @State private var showCustomer = false

    var body: some View {
        let currentCustomer = viewModel.selectedCustomer ?? customer

        ZStack {
            // Chat bg: #fcfaf9
            Color.chatBg.ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Messages scroll ────────────────────────────────────────
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(viewModel.messages.enumerated()), id: \.element.id) { index, msg in
                                // Date separator
                                if index == 0 || isDifferentDay(msg.createdAt, prev: viewModel.messages[index - 1].createdAt) {
                                    ChatDateSeparator(date: msg.createdAt)
                                }
                                Group {
                                    if TemplateMessageBubble.templateName(msg.content) != nil {
                                        TemplateMessageBubble(message: msg)
                                    } else {
                                        MessageBubble(message: msg)
                                    }
                                }
                                .id(msg.id)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 24)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .defaultScrollAnchor(.bottom)
                    .onChange(of: viewModel.messages) { _, _ in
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

            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // ── Chat input bar ─────────────────────────────────────────
                // bg-white border-t #d6cfc9 p-4
                HStack(spacing: 10) {
                    // Input: bg-slate-50 border-slate-200 rounded-full px-6 py-3 focus: border-#d18a90
                    TextField("Type a message…", text: $viewModel.newMessageText, axis: .vertical)
                        .lineLimit(1...5)
                        .focused($composerFocused)
                        .font(.body)
                        .foregroundColor(.appForeground)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 13)
                        .background(Color.slate50)
                        .overlay(
                            Capsule().stroke(viewModel.newMessageText.isEmpty ? Color.slate200 : Color.accentButton, lineWidth: 1)
                        )
                        .clipShape(Capsule())

                    // Send button: w-48 h-48 rounded-full bg-#d18a90
                    Button {
                        viewModel.sendManualMessage()
                    } label: {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 48, height: 48)
                            .background(
                                viewModel.newMessageText.trimmingCharacters(in: .whitespaces).isEmpty
                                    ? Color.accentButton.opacity(0.4)
                                    : Color.accentButton
                            )
                            .clipShape(Circle())
                            .shadow(color: Color.accentButton.opacity(0.3), radius: 6, x: 0, y: 3)
                    }
                    .disabled(viewModel.newMessageText.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isSending)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.appCard)
                .overlay(Rectangle().frame(height: 1).foregroundColor(Color.borderStrong), alignment: .top)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showCustomer) { CustomerProfileSheet(customer: currentCustomer) }
        .alert("Message error", isPresented: Binding(get: { viewModel.loadError != nil }, set: { if !$0 { viewModel.loadError = nil } })) {
            Button("OK") { viewModel.loadError = nil }
        } message: { Text(viewModel.loadError ?? "") }
        .toolbar {
            // ── Leading: back + avatar + name/status ──────────────────────
            ToolbarItem(placement: .principal) {
                Button { showCustomer = true } label: {
                HStack(spacing: 8) {

                    // Avatar: w-32 h-32 rounded-full bg-#f7f3f0 border-2 border-#d18a90
                    ZStack {
                        Circle()
                            .fill(Color.champagneBg)
                            .frame(width: 32, height: 32)
                            .overlay(Circle().stroke(Color.accentButton, lineWidth: 2))
                        Image(systemName: "person.fill")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.accentButton)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(currentCustomer.name ?? currentCustomer.phoneNumber)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color.slate900)
                            .lineLimit(1)
                        Text("Joined \(joinedDate(currentCustomer.createdAt))")
                            .font(.system(size: 10))
                            .foregroundColor(Color.slate400)
                    }
                }
            }

            }
            // ── Trailing: AI / Takeover toggle ────────────────────────────
            // Matches web handoff toggle button exactly
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    viewModel.toggleHandoffMode()
                } label: {
                    HStack(spacing: 5) {
                        if viewModel.isHandoffLoading {
                            ProgressView().tint(Color.slate700).scaleEffect(0.75)
                        } else if currentCustomer.aiHandoffMode == .manual {
                            Image(systemName: "cpu.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text("Give to AI")
                                .font(.system(size: 12, weight: .semibold))
                        } else {
                            Image(systemName: "person.text.rectangle.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text("Take Over")
                                .font(.system(size: 12, weight: .semibold))
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        currentCustomer.aiHandoffMode == .manual
                            ? Color.badgeManualBg
                            : Color.badgeEmeraldBg
                    )
                    .foregroundColor(
                        currentCustomer.aiHandoffMode == .manual
                            ? Color.badgeManualText
                            : Color.badgeEmeraldText
                    )
                    .clipShape(Capsule())
                }
                .disabled(viewModel.isHandoffLoading)
            }
        }
    }

    private func isDifferentDay(_ date: Date, prev: Date) -> Bool {
        !Calendar.current.isDate(date, inSameDayAs: prev)
    }

    private func joinedDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f.string(from: date)
    }
}

// MARK: - Date Separator
// Matches web: px-4 py-1.5 bg-slate-200/80 rounded-full text-[10px] font-medium text-slate-600
struct ChatDateSeparator: View {
    let date: Date

    var body: some View {
        HStack {
            Spacer()
            Text(formattedDate)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(Color.slate600)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.slate200.opacity(0.8))
                .clipShape(Capsule())
            Spacer()
        }
        .padding(.vertical, 10)
    }

    private var formattedDate: String {
        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
        let dateDay = cal.startOfDay(for: date)

        if dateDay == today { return "Today" }
        if dateDay == yesterday { return "Yesterday" }

        let diffDays = cal.dateComponents([.day], from: dateDay, to: today).day ?? 0
        if diffDays < 7 {
            let f = DateFormatter(); f.dateFormat = "EEEE"; return f.string(from: date)
        }
        let f = DateFormatter(); f.dateStyle = .long; f.timeStyle = .none
        return f.string(from: date)
    }
}

// MARK: - Message Bubble
// Matches web bubble styles exactly:
// inbound:  bg-white rounded-2xl rounded-tl-none border-slate-100 text-slate-900
// bot:      bg-#d18a90 text-white rounded-2xl rounded-tr-none
// owner:    bg-slate-700 text-white rounded-2xl rounded-tr-none
struct MessageBubble: View {
    let message: Message

    var body: some View {
        HStack {
            if message.direction == .outbound { Spacer(minLength: 60) }

            VStack(alignment: message.direction == .inbound ? .leading : .trailing, spacing: 3) {
                VStack(alignment: .trailing, spacing: 6) {
                Text(message.content)
                    .textSelection(.enabled)
                    .font(.body)
                Text(formatTime(message.createdAt))
                    .font(.caption2)
                    .foregroundStyle(message.direction == .inbound ? Color.slate400 : Color.white.opacity(0.7))
                }
                    .contextMenu { Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = message.content } }
                    .foregroundColor(textColor)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(bubbleBg)
                    .clipShape(BubbleShape(direction: message.direction, senderType: message.senderType))
                    .overlay(
                        BubbleShape(direction: message.direction, senderType: message.senderType)
                            .stroke(message.direction == .inbound ? Color.slate100 : Color.clear, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.04), radius: 3, x: 0, y: 1)


            }
            .frame(maxWidth: UIScreen.main.bounds.width * 0.75, alignment: message.direction == .inbound ? .leading : .trailing)

            if message.direction == .inbound { Spacer(minLength: 60) }
        }
        .padding(.bottom, 4)
    }

    private var bubbleBg: Color {
        if message.direction == .inbound { return Color.appCard }
        // outbound: bot = #d18a90, owner/manual = slate-700
        return message.senderType == .bot ? Color.accentButton : Color.slate700
    }

    private var textColor: Color {
        message.direction == .inbound ? Color.slate900 : Color.white
    }

    private func formatTime(_ date: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: date)
    }
}

// MARK: - Bubble Shape (rounded corners with one flat corner)
struct BubbleShape: Shape {
    let direction: MessageDirection
    let senderType: SenderType?

    func path(in rect: CGRect) -> Path {
        let r: CGFloat = 18
        let smallR: CGFloat = 4
        var path = Path()

        if direction == .inbound {
            // rounded-tl-none (small top-left)
            path.move(to: CGPoint(x: smallR, y: 0))
            path.addLine(to: CGPoint(x: rect.maxX - r, y: 0))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: r), control: CGPoint(x: rect.maxX, y: 0))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
            path.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: r, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: 0, y: rect.maxY - r), control: CGPoint(x: 0, y: rect.maxY))
            path.addLine(to: CGPoint(x: 0, y: smallR))
            path.addQuadCurve(to: CGPoint(x: smallR, y: 0), control: CGPoint(x: 0, y: 0))
        } else {
            // rounded-tr-none (small top-right)
            path.move(to: CGPoint(x: r, y: 0))
            path.addLine(to: CGPoint(x: rect.maxX - smallR, y: 0))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: smallR), control: CGPoint(x: rect.maxX, y: 0))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
            path.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: r, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: 0, y: rect.maxY - r), control: CGPoint(x: 0, y: rect.maxY))
            path.addLine(to: CGPoint(x: 0, y: r))
            path.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: 0, y: 0))
        }
        path.closeSubpath()
        return path
    }
}
