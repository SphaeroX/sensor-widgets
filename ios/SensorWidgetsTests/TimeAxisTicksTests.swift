import Foundation
import XCTest
#if canImport(SensorWidgetsCore)
@testable import SensorWidgetsCore
#endif

/// Time axis (Task_39): same ticks as Dart and Kotlin via the shared fixture. CI only.
final class TimeAxisTicksTests: XCTestCase {

    private func loadFixture() -> [String: Any] {
        let fileManager = FileManager.default
        let currentDir = fileManager.currentDirectoryPath
        let name = "chart/time_axis_cases.json"
        let candidatePaths = [
            "fixtures/\(name)",
            "../fixtures/\(name)",
            "../../fixtures/\(name)",
            "\(currentDir)/fixtures/\(name)",
            "\(currentDir)/../fixtures/\(name)"
        ]
        for path in candidatePaths {
            if fileManager.fileExists(atPath: path),
               let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                return json
            }
        }
        XCTFail("Could not locate fixture \(name)")
        return [:]
    }

    func testLadderMatchesTheFixture() {
        let ladder = (loadFixture()["ladderMinutes"] as? [NSNumber])?.map { $0.intValue }
        XCTAssertEqual(ladder, TimeAxisTicks.ladderMinutes)
    }

    func testTicksMatchTheSharedFixture() {
        let cases = loadFixture()["cases"] as? [[String: Any]] ?? []
        XCTAssertFalse(cases.isEmpty)
        for testCase in cases {
            let name = testCase["name"] as? String ?? "?"
            let result = TimeAxisTicks.compute(
                startMs: (testCase["startMs"] as? NSNumber)!.int64Value,
                endMs: (testCase["endMs"] as? NSNumber)!.int64Value,
                maxTicks: (testCase["maxTicks"] as? NSNumber)!.intValue,
                utcOffsetMinutes: (testCase["utcOffsetMinutes"] as? NSNumber)!.intValue
            )
            XCTAssertEqual(result.stepMinutes, (testCase["stepMinutes"] as? NSNumber)?.intValue, name)
            XCTAssertEqual(
                result.ticks.map { $0.epochMs },
                (testCase["tickMs"] as? [NSNumber] ?? []).map { $0.int64Value },
                name
            )
            XCTAssertEqual(result.ticks.map { $0.label }, testCase["labels"] as? [String] ?? [], name)
        }
    }

    func testNeverMoreThanMaxTicksForVeryLongRanges() {
        let result = TimeAxisTicks.compute(startMs: 0, endMs: 400 * 24 * 3_600_000, maxTicks: 4, utcOffsetMinutes: 0)
        XCTAssertFalse(result.ticks.isEmpty)
        XCTAssertLessThanOrEqual(result.ticks.count, 4)
    }

    func testTickDatesForTheChart() {
        let result = TimeAxisTicks.compute(
            startMs: 1_796_083_200_000,
            endMs: 1_796_094_000_000,
            maxTicks: 4,
            utcOffsetMinutes: 0
        )
        XCTAssertEqual(result.ticks.first?.date, Date(timeIntervalSince1970: 1_796_083_200))
    }
}
