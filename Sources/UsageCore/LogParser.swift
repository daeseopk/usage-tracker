import Foundation

public enum ParseOutcome: Equatable, Sendable {
    case entry(UsageEntry)
    /// A valid line that carries no billable usage (user turns, tool results, synthetic messages).
    case skipped
    /// A line that looked like usage but could not be decoded.
    case malformed
}

/// Turns one JSONL line of a Claude Code session log into a `UsageEntry`.
public enum LogParser {
    private static let usageMarker = Data("\"usage\"".utf8)
    private static let syntheticModel = "<synthetic>"
    private static let fractionalDateStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let plainDateStyle = Date.ISO8601FormatStyle()

    public static func parse(line: Data) -> ParseOutcome {
        // Cheap pre-filter: most lines (user turns, tool output) have no usage block.
        guard line.range(of: usageMarker) != nil else { return .skipped }
        guard let raw = try? JSONDecoder().decode(RawLine.self, from: line) else { return .malformed }
        guard raw.type == "assistant",
              let message = raw.message,
              let usage = message.usage,
              let model = message.model,
              model != syntheticModel
        else { return .skipped }
        guard let stamp = raw.timestamp, let date = parseDate(stamp) else { return .malformed }

        let cacheCreation = usage.cacheCreationInputTokens ?? 0
        let write5m: Int
        let write1h: Int
        if let breakdown = usage.cacheCreation {
            write5m = breakdown.ephemeral5mInputTokens ?? 0
            write1h = breakdown.ephemeral1hInputTokens ?? 0
        } else {
            // Older logs have no TTL breakdown: assume the default 5-minute cache.
            write5m = cacheCreation
            write1h = 0
        }

        let dedupKey: String? = (message.id == nil && raw.requestId == nil)
            ? nil
            : "\(message.id ?? ""):\(raw.requestId ?? "")"

        return .entry(UsageEntry(
            timestamp: date,
            model: model,
            inputTokens: usage.inputTokens ?? 0,
            outputTokens: usage.outputTokens ?? 0,
            cacheWrite5mTokens: write5m,
            cacheWrite1hTokens: write1h,
            cacheReadTokens: usage.cacheReadInputTokens ?? 0,
            isFastMode: usage.speed == "fast",
            dedupKey: dedupKey
        ))
    }

    static func parseDate(_ value: String) -> Date? {
        if let date = try? fractionalDateStyle.parse(value) { return date }
        return try? plainDateStyle.parse(value)
    }
}

// MARK: - Raw log schema (boundary types, never leave this file)

private struct RawLine: Decodable {
    let type: String?
    let timestamp: String?
    let requestId: String?
    let message: RawMessage?
}

private struct RawMessage: Decodable {
    let id: String?
    let model: String?
    let usage: RawUsage?
}

private struct RawUsage: Decodable {
    let inputTokens: Int?
    let outputTokens: Int?
    let cacheCreationInputTokens: Int?
    let cacheReadInputTokens: Int?
    let cacheCreation: RawCacheCreation?
    let speed: String?

    enum CodingKeys: String, CodingKey {
        case inputTokens = "input_tokens"
        case outputTokens = "output_tokens"
        case cacheCreationInputTokens = "cache_creation_input_tokens"
        case cacheReadInputTokens = "cache_read_input_tokens"
        case cacheCreation = "cache_creation"
        case speed
    }
}

private struct RawCacheCreation: Decodable {
    let ephemeral5mInputTokens: Int?
    let ephemeral1hInputTokens: Int?

    enum CodingKeys: String, CodingKey {
        case ephemeral5mInputTokens = "ephemeral_5m_input_tokens"
        case ephemeral1hInputTokens = "ephemeral_1h_input_tokens"
    }
}
