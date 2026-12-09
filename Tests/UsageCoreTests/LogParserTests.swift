import Foundation
import Testing
@testable import UsageCore

@Suite("LogParser")
struct LogParserTests {
    private func line(_ json: String) -> Data { Data(json.utf8) }

    private let assistantLine = """
    {"type":"assistant","timestamp":"2026-12-08T09:17:35.933Z","requestId":"req_1",\
    "message":{"id":"msg_1","model":"claude-opus-5-5","usage":{"input_tokens":2,\
    "cache_creation_input_tokens":70873,"cache_read_input_tokens":18260,"output_tokens":672,\
    "cache_creation":{"ephemeral_1h_input_tokens":70873,"ephemeral_5m_input_tokens":0},"speed":"standard"}}}
    """

    @Test("parses an assistant line with a TTL breakdown")
    func parsesAssistantLine() throws {
        guard case .entry(let entry) = LogParser.parse(line: line(assistantLine)) else {
            Issue.record("expected an entry")
            return
        }
        #expect(entry == UsageEntry(
            timestamp: try #require(LogParser.parseDate("2026-12-08T09:17:35.933Z")),
            model: "claude-opus-5-5",
            inputTokens: 2,
            outputTokens: 672,
            cacheWrite5mTokens: 0,
            cacheWrite1hTokens: 70873,
            cacheReadTokens: 18260,
            isFastMode: false,
            dedupKey: "msg_1:req_1"
        ))
    }

    @Test("puts all cache writes on the 5-minute TTL when there is no breakdown")
    func defaultsToFiveMinuteCache() {
        let json = """
        {"type":"assistant","timestamp":"2026-12-08T09:17:35Z","message":{"id":"m","model":"claude-sonnet-5-5",\
        "usage":{"input_tokens":1,"output_tokens":1,"cache_creation_input_tokens":500}}}
        """
        guard case .entry(let entry) = LogParser.parse(line: line(json)) else {
            Issue.record("expected an entry")
            return
        }
        #expect(entry.cacheWrite5mTokens == 500)
    }

    @Test("flags fast mode")
    func flagsFastMode() {
        let json = """
        {"type":"assistant","timestamp":"2026-12-08T09:17:35Z","message":{"model":"claude-opus-5-5",\
        "usage":{"input_tokens":1,"output_tokens":1,"speed":"fast"}}}
        """
        guard case .entry(let entry) = LogParser.parse(line: line(json)) else {
            Issue.record("expected an entry")
            return
        }
        #expect(entry.isFastMode)
    }

    @Test("skips lines without billable usage", arguments: [
        #"{"type":"user","message":{"role":"user","content":"hi"}}"#,
        #"{"type":"assistant","timestamp":"2026-12-08T09:17:35Z","message":{"model":"<synthetic>","usage":{"input_tokens":0}}}"#,
    ])
    func skipsNonUsageLines(json: String) {
        #expect(LogParser.parse(line: line(json)) == .skipped)
    }

    @Test("reports truncated usage lines as malformed")
    func reportsMalformed() {
        #expect(LogParser.parse(line: line(#"{"type":"assistant","message":{"usage":{"input_tok"#)) == .malformed)
    }
}
