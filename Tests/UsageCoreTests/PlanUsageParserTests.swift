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

    private func parseLimits(_ limits: String) throws -> PlanUsage {
        try PlanUsageParser.parse(Data(#"{"seven_day":{"utilization":29},"limits":\#(limits)}"#.utf8))
    }

    @Test("parses a model-scoped weekly limit")
    func scopedLimit() throws {
        let usage = try parseLimits("""
        [{"kind":"weekly_scoped","percent":54,"percent_precise":53.6,"resets_at":"2026-12-16T09:00:00.311735+00:00",
          "scope":{"model":{"id":null,"display_name":"Fable"},"surface":null}}]
        """)
        let resetsAt = try Date.ISO8601FormatStyle().parse("2026-12-16T09:00:00Z")
        #expect(usage.scoped == [ScopedLimit(name: "Fable", window: LimitWindow(percent: 53.6, resetsAt: resetsAt))])
    }

    @Test("falls back to the rounded scoped percent")
    func scopedRoundedPercent() throws {
        let usage = try parseLimits(#"[{"kind":"weekly_scoped","percent":54,"scope":{"model":{"display_name":"Fable"}}}]"#)
        #expect(usage.scoped.first?.window.percent == 54)
    }

    @Test("ignores limits that are not model-scoped weekly windows")
    func unscopedLimits() throws {
        let usage = try parseLimits(#"[{"kind":"session","percent":11,"scope":null},{"kind":"weekly_all","percent":29,"scope":null}]"#)
        #expect(usage.scoped.isEmpty)
    }

    @Test("skips a malformed entry and keeps the valid ones")
    func malformedScopedEntry() throws {
        let usage = try parseLimits(#"[{"kind":"weekly_scoped","percent":"?"},42,{"kind":"weekly_scoped","percent":54,"scope":{"model":{"display_name":"Fable"}}}]"#)
        #expect(usage.scoped.map(\.name) == ["Fable"])
    }

    @Test("keeps the main windows when limits has an unexpected shape")
    func unexpectedLimitsShape() throws {
        #expect(try parseLimits(#"{"new":"shape"}"#).weekly?.percent == 29)
    }

    @Test("decodes a value cached by a version without scoped limits")
    func legacyCache() throws {
        let cached = Data(#"{"weekly":{"percent":29}}"#.utf8)
        let usage = try JSONDecoder().decode(PlanUsage.self, from: cached)
        #expect(usage == PlanUsage(session: nil, weekly: LimitWindow(percent: 29, resetsAt: nil)))
    }

    @Test("rejects a non-JSON body")
    func invalid() {
        #expect(throws: PlanUsageParseError.invalidJSON) {
            try PlanUsageParser.parse(Data("<html>".utf8))
        }
    }
}
