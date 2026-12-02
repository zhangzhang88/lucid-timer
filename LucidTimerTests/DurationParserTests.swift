import XCTest
@testable import LucidTimer

final class DurationParserTests: XCTestCase {
    func testParsesRequiredNaturalLanguageExamples() {
        XCTAssertEqual(DurationParser.parse("1 min"), 60)
        XCTAssertEqual(DurationParser.parse("25 minutes"), 1500)
        XCTAssertEqual(DurationParser.parse("1 hr, 20 min, 10 sec"), 4810)
    }

    func testParsesCompactAndColonFormats() {
        XCTAssertEqual(DurationParser.parse("1h 20m 10s"), 4810)
        XCTAssertEqual(DurationParser.parse("45s"), 45)
        XCTAssertEqual(DurationParser.parse("05:30"), 330)
        XCTAssertEqual(DurationParser.parse("1:20:10"), 4810)
        XCTAssertEqual(DurationParser.parse("15"), 900)
    }

    func testParsesLucidDottedClockFormat() {
        XCTAssertEqual(DurationParser.parse("1.2"), 62)
        XCTAssertEqual(DurationParser.parse("1.02"), 62)
        XCTAssertEqual(DurationParser.parse("1.20"), 80)
        XCTAssertEqual(DurationParser.parse("12.30"), 750)
        XCTAssertNil(DurationParser.parse("1.60"))
        XCTAssertNil(DurationParser.parse("0.0"))
    }

    func testRejectsInvalidInputs() {
        XCTAssertNil(DurationParser.parse(""))
        XCTAssertNil(DurationParser.parse("   "))
        XCTAssertNil(DurationParser.parse("0 min"))
        XCTAssertNil(DurationParser.parse("-5 min"))
        XCTAssertNil(DurationParser.parse("hello"))
        XCTAssertNil(DurationParser.parse("1 min foo"))
    }

    func testFormatsClockAndLabels() {
        XCTAssertEqual(DurationParser.formatClock(0), "00:00")
        XCTAssertEqual(DurationParser.formatClock(59), "00:59")
        XCTAssertEqual(DurationParser.formatClock(60), "01:00")
        XCTAssertEqual(DurationParser.formatClock(4810), "1:20:10")

        XCTAssertEqual(DurationParser.formatDurationLabel(60), "1 min")
        XCTAssertEqual(DurationParser.formatDurationLabel(65), "1 min 5 sec")
        XCTAssertEqual(DurationParser.formatDurationLabel(1500), "25 min")
        XCTAssertEqual(DurationParser.formatDurationLabel(4810), "1 hr 20 min 10 sec")
    }

    func testFormatsElapsedClock() {
        XCTAssertEqual(DurationParser.formatElapsedClock(0), "00:00")
        XCTAssertEqual(DurationParser.formatElapsedClock(0.9), "00:00")
        XCTAssertEqual(DurationParser.formatElapsedClock(1), "00:01")
        XCTAssertEqual(DurationParser.formatElapsedClock(65.8), "01:05")
        XCTAssertEqual(DurationParser.formatElapsedClock(3661), "1:01:01")
    }
}
