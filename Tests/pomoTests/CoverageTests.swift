import XCTest
@testable import pomo

/// Additional coverage for argument parsing/validation and statistics
/// period-range derivations. Time-string parsing, work/break stat
/// aggregation and skipped-break detection are already covered in
/// LogCommandTests.swift and StatsTests.swift, so those are not duplicated here.
final class CoverageTests: XCTestCase {

    // MARK: - parseLogArgs: unknown flags and invalid values

    func testParseLogArgsUnknownFlagThrowsWithSensibleError() {
        XCTAssertThrowsError(try parseLogArgs(["--bogus"])) { error in
            // The thrown error should identify the offending argument.
            let description = String(describing: error)
            XCTAssertTrue(description.contains("--bogus"), "Error should mention the unknown flag: \(description)")
        }
    }

    func testParseLogArgsUnknownFlagBetweenValidArgsStillThrows() {
        XCTAssertThrowsError(try parseLogArgs(["-m", "30", "--bogus"]))
    }

    func testParseLogArgsMinutesNonNumericThrows() {
        XCTAssertThrowsError(try parseLogArgs(["-m", "abc"]))
    }

    func testParseLogArgsHoursNonNumericThrows() {
        XCTAssertThrowsError(try parseLogArgs(["-h", "two"]))
    }

    func testParseLogArgsMinutesMissingValueThrows() {
        XCTAssertThrowsError(try parseLogArgs(["-m"]))
    }

    func testParseLogArgsHoursMissingValueThrows() {
        XCTAssertThrowsError(try parseLogArgs(["-h"]))
    }

    func testParseLogArgsBreakWithStartTimeKeepsAllFields() throws {
        let args = try parseLogArgs(["-m", "20", "-t", "10am", "--break"])
        XCTAssertEqual(args.sessionType, .breakPeriod)
        XCTAssertEqual(args.minutes, 20)
        XCTAssertEqual(args.startTimeString, "10am")
    }

    // MARK: - createManualSession: duration validation

    func testCreateManualSessionNegativeMinutesThrows() {
        XCTAssertThrowsError(try createManualSession(minutes: -5, hours: nil, startTime: nil, sessionType: .work))
    }

    func testCreateManualSessionZeroMinutesThrows() {
        XCTAssertThrowsError(try createManualSession(minutes: 0, hours: nil, startTime: nil, sessionType: .work))
    }

    func testCreateManualSessionNegativeHoursThrows() {
        XCTAssertThrowsError(try createManualSession(minutes: nil, hours: -1, startTime: nil, sessionType: .work))
    }

    func testCreateManualSessionZeroHoursThrows() {
        XCTAssertThrowsError(try createManualSession(minutes: nil, hours: 0, startTime: nil, sessionType: .work))
    }

    func testParseLogArgsNegativeMinutesThenCreateManualSessionThrows() throws {
        // -m "-5" parses fine (Int accepts sign); the failure surfaces at creation.
        let parsed = try parseLogArgs(["-m", "-5"])
        XCTAssertEqual(parsed.minutes, -5)
        XCTAssertThrowsError(try createManualSession(minutes: parsed.minutes, hours: parsed.hours, startTime: nil, sessionType: parsed.sessionType))
    }

    // MARK: - computePeriodRange

    private var calendar: Calendar { Calendar(identifier: .gregorian) }

    func testComputePeriodRangeWeekStartsOnFirstDayOfWeek() {
        let (start, end) = computePeriodRange(period: "this week")
        let calendar = self.calendar
        let now = Date()

        // Start of week should be at 00:00:00.
        XCTAssertEqual(calendar.component(.hour, from: start), 0)
        XCTAssertEqual(calendar.component(.minute, from: start), 0)
        XCTAssertEqual(calendar.component(.second, from: start), 0)

        // Start should fall on the first weekday of the calendar (Sunday by default).
        XCTAssertEqual(calendar.component(.weekday, from: start), calendar.firstWeekday)

        // Start should be no more than a week before now, and not in the future.
        XCTAssertLessThanOrEqual(start, end)
        let daysSinceWeekStart = calendar.dateComponents([.day], from: start, to: now).day ?? 0
        XCTAssertGreaterThanOrEqual(daysSinceWeekStart, 0)
        XCTAssertLessThan(daysSinceWeekStart, 7)
    }

    func testComputePeriodRangeMonthStartsOnFirstOfMonth() {
        let (start, _) = computePeriodRange(period: "this month")
        let calendar = self.calendar
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: start)
        let nowComps = calendar.dateComponents([.year, .month], from: Date())

        XCTAssertEqual(comps.year, nowComps.year)
        XCTAssertEqual(comps.month, nowComps.month)
        XCTAssertEqual(comps.day, 1)
        XCTAssertEqual(comps.hour, 0)
        XCTAssertEqual(comps.minute, 0)
        XCTAssertEqual(comps.second, 0)
    }

    func testComputePeriodRangeYearStartsOnJanuaryFirst() {
        let (start, _) = computePeriodRange(period: "this year")
        let calendar = self.calendar
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: start)
        let nowYear = calendar.component(.year, from: Date())

        XCTAssertEqual(comps.year, nowYear)
        XCTAssertEqual(comps.month, 1)
        XCTAssertEqual(comps.day, 1)
        XCTAssertEqual(comps.hour, 0)
        XCTAssertEqual(comps.minute, 0)
        XCTAssertEqual(comps.second, 0)
    }

    // MARK: - getWorkStats / getBreakStats: empty input

    func testGetWorkStatsEmptySessions() {
        let stats = getWorkStats(sessions: [])
        XCTAssertEqual(stats.totalPlanned, 0)
        XCTAssertEqual(stats.totalActual, 0)
        XCTAssertEqual(stats.overflow, 0)
        XCTAssertEqual(stats.sessionCount, 0)
        XCTAssertEqual(stats.completedNaturallyCount, 0)
        XCTAssertEqual(stats.manualSessionCount, 0)
    }

    func testGetBreakStatsEmptySessions() {
        let stats = getBreakStats(sessions: [])
        XCTAssertEqual(stats.breakCount, 0)
        XCTAssertEqual(stats.skippedCount, 0)
        XCTAssertEqual(stats.totalDuration, 0)
        XCTAssertEqual(stats.averageDuration, 0)
    }
}
