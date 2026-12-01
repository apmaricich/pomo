import XCTest
@testable import pomo

final class PomodoroTests: XCTestCase {
    func testSessionTypeRawValues() {
        XCTAssertEqual(SessionType.work.rawValue, "work")
        XCTAssertEqual(SessionType.breakPeriod.rawValue, "breakPeriod")
    }
}
