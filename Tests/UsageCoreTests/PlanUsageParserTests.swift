import Foundation
import Testing
@testable import UsageCore

@Suite("PlanUsageParser")
struct PlanUsageParserTests {
    private let body = Data("""
    {"five_hour":{"utilization":9.0,"utilization_precise":8.3,"resets_at":"2026-12-09T05:20:00.005572+00:00"},
     "seven_day":{"utilization":38.0,"resets_at":"2026-12-09T09:00:00.005589+00:00"},
     "seven_day_opus":null,"extra_usage":{"is_enabled":false}}
    """.utf8)

    @Test("prefers the precise session utilization")
    func sessionPercent() throws {
        #expect(try PlanUsageParser.parse(body).session?.percent == 8.3)
    }

    @Test("parses microsecond reset timestamps")
    func resetDate() throws {
        let expected = try Date.ISO8601FormatStyle().parse("2026-12-09T05:20:00Z")
        #expect(try PlanUsageParser.parse(body).session?.resetsAt == expected)
    }

    @Test("falls back to the rounded utilization")
    func weeklyPercent() throws {
        #expect(try PlanUsageParser.parse(body).weekly?.percent == 38)
    }

    @Test("treats missing windows as nil")
    func missingWindows() throws {
        let usage = try PlanUsageParser.parse(Data(#"{"five_hour":null}"#.utf8))
        #expect(usage == PlanUsage(session: nil, weekly: nil))
    }

    @Test("rejects a non-JSON body")
    func invalid() {
        #expect(throws: PlanUsageParseError.invalidJSON) {
            try PlanUsageParser.parse(Data("<html>".utf8))
        }
    }
}
