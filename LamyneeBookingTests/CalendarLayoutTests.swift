import XCTest
@testable import LamyneeBooking

final class CalendarLayoutTests: XCTestCase {
    private let salonId = UUID()
    private let customerId = UUID()

    private func date(_ value: String) -> Date {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: value)!
    }

    private func appointment(_ start: String, _ end: String) -> Appointment {
        Appointment(id: UUID(), salonId: salonId, customerId: customerId, employeeId: nil, startTime: date("2026-11-04 \(start)"), endTime: date("2026-11-04 \(end)"), status: .confirmed, totalPrice: 25, createdAt: Date(), reminderSentAt: nil, bookingSource: .owner)
    }

    private func employee(hours: String, special: String = "[]") throws -> Employee {
        let json = """
        {"id":"11111111-1111-1111-1111-111111111111","salon_id":"22222222-2222-2222-2222-222222222222","name":"Test","role":"employee","created_at":"2026-01-01T00:00:00Z","working_hours":\(hours),"special_hours":\(special)}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Employee.self, from: Data(json.utf8))
    }

    func testEmptyAppointments() { XCTAssertTrue(CalendarLayout.layout([]).isEmpty) }

    func testAdjacentAppointmentsShareColumn() {
        let layout = CalendarLayout.layout([appointment("09:00", "10:00"), appointment("10:00", "11:00")])
        XCTAssertEqual(layout.map(\.column), [0, 0])
        XCTAssertEqual(layout.map(\.totalColumns), [1, 1])
    }

    func testOverlapsSplitIntoColumns() {
        let layout = CalendarLayout.layout([appointment("09:00", "10:00"), appointment("09:30", "10:30"), appointment("11:00", "12:00")])
        XCTAssertEqual(layout.map(\.column), [0, 1, 0])
        XCTAssertEqual(layout.map(\.totalColumns), [2, 2, 1])
    }

    func testChainedOverlapReusesAvailableColumn() {
        let layout = CalendarLayout.layout([appointment("09:00", "11:00"), appointment("09:30", "10:00"), appointment("10:00", "10:30")])
        XCTAssertEqual(layout.map(\.column), [0, 1, 1])
        XCTAssertTrue(layout.allSatisfy { $0.totalColumns == 2 })
    }

    func testBackendHoursDecodeWithoutSilentLoss() throws {
        let employee = try employee(hours: #"{"wednesday":{"starttime":"09:00","endtime":"18:00"}}"#)
        let hours = CalendarLayout.hours(employee: employee, day: date("2026-11-04 12:00"))
        XCTAssertEqual(hours.open, "09:00")
        XCTAssertEqual(hours.close, "18:00")
        XCTAssertEqual(hours.closed, false)
    }

    func testNativeHoursDecode() throws {
        let employee = try employee(hours: #"{"wednesday":{"open":"10:00","close":"19:00","closed":false}}"#)
        XCTAssertEqual(employee.workingHours?["wednesday"]?.open, "10:00")
    }

    func testUnscheduledEmployeeDroppedAndEmptyDayPreserved() throws {
        let employee = try employee(hours: "{}")
        let columns = CalendarLayout.columns(days: [date("2026-11-04 12:00")], employees: [employee])
        XCTAssertEqual(columns.count, 1)
        XCTAssertNil(columns[0].employee)
    }

    func testExceptionDayRetainsStripedEmployeeColumn() throws {
        let employee = try employee(hours: "{}", special: #"[{"startDate":"2026-11-04","endDate":"2026-11-04","exceptionType":"exact","timeOption":"closed"}]"#)
        let columns = CalendarLayout.columns(days: [date("2026-11-04 12:00")], employees: [employee])
        XCTAssertEqual(columns.count, 1)
        XCTAssertEqual(columns[0].employee?.id, employee.id)
        XCTAssertTrue(columns[0].isExceptionDay)
    }

    func testThreeDayColumnsAreGroupedByDay() throws {
        let employee = try employee(hours: #"{"wednesday":{"open":"09:00","close":"18:00","closed":false},"thursday":{"open":"09:00","close":"18:00","closed":false}}"#)
        let columns = CalendarLayout.columns(days: [date("2026-11-04 12:00"), date("2026-11-05 12:00"), date("2026-11-06 12:00")], employees: [employee])
        XCTAssertEqual(columns.count, 3)
        XCTAssertNotEqual(columns[0].id, columns[1].id)
        XCTAssertNotNil(columns[0].employee)
        XCTAssertNil(columns[2].employee)
    }

    func testCustomClosedRange() throws {
        let employee = try employee(hours: "{}", special: #"[{"startDate":"2026-11-01","endDate":"2026-11-30","dayOfWeek":"wednesday","timeOption":"custom","status":"closed","open":"12:00","close":"13:30"}]"#)
        let ranges = CalendarLayout.closedRanges(employee.specialHours, day: date("2026-11-04 12:00"))
        XCTAssertEqual(ranges.count, 1)
        XCTAssertEqual(ranges[0].start, 720)
        XCTAssertEqual(ranges[0].end, 810)
        XCTAssertTrue(CalendarLayout.closedRanges(employee.specialHours, day: date("2026-11-05 12:00")).isEmpty)
    }
}
