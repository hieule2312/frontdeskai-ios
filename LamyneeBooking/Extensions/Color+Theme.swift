import SwiftUI

// MARK: - Brand Design Tokens
// Mirrors globals.css from apps/lamynee-booking exactly.
// Use these named constants everywhere instead of raw hex strings.
extension Color {

    // ── Core semantic tokens ───────────────────────────────────────────────────
    static let appBackground  = Color(hex: "FFFAFA") // Snow White with a hint of rose
    static let appForeground  = Color(hex: "2D1B24") // Deep Berry Black
    static let appPrimary     = Color(hex: "936674") // Muted Rosewood
    static let appAccent      = Color(hex: "D4A5B2") // Dusty Rose
    static let appCard        = Color.white
    static let appBorder      = Color(hex: "F2E9EB") // Very soft rose-gray border
    static let appMuted       = Color(hex: "F9F0F2") // Blush Wash

    // ── Component-specific tokens ──────────────────────────────────────────────
    static let champagneBg    = Color(hex: "F7F3F0") // Inbox sidebar, warm backgrounds
    static let chatBg         = Color(hex: "FCFAF9") // Chat window area
    static let borderStrong   = Color(hex: "D6CFC9") // Inbox/chat separator
    static let accentButton   = Color(hex: "D18A90") // Send button, active chat border
    static let accentHover    = Color(hex: "B06A70") // Send button hover / pressed

    // ── Slate palette ──────────────────────────────────────────────────────────
    static let slate50  = Color(hex: "F8FAFC")
    static let slate100 = Color(hex: "F1F5F9")
    static let slate200 = Color(hex: "E2E8F0")
    static let slate300 = Color(hex: "CBD5E1")
    static let slate400 = Color(hex: "94A3B8")
    static let slate500 = Color(hex: "64748B")
    static let slate600 = Color(hex: "475569")
    static let slate700 = Color(hex: "334155")
    static let slate800 = Color(hex: "1E293B")
    static let slate900 = Color(hex: "0F172A")

    // ── Status colors ──────────────────────────────────────────────────────────
    static let statusConfirmed  = Color(hex: "936674")
    static let statusCompleted  = Color(hex: "059669")
    static let statusPending    = Color(hex: "3B82F6")
    static let statusCancelled  = Color(hex: "94A3B8")
    static let statusNoShow     = Color(hex: "E11D48")

    // Status bg tints
    static let statusConfirmedBg = Color(hex: "F9F0F2")
    static let statusCompletedBg = Color(hex: "ECFDF5")
    static let statusPendingBg   = Color(hex: "EFF6FF")
    static let statusCancelledBg = Color(hex: "F1F5F9")
    static let statusNoShowBg    = Color(hex: "FFF1F2")

    // Status border tints
    static let statusCompletedBorder = Color(hex: "A7F3D0")
    static let statusPendingBorder   = Color(hex: "BFDBFE")
    static let statusNoShowBorder    = Color(hex: "FECDD3")

    // ── Semantic badge colors ──────────────────────────────────────────────────
    static let badgeAIAutoBg   = Color(hex: "D1FAE5"); static let badgeAIAutoText   = Color(hex: "047857")
    static let badgeManualBg   = Color(hex: "FEF3C7"); static let badgeManualText   = Color(hex: "B45309")
    static let badgeEmeraldBg  = Color(hex: "ECFDF5"); static let badgeEmeraldText  = Color(hex: "059669")
    static let badgeRoseBg     = Color(hex: "FFF1F2"); static let badgeRoseText     = Color(hex: "E11D48")
    static let badgeAmberBg    = Color(hex: "FEF3C7"); static let badgeAmberText    = Color(hex: "D97706")
    static let badgeSkyBg      = Color(hex: "E0F2FE"); static let badgeSkyText      = Color(hex: "0284C7")
    static let badgeVioletBg   = Color(hex: "EDE9FE"); static let badgeVioletText   = Color(hex: "7C3AED")

    // ── Hex initializer (already in project, kept here for completeness) ───────
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Employee Color Palette
// Exact WARM_PALETTE from CalendarGrid.tsx — hash-picked per employee id
enum EmployeeColorPalette {
    static let colors: [Color] = [
        Color(hex: "936674"), // rosewood (brand primary)
        Color(hex: "C47B6E"), // terracotta
        Color(hex: "C9954A"), // warm amber
        Color(hex: "7A9E87"), // sage green
        Color(hex: "9B7EA6"), // dusty mauve
        Color(hex: "6A9DA0"), // warm teal
        Color(hex: "B89B72"), // warm sand
        Color(hex: "7A8FB5"), // dusty blue
        Color(hex: "A07055"), // warm sienna
        Color(hex: "D4A5B2"), // dusty rose (brand accent)
    ]

    static func color(for id: UUID) -> Color {
        let key = id.uuidString.lowercased()
        var hash = 0
        for char in key.utf16 {
            hash = Int(char) + Int(Int32(truncatingIfNeeded: hash) &<< 5) - hash
        }
        return colors[abs(hash) % colors.count]
    }

    static func color(for idString: String) -> Color {
        var hash = 0
        for char in idString.utf16 {
            hash = Int(char) + Int(Int32(truncatingIfNeeded: hash) &<< 5) - hash
        }
        return colors[abs(hash) % colors.count]
    }
}

// MARK: - Category Indicator Colors
// Bright signal colors for service category bars — exact INDICATOR_COLORS from CalendarGrid.tsx
enum CategoryColorPalette {
    static let colors: [Color] = [
        Color(hex: "E85D5D"), // vivid red
        Color(hex: "E8894A"), // vivid orange
        Color(hex: "D4A017"), // vivid gold
        Color(hex: "4CAF7D"), // vivid green
        Color(hex: "3D9BD4"), // vivid blue
        Color(hex: "9B6BD4"), // vivid purple
        Color(hex: "D46BA0"), // vivid pink
        Color(hex: "2BBCB0"), // vivid teal
        Color(hex: "7AAD3A"), // vivid lime
        Color(hex: "C4643C"), // vivid sienna
    ]

    static func color(for category: String) -> Color {
        let key = category.lowercased().trimmingCharacters(in: .whitespaces)
        if key.isEmpty { return Color(hex: "94A3B8") }
        var hash = 0
        for char in key.utf16 {
            hash = Int(char) + Int(Int32(truncatingIfNeeded: hash) &<< 5) - hash
        }
        return colors[abs(hash) % colors.count]
    }
}

// MARK: - Avatar Color Palette
// Matching AVATAR_COLORS from customers page
enum AvatarColorPalette {
    static let pairs: [(bg: Color, fg: Color)] = [
        (Color(hex: "EDE9FE"), Color(hex: "7C3AED")), // violet
        (Color(hex: "E0F2FE"), Color(hex: "0284C7")), // sky
        (Color(hex: "D1FAE5"), Color(hex: "059669")), // emerald
        (Color(hex: "FEF3C7"), Color(hex: "D97706")), // amber
        (Color(hex: "FFE4E6"), Color(hex: "E11D48")), // rose
        (Color(hex: "E0E7FF"), Color(hex: "4338CA")), // indigo
    ]

    static func pair(for id: String) -> (bg: Color, fg: Color) {
        guard !id.isEmpty else { return pairs[0] }
        let n = Int(id.unicodeScalars.first!.value) + Int(id.unicodeScalars.last!.value)
        return pairs[n % pairs.count]
    }
}

// MARK: - Appointment Status Color Helper
// Extends AppointmentStatus (defined in Models/Appointment.swift) with SwiftUI Color helpers
extension AppointmentStatus {
    /// Primary color for this status (icon, badge text, timeline dot)
    var color: Color {
        switch self {
        case .pending:   return .statusPending
        case .confirmed: return .statusConfirmed
        case .completed: return .statusCompleted
        case .cancelled: return .statusCancelled
        case .noShow:    return .statusNoShow
        }
    }

    /// Background tint for appointment cards
    var bgColor: Color {
        switch self {
        case .pending:   return .statusPendingBg
        case .confirmed: return .appCard
        case .completed: return .statusCompletedBg
        case .cancelled: return .statusCancelledBg
        case .noShow:    return .statusNoShowBg
        }
    }

    /// Border color for appointment cards
    var borderColor: Color {
        switch self {
        case .pending:   return .statusPendingBorder
        case .confirmed: return Color(hex: "E2E8F0")
        case .completed: return .statusCompletedBorder
        case .cancelled: return .slate200
        case .noShow:    return .statusNoShowBorder
        }
    }
}
