import Foundation

public struct UsageTotals: Equatable, Sendable {
    public var inputTokens = 0
    public var outputTokens = 0
    public var cacheWriteTokens = 0
    public var cacheReadTokens = 0
    public var requestCount = 0
    /// Estimated API-equivalent cost of the entries whose model is in the price table.
    public var cost = 0.0
    /// Entries left out of `cost` because their model has no known price.
    public var unpricedRequestCount = 0

    public init() {}

    public var totalTokens: Int { inputTokens + outputTokens + cacheWriteTokens + cacheReadTokens }

    public static func of(_ entries: some Sequence<UsageEntry>) -> UsageTotals {
        entries.reduce(into: UsageTotals()) { totals, entry in
            totals.inputTokens += entry.inputTokens
            totals.outputTokens += entry.outputTokens
            totals.cacheWriteTokens += entry.cacheWriteTokens
            totals.cacheReadTokens += entry.cacheReadTokens
            totals.requestCount += 1
            if let cost = Pricing.cost(of: entry) {
                totals.cost += cost
            } else {
                totals.unpricedRequestCount += 1
            }
        }
    }
}

public struct ActiveBlock: Equatable, Sendable {
    public let start: Date
    public let end: Date
    public let totals: UsageTotals
    /// Tokens per minute since the block started.
    public let burnRatePerMinute: Double
    /// Tokens the block will reach at its end if the current burn rate holds.
    public let projectedTokens: Int
}

public struct ModelUsage: Identifiable, Equatable, Sendable {
    public let model: String
    public let totals: UsageTotals
    public var id: String { model }
}

public struct UsageSnapshot: Equatable, Sendable {
    public let generatedAt: Date
    public let today: UsageTotals
    public let lastSevenDays: UsageTotals
    public let activeBlock: ActiveBlock?
    /// Largest token total of any finished block in the retained history; the default budget.
    public let largestFinishedBlockTokens: Int
    /// Last 7 days, most tokens first.
    public let byModel: [ModelUsage]
}

public enum SnapshotBuilder {
    private static let sevenDays: TimeInterval = 7 * 24 * 60 * 60

    public static func build(
        entries: [UsageEntry],
        now: Date,
        calendar: Calendar = .current
    ) -> UsageSnapshot {
        let startOfToday = calendar.startOfDay(for: now)
        let weekStart = now.addingTimeInterval(-sevenDays)
        let weekEntries = entries.filter { $0.timestamp >= weekStart && $0.timestamp <= now }

        let blocks = BlockCalculator.blocks(from: entries)
        let active = blocks.last.flatMap { $0.isActive(at: now) ? $0 : nil }
        let largestFinished = blocks
            .filter { $0.end <= now }
            .map { UsageTotals.of($0.entries).totalTokens }
            .max() ?? 0

        let byModel = Dictionary(grouping: weekEntries, by: \.model)
            .map { ModelUsage(model: $0.key, totals: .of($0.value)) }
            .sorted { $0.totals.totalTokens > $1.totals.totalTokens }

        return UsageSnapshot(
            generatedAt: now,
            today: .of(entries.lazy.filter { $0.timestamp >= startOfToday && $0.timestamp <= now }),
            lastSevenDays: .of(weekEntries),
            activeBlock: active.map { makeActiveBlock($0, now: now) },
            largestFinishedBlockTokens: largestFinished,
            byModel: byModel
        )
    }

    private static func makeActiveBlock(_ block: UsageBlock, now: Date) -> ActiveBlock {
        let totals = UsageTotals.of(block.entries)
        let elapsedMinutes = max(now.timeIntervalSince(block.start) / 60, 1)
        let rate = Double(totals.totalTokens) / elapsedMinutes
        let remainingMinutes = max(block.end.timeIntervalSince(now) / 60, 0)
        return ActiveBlock(
            start: block.start,
            end: block.end,
            totals: totals,
            burnRatePerMinute: rate,
            projectedTokens: totals.totalTokens + Int(rate * remainingMinutes)
        )
    }
}
