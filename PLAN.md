# iOS App — Pixel-Perfect Web Parity Plan

> **Goal**: Make the iOS app look **exactly** like the mobile view of `apps/lamynee-booking` in the frontdeskai web project — every color, radius, shadow, spacing, typography weight, and component shape must match 1:1.

---

## Design Token Reference

Sourced from `apps/lamynee-booking/src/app/globals.css`:

| Token | Hex | Usage |
|---|---|---|
| `--background` | `#fffafa` | App background, screen bg |
| `--foreground` | `#2d1b24` | Body text, headings |
| `--primary` | `#936674` | Rosewood — buttons, active states, brand accents |
| `--primary-foreground` | `#ffffff` | Text on primary buttons |
| `--accent` | `#d4a5b2` | Dusty rose — secondary highlights |
| `--card` | `#ffffff` | Card/surface background |
| `--border` | `#f2e9eb` | All borders, dividers |
| `--muted` | `#f9f0f2` | Blush wash — muted backgrounds |

### Extended palette used in components

| Name | Hex | Where used |
|---|---|---|
| Champagne bg | `#f7f3f0` | Messages sidebar, inbox bg |
| Chat bg | `#fcfaf9` | Chat window background |
| Border strong | `#d6cfc9` | Inbox/chat separator borders |
| Accent button | `#d18a90` | Send button, active chat avatar border |
| Accent hover | `#b06a70` | Send button hover |
| Slate-50 | `#f8fafc` | Form field bg, calendar time column |
| Slate-100 | `#f1f5f9` | Toggle pill bg, employee header bg |
| Slate-200 | `#e2e8f0` | Grid borders, date separator |
| Slate-400 | `#94a3b8` | Placeholder text, inactive icons |
| Slate-700 | `#334155` | Manual/owner chat bubble |
| Emerald-100/700 | `#d1fae5` / `#047857` | AI Auto badge |
| Amber-100/700 | `#fef3c7` / `#b45309` | Manual mode badge |
| Rose-50/600 | `#fff1f2` / `#e11d48` | No-show, blacklisted |
| Emerald-50/600 | `#ecfdf5` / `#059669` | Completed, Complete All button |
| Blue-50/200 | `#eff6ff` / `#bfdbfe` | Pending (dashed border + pulse) |

### Calendar warm employee palette (exact order, hash-picked)
```
#936674  #c47b6e  #c9954a  #7a9e87  #9b7ea6
#6a9da0  #b89b72  #7a8fb5  #a07055  #d4a5b2
```

### Category indicator colors (bright signal colors)
```
#e85d5d  #e8894a  #d4a017  #4caf7d  #3d9bd4
#9b6bd4  #d46ba0  #2bbcb0  #7aad3a  #c4643c
```

---

## Typography

Web uses `Inter` font. iOS equivalent: `.system` font with matching weights.

| Web class | iOS equivalent |
|---|---|
| `font-black` (900) | `.system(size:, weight: .black)` |
| `font-bold` (700) | `.system(size:, weight: .bold)` |
| `font-semibold` (600) | `.system(size:, weight: .semibold)` |
| `font-medium` (500) | `.system(size:, weight: .medium)` |
| `font-normal` (400) | `.system(size:, weight: .regular)` |
| `uppercase tracking-wider` | `.textCase(.uppercase)` + `.tracking(1.5)` |

---

## Border Radius

| Web token | Value | iOS equivalent |
|---|---|---|
| `rounded-sm` | 8px | `cornerRadius: 8` |
| `rounded-md` | 12px | `cornerRadius: 12` |
| `rounded-lg` | 16px | `cornerRadius: 16` |
| `rounded-xl` | 20px | `cornerRadius: 20` (or `.continuous`) |
| `rounded-2xl` | 24px | `cornerRadius: 24, style: .continuous` |
| `rounded-3xl` | 32px | `cornerRadius: 32, style: .continuous` |
| `rounded-full` | 9999px | `.clipShape(Capsule())` or `Circle()` |

---

## Shadow / Elevation

| Web class | iOS equivalent |
|---|---|
| `shadow-sm` | `.shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)` |
| `premium-shadow` | `.shadow(color: .black.opacity(0.05), radius: 20, x: 0, y: 4)` |
| `shadow-xl` | `.shadow(color: .black.opacity(0.1), radius: 24, x: 0, y: 8)` |
| Card default | `.shadow(color: .black.opacity(0.03), radius: 10, x: 0, y: 5)` |

---

## Shared Component Specs

### Button (Primary)
- Background: `#936674`
- Text: white, `font-semibold`, size 15
- Corner radius: 12
- Height: 44pt (min touch target)
- Shadow: `shadow-sm`
- Active: `scaleEffect(0.98)`

### Button (Outline)
- Background: transparent
- Border: 1pt `#e2e8f0`
- Text: `#475569`, `font-semibold`
- Corner radius: 12

### Card
- Background: `#ffffff`
- Border: 1pt `#f2e9eb`
- Corner radius: 20, `.continuous`
- Shadow: `shadow-sm`

### Input Field
- Background: `#ffffff`
- Border: 1pt `#f2e9eb`
- Corner radius: 12
- Text: `#2d1b24`
- Placeholder: `#94a3b8`
- Focus ring: `#936674` 2pt

### Bottom Sheet (Modal)
- Background: `#ffffff`
- Top corner radius: 24, `.continuous`
- Drag handle: `w-12 h-1.5 bg-slate-300 rounded-full` → 48×6pt, `#e2e8f0`, capsule
- Border top: 1pt `#f2e9eb`
- Header: title `font-semibold` 18pt, X button 44×44pt touch target

---

## File Delivery Plan

### New files to create

```
LamyneeBooking/
├── Extensions/
│   └── Color+Theme.swift           ← All design tokens as static Color properties
├── Views/
│   ├── Customers/
│   │   ├── CustomerListView.swift
│   │   └── CustomerDetailView.swift
│   ├── Analytics/
│   │   └── AnalyticsView.swift
│   ├── Services/
│   │   └── ServicesView.swift
│   └── Team/
│       └── TeamView.swift
└── ViewModels/
    ├── CustomersViewModel.swift
    ├── AnalyticsViewModel.swift
    ├── ServicesViewModel.swift
    └── TeamViewModel.swift
```

### Files to modify

```
LamyneeBooking/
├── Views/
│   ├── MainTabView.swift            ← Add Customers + Analytics tabs
│   └── Calendar/
│       └── DashboardView.swift      ← Align header + appointment card colors
```

---

## Phase 1 — Design Token Foundation

**File**: `Extensions/Color+Theme.swift`

Define all tokens as `Color` static properties:

```swift
extension Color {
    // Semantic brand tokens
    static let appBackground  = Color(hex: "FFFAFA")
    static let appForeground  = Color(hex: "2D1B24")
    static let primary        = Color(hex: "936674")  // Rosewood
    static let primaryFg      = Color.white
    static let accent         = Color(hex: "D4A5B2")  // Dusty Rose
    static let card           = Color.white
    static let border         = Color(hex: "F2E9EB")
    static let muted          = Color(hex: "F9F0F2")

    // Component-specific
    static let champagneBg    = Color(hex: "F7F3F0")
    static let chatBg         = Color(hex: "FCFAF9")
    static let borderStrong   = Color(hex: "D6CFC9")
    static let accentButton   = Color(hex: "D18A90")

    // Status
    static let statusConfirmed   = Color(hex: "936674")
    static let statusCompleted   = Color(hex: "059669")
    static let statusPending     = Color(hex: "3B82F6")
    static let statusCancelled   = Color(hex: "94A3B8")
    static let statusNoShow      = Color(hex: "E11D48")
}
```

Also add the warm employee palette hash function matching the web exactly.

---

## Phase 2 — Navigation (`MainTabView.swift`)

**Current**: 3 tabs — Calendar, Inbox, Settings  
**Target**: 5 tabs — Calendar, Inbox, Customers, Analytics, Settings

Tab bar styling to match web's mobile nav (white bg, `#936674` active, `#94a3b8` inactive):

```
Tab 0: calendar           → "Calendar"   systemImage: "calendar"
Tab 1: bubble.left…       → "Inbox"      systemImage: "bubble.left.and.bubble.right.fill"
Tab 2: person.2.fill      → "Customers"  systemImage: "person.2.fill"
Tab 3: chart.bar.fill     → "Analytics"  systemImage: "chart.bar.fill"
Tab 4: gearshape.fill     → "Settings"   (includes Services + Team as nav links)
```

---

## Phase 3 — Calendar Header Alignment (`DashboardView.swift`)

### Mobile header — Row 1 (matches web `CalendarHeader` mobile layout)

```
[ DatePickerButton ] [ ← → ] ←————————→ [ ⚙ Settings ]
```

- **DatePickerButton**: `bg-slate-100 border-slate-200 rounded-lg px-3 py-2 min-h-[44pt]`  
  Shows `"9 Jun 2026"` format (`day numeric, month short, year numeric`)  
  Tapping opens a calendar popover (full month grid)  
  Calendar popover: white bg, `rounded-xl shadow-xl border #f2e9eb`, 280pt wide  
  Selected day: `bg #936674 text-white rounded-md`  
  Today (unselected): `border #936674 text-#936674 rounded-md`  
  "Today" footer button: `text-#936674 font-semibold`

- **Prev/Next chevrons**: inside `bg-slate-100 border-slate-200 rounded-lg p-0.5`  
  Each button `p-2.5 min-w-[40pt] min-h-[40pt] rounded-md hover:bg-white text-slate-600`

- **Settings gear**: `p-2.5 min-w-[40pt] min-h-[40pt] rounded-lg text-slate-400 border-transparent`

### Mobile header — Row 2

```
[ Day | 3-Day ]   ←————————→   [ ✓ Complete All ]
```

- **View toggle**: `bg-slate-100 border-slate-200 p-0.5 rounded-lg`  
  Active pill: `bg-white shadow-sm text-#936674`  
  Inactive: `text-slate-400`  
  Label text: `text-[10px] font-bold uppercase`

- **Complete All**: `bg-emerald-50 text-emerald-600 border-emerald-200 rounded-lg px-3 py-1.5 font-bold text-[10px] uppercase tracking-wider`  
  Only shown when viewType == .day AND there are confirmed appointments today

### Calendar Grid — appointment card

```swift
// Background by status
confirmed: white bg + employee color border (2pt left bar, NOT full border)
completed: #ecfdf5 bg + #a7f3d0 border
pending:   #eff6ff bg + #bfdbfe border + dashed + pulse animation
no_show:   #fff1f2 bg + #fecdd3 border
cancelled: slate-100 bg + slate-200 border + grayscale

// Card layout (matches web exactly)
- Corner radius: 8pt (.continuous)
- Shadow: shadow-sm
- Left colored bar: 4pt wide, full height, employee hash color
- Time row (top): Clock icon 8pt + "HH:mm - HH:mm" text-[9px] font-bold text-slate-500
- Customer name: text-[11px] font-black text-slate-900 (truncate)
- Service list: each service has 4pt wide category indicator bar (left) + name text-[10px] font-bold text-slate-600
- Price (if height > 60pt): text-[9px] font-bold uppercase tracking-wider text-slate-700 "€XX.XX"
```

### Calendar Grid — blocked slot card

```swift
- bg-slate-100/80
- Border: 1pt slate-300
- Corner radius: 8pt
- Background pattern: 45° diagonal stripes (repeating-linear-gradient equivalent)
  → In SwiftUI: Canvas with 45° dashed lines, rgba(203,213,225,0.2) on slate-100
- "BLOCKED" label: text-[11px] font-black text-slate-600 uppercase tracking-tight
- Reason text: text-[10px] font-bold text-slate-500 italic
```

### Calendar Grid — column header

```swift
// Day row (if week view)
- Today column bg: muted/30 (#f9f0f2 @ 30% opacity)
- Weekday text: text-[9px] uppercase font-bold tracking-widest
  → Today: text-#d4a5b2 (accent)
  → Other: text-slate-400
- Day number text-xs font-bold
  → Today: text-#936674
  → Other: text-slate-700

// Employee row
- Background: `{employeeColor}1A` (hex color + "1A" = 10% opacity tint)
- Name: text-[10px] font-black uppercase tracking-tight, color = employee hash color
- Underline bar: w-4 h-0.5 mx-auto, color = employee hash color

// Time label column
- bg-slate-50, border-right slate-400
- Hour label: text-[13px] font-black text-slate-900 (on mobile: text-[10px])
- Half-hour label: text-[9px] font-bold text-slate-400

// Grid lines
- Solid on-hour: border-t border-#f2e9eb opacity-40
- Dashed half-hour: border-t border-dashed border-#f2e9eb opacity-10

// Cell tap highlight
- Working cell: hover bg-#d4a5b2/10, cursor crosshair
- Exception/closed: bg-slate-100/40 striped diagonal pattern, no tap
```

---

## Phase 4 — Inbox / Messages

### Conversation List (matches web sidebar exactly)

Background: `#f7f3f0` (champagne)

**Search bar**:
- `bg-white border #d6cfc9 rounded-2xl py-3 pl-11 pr-4 text-sm`
- Focus border: `#d18a90`
- Magnifier icon: slate-400, 16pt, left: 16pt, vertically centered

**Conversation row**:
- Min height: 72pt (full row tap target)
- Selected state: `bg-#f7f3f0` + left 4pt border `#d18a90`
- Unselected: white bg, border-b `#f1f5f9`

- **Avatar circle**: w-48pt h-48pt rounded-full
  - Unselected: `bg-slate-50 border-2 border-slate-200`, User icon `text-slate-300`
  - Selected: `bg-white border-2 border-#d18a90`, User icon `text-#d18a90`

- **Name text**: `font-bold text-sm`
  - Selected: `text-#d18a90`
  - Unselected: `text-slate-900`

- **AI badge** (top-right of name row):
  - Auto: `bg-emerald-100 text-emerald-700 text-[9px] font-semibold uppercase px-1.5 py-0.5 rounded-full` + Bot icon 9pt
  - Manual: `bg-amber-100 text-amber-700` same sizing + UserCheck icon

- **Time**: `text-[10px] text-slate-400 font-medium`

- **Last message preview**: `text-xs text-slate-400 truncate`  
  Outbound prefix: `"→ "`

### Chat View (matches web chat window)

Background: `#fcfaf9` (chatBg)

**Chat header** (sticky, height 56pt):
- White bg, border-b `#d6cfc9`, shadow-sm
- Back chevron (iOS only, 20pt, `text-#d18a90`)
- Avatar: w-32pt h-32pt rounded-full, `bg-#f7f3f0 border-2 border-#d18a90`
- Name: `font-bold text-sm text-slate-900 tracking-tight`
- Subtext: `text-[10px] text-slate-400` "Joined {date}"
- Handoff toggle button (right):
  - AI mode (auto): `bg-emerald-100 text-emerald-700` + UserCheck icon
  - Manual mode: `bg-amber-100 text-amber-700` + Bot icon
  - Shape: `px-3 py-1.5 rounded-full text-xs font-semibold`

**Message bubbles**:
- **Inbound** (customer): `bg-white text-slate-900 rounded-2xl rounded-tl-none border border-slate-100 px-4 py-3 shadow-sm`
- **Outbound bot**: `bg-#d18a90 text-white rounded-2xl rounded-tr-none px-4 py-3`
- **Outbound owner**: `bg-slate-700 text-white rounded-2xl rounded-tr-none px-4 py-3`
- Timestamp: `text-[9px] font-medium` — inbound: `text-slate-400`, outbound: `text-white/70`
- Max width: 75% of chat width

**Date separator**:
- `px-4 py-1.5 bg-slate-200/80 rounded-full text-[10px] font-medium text-slate-600`
- Centered in a flex-center row

**Chat input bar** (white bg, border-t `#d6cfc9`, p-4):
- Input: `bg-slate-50 border-slate-200 rounded-full px-6 py-3 text-sm` focus: `border-#d18a90`
- Send button: w-48pt h-48pt rounded-full `bg-#d18a90` white icon, hover `bg-#b06a70`

---

## Phase 5 — Customers Screen

### List View

Background: `#fffafa`

**KPI cards row** (horizontal scroll, 4 cards):
- Each: `bg-white rounded-2xl border #f2e9eb p-5 shadow-sm`
- Label: `text-xs font-semibold text-gray-400 uppercase tracking-wider`
- Icon box: `w-9 h-9 rounded-xl` with accent color bg
- Value: `text-2xl font-bold text-gray-900`
- Sub: `text-xs text-gray-400`

**Filter chips**:
- Row of `All | VIP | At-Risk | Blacklisted`
- Active: `bg-#936674 text-white rounded-full px-4 py-1.5 text-[11px] font-bold`
- Inactive: `bg-white border #f2e9eb text-slate-500 rounded-full px-4 py-1.5 text-[11px] font-semibold`

**Customer row** (card, matches web table row adapted for mobile):
- `bg-white rounded-xl border #f2e9eb shadow-sm` px-4 py-3 mx-4 mb-2
- Avatar: 40pt circle, initials 2-letter, hash color bg (from `AVATAR_COLORS` array)
- Name: `font-bold text-sm text-gray-900`
- Phone: `text-xs text-gray-400`
- Right side: last visit relative date, total spend `€XX.XX`
- Churn badge: `🟢🟡🔴⚪` dot + text in `bg-emerald/amber/rose/gray-50 text-X-600 rounded-full px-2 py-0.5 text-[10px]`
- Blacklisted: red ban icon badge

**Avatar color cycling** (matching web):
```swift
let colors = [
    ("EDE9FE","7C3AED"), // violet
    ("E0F2FE","0284C7"), // sky
    ("D1FAE5","059669"), // emerald
    ("FEF3C7","D97706"), // amber
    ("FFE4E6","E11D48"), // rose
    ("E0E7FF","4338CA"), // indigo
]
// Pick by: (id.first.asciiValue + id.last.asciiValue) % 6
```

### Customer Detail Sheet

Bottom sheet, max 90% height, drag handle.

Sections:
1. **Profile header**: large initials avatar (56pt) + name + phone + edit pencil
2. **Quick stats**: 3 pills — Total Visits, Total Spend, Avg Spend
3. **Churn risk banner**: colored bar with risk level
4. **Editable fields** (inline-edit on tap): Name, Phone, Email, Birthday, Notes
   - Each field: icon (13pt, `bg-gray-100 w-7 h-7 rounded-lg`) + label `text-[10px] uppercase tracking-wider text-gray-400` + value
   - Editing: text field + ✓ check / ✕ cancel buttons
5. **AI & Blacklist toggles**: pill buttons
6. **Appointment history**: list of past appointments (status dot + date + services + price)

---

## Phase 6 — Analytics Screen

Background: `#fffafa`

**Period picker** (segmented, matches web pill row):
- `bg-slate-100 border-slate-200 p-0.5 rounded-lg`
- Pills: "Today" | "7D" | "Month" | "Last Mo." | "90D"
- Active: `bg-white shadow-sm text-#936674`
- Text: `text-[9px] font-bold uppercase`

**Tab bar** (horizontal scroll):
- "Overview" | "Bookings" | "Customers" | "Team" | "Services"
- Active: border-b 2pt `#936674` + `text-#936674 font-bold text-sm`
- Inactive: `text-slate-400 text-sm`

**KPI cards** (2-column grid):
- Same card spec as Customers KPIs above
- Accent colors: green (revenue), blue (appointments), yellow (completion), red (lost), purple (new customers)

**Revenue bar chart** (custom SwiftUI Canvas):
- Y-axis labels left: `text-[10px] text-gray-400`
- Horizontal gridlines: `border-gray-100`
- Bars: `bg-#936674` with 4pt corner radius top only
- Bar label above (if revenue > 0): `text-[9px] font-semibold text-gray-500`
- X-axis date labels: `text-[10px] text-gray-400`

**By Employee table**:
- Row: name + progress bar (`bg-#936674`) + count + revenue
- `MiniBar`: h-2 w-full rounded-full bg-gray-100 + fill div

**Busiest Hours heatmap**:
- 7 columns (Mon-Sun) × rows per hour
- Cell bg: interpolated from `bg-gray-50` → `bg-#936674` based on count

---

## Phase 7 — Services Screen

Background: `#fffafa`

**Category section header**:
- `text-xs font-semibold text-gray-400 uppercase tracking-wider px-4 py-2`

**Service card**:
- `bg-white rounded-xl border #f2e9eb shadow-sm mx-4 mb-2`
- Left color bar (4pt): category indicator color (from `getCategoryIndicatorColor` hash)
- Service name: `font-bold text-sm text-gray-900`
- Category chip: `bg-X/10 text-X-600 rounded-full px-2 py-0.5 text-[10px] font-semibold`
- Duration: Clock icon 12pt + `text-xs text-gray-500` e.g. "45 min"
- Price: `font-bold text-#936674`
- Sale price (if active): strikethrough original + `text-rose-500` new price
- Assigned employees: small avatar circles (20pt) overlapping

**Add/Edit Sheet** (bottom sheet):
- Form fields matching web's modal layout
- Category picker with "+ New Category" inline creation
- Employee multi-select (checkboxes)
- Sale date range pickers

---

## Phase 8 — Team Screen

Background: `#fffafa`

**Employee card**:
- `bg-white rounded-xl border #f2e9eb shadow-sm mx-4 mb-3`
- Avatar: 48pt circle, initials, `bg-#f9f0f2 border-2 border-#f2e9eb`
- Name: `font-bold text-base text-gray-900`
- Role chip: owner = `bg-#f9f0f2 text-#936674`, employee = `bg-slate-50 text-slate-600`
- Working days summary: Mon–Fri 09:00–18:00 style text
- Edit/Delete buttons (owner only)

**Add/Edit Sheet** (bottom sheet):
- Name, Email text fields
- Role segmented picker: "Employee" | "Owner"
- Working hours section: 7 day toggles, each with open/close time pickers when enabled
- Special hours exceptions list + "Add Exception" button

---

## Phase 9 — Settings Screen (Refinement)

Align existing `SettingsView` with web's nav drawer:

- **Salon name** header: large `font-black text-2xl text-#936674` with role badge
- **Nav links**: Services → `ServicesView`, Team → `TeamView` (role-gated)
- Language picker: 3 pill buttons (EN | DE | VI) matching web's `LanguageSwitcher`
- **Sign Out**: `text-rose-500 font-bold` full-width button, `bg-rose-50 rounded-xl`
- Profile section: user email + avatar (first letter, `bg-#936674 text-white rounded-full`)

---

## Phase 10 — Login Screen (Alignment)

Current login is close but needs tweaks:

- Card: `bg-white rounded-3xl shadow-[0_20px_50px_rgba(0,0,0,0.05)] border-slate-100 p-8`
- Logo box: `w-64pt h-64pt rounded-2xl bg-#936674 shadow-lg shadow-#936674/20`
- "Lamynee" + primary colored "Booking": `text-3xl font-black text-slate-900`
- Google button: `bg-#936674 text-white py-7 text-lg font-bold gap-3 rounded-2xl` (not outline)
- "Secure Access" divider line: `bg-slate-100 h-px`

---

## Implementation Order

| # | Phase | Est. Complexity |
|---|---|---|
| 1 | `Color+Theme.swift` — design token foundation | Low |
| 2 | `MainTabView.swift` — add 2 tabs, reorder | Low |
| 3 | `DashboardView.swift` — calendar header + card colors | Medium |
| 4 | `InboxViewModel` + `ConversationListView` + `ChatView` — message UI alignment | Medium |
| 5 | `CustomerListView` + `CustomerDetailView` + `CustomersViewModel` | High |
| 6 | `AnalyticsView` + `AnalyticsViewModel` — charts + KPIs | High |
| 7 | `ServicesView` + `ServicesViewModel` | Medium |
| 8 | `TeamView` + `TeamViewModel` | Medium |
| 9 | `SettingsView` — refinement | Low |
| 10 | `LoginView` — pixel tweaks | Low |

---

## What NOT to change

- All existing Supabase queries and realtime subscriptions (working correctly)
- All existing Models (`Appointment`, `Customer`, `Employee`, etc.)
- `SupabaseService.swift` auth methods
- `AuthViewModel.swift` session logic
- `AppointmentDetailView.swift` form logic (only visual alignment needed)

---

## Color Hex Helper

All `Color(hex:)` calls already work via the existing extension. The plan adds named semantic aliases so every view uses `Color.primary` instead of `Color(hex: "936674")`, making future brand changes a 1-line fix.
