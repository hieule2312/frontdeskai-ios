import Foundation

struct SpecialHoursOverride: Codable, Equatable {
    var startDate: String
    var endDate: String
    var exceptionType: String?
    var dayOfWeek: String?
    var daysOfWeek: [String]?
    var status: String?
    var timeOption: String
    var open: String?
    var close: String?

    var isClosed: Bool { status == "closed" || timeOption == "closed" }
    var isWholeDay: Bool { timeOption == "whole" || timeOption == "closed" }

    func matches(_ date: Date, calendar: Calendar = .current) -> Bool {
        let components = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
        let key = String(format: "%04d-%02d-%02d", components.year!, components.month!, components.day!)
        let weekday = CalendarLayout.weekdays[components.weekday! - 1]
        return startDate <= key && key <= endDate && (exceptionType == "exact" || dayOfWeek == "all" || dayOfWeek == weekday || daysOfWeek?.contains(weekday) == true)
    }
}

struct CalendarColumn: Identifiable {
    let day: Date
    let employee: Employee?
    let isExceptionDay: Bool
    var id: String { "\(day.timeIntervalSince1970)-\(employee?.id.uuidString ?? "empty")" }
}

struct AppointmentPlacement: Identifiable {
    let appointment: Appointment
    let column: Int
    let totalColumns: Int
    var id: UUID { appointment.id }
}

enum CalendarLayout {
    static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

    static func hours(employee: Employee, day: Date) -> OpeningPeriod {
        if let special = employee.specialHours?.first(where: { $0.matches(day) }) {
            if special.isClosed && special.isWholeDay { return OpeningPeriod(open: nil, close: nil, closed: true) }
            if !special.isClosed {
                return OpeningPeriod(open: special.timeOption == "whole" ? "00:00" : special.open ?? "09:00", close: special.timeOption == "whole" ? "23:59" : special.close ?? "18:00", closed: false)
            }
        }
        let key = weekdays[Calendar.current.component(.weekday, from: day) - 1]
        return employee.workingHours?[key] ?? OpeningPeriod(open: nil, close: nil, closed: true)
    }

    static func columns(days: [Date], employees: [Employee]) -> [CalendarColumn] {
        days.flatMap { day -> [CalendarColumn] in
            var working: [CalendarColumn] = []
            var exceptions: [CalendarColumn] = []
            for employee in employees {
                if hours(employee: employee, day: day).closed != true {
                    working.append(CalendarColumn(day: day, employee: employee, isExceptionDay: false))
                } else if employee.specialHours?.contains(where: { $0.matches(day) && $0.isClosed && $0.isWholeDay }) == true {
                    exceptions.append(CalendarColumn(day: day, employee: employee, isExceptionDay: true))
                }
            }
            return working.isEmpty && exceptions.isEmpty ? [CalendarColumn(day: day, employee: nil, isExceptionDay: false)] : working + exceptions
        }
    }

    static func layout(_ appointments: [Appointment]) -> [AppointmentPlacement] {
        let sorted = appointments.sorted { $0.startTime == $1.startTime ? $0.id.uuidString < $1.id.uuidString : $0.startTime < $1.startTime }
        var clusters: [[Appointment]] = []
        var cluster: [Appointment] = []
        var end = Date.distantPast
        for appointment in sorted {
            if appointment.startTime >= end && !cluster.isEmpty {
                clusters.append(cluster)
                cluster = []
                end = .distantPast
            }
            cluster.append(appointment)
            end = max(end, appointment.endTime)
        }
        if !cluster.isEmpty { clusters.append(cluster) }
        return clusters.flatMap { cluster in
            var columnEnds: [Date] = []
            var assigned: [(Appointment, Int)] = []
            for appointment in cluster {
                let index = columnEnds.firstIndex(where: { $0 <= appointment.startTime }) ?? columnEnds.count
                if index == columnEnds.count { columnEnds.append(appointment.endTime) } else { columnEnds[index] = appointment.endTime }
                assigned.append((appointment, index))
            }
            return assigned.map { AppointmentPlacement(appointment: $0.0, column: $0.1, totalColumns: columnEnds.count) }
        }
    }

    static func closedRanges(_ overrides: [SpecialHoursOverride]?, day: Date) -> [(start: Int, end: Int)] {
        (overrides ?? []).filter { $0.matches(day) && $0.isClosed }.map {
            $0.isWholeDay ? (0, 1440) : (minutes($0.open ?? "00:00"), minutes($0.close ?? "23:59"))
        }
    }

    static func minutes(_ time: String) -> Int {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : 0
    }

    static func minutes(_ date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}
