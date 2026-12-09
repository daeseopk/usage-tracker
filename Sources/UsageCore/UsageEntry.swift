import Foundation

/// One billed assistant response recorded in a Claude Code session log.
public struct UsageEntry: Equatable, Sendable {
    public let timestamp: Date
    public let model: String
    public let inputTokens: Int
    public let outputTokens: Int
    public let cacheWrite5mTokens: Int
    public let cacheWrite1hTokens: Int
    public let cacheReadTokens: Int
    public let isFastMode: Bool
    /// `message.id` + `requestId`. The same response can be written to several lines/files,
    /// so entries sharing a key are counted once. `nil` when the line carries neither id.
    public let dedupKey: String?

    public init(
        timestamp: Date,
        model: String,
        inputTokens: Int = 0,
        outputTokens: Int = 0,
        cacheWrite5mTokens: Int = 0,
        cacheWrite1hTokens: Int = 0,
        cacheReadTokens: Int = 0,
        isFastMode: Bool = false,
        dedupKey: String? = nil
    ) {
        self.timestamp = timestamp
        self.model = model
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.cacheWrite5mTokens = cacheWrite5mTokens
        self.cacheWrite1hTokens = cacheWrite1hTokens
        self.cacheReadTokens = cacheReadTokens
        self.isFastMode = isFastMode
        self.dedupKey = dedupKey
    }

    public var cacheWriteTokens: Int { cacheWrite5mTokens + cacheWrite1hTokens }

    public var totalTokens: Int { inputTokens + outputTokens + cacheWriteTokens + cacheReadTokens }
}
