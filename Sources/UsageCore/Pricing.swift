import Foundation

/// USD per million tokens.
public struct ModelPrice: Equatable, Sendable {
    public let input: Double
    public let output: Double
    public let cacheRead: Double
    /// Multiplier applied to every token class when the request ran in fast mode.
    public let fastMultiplier: Double

    /// Cache writes are priced relative to base input: 1.25x (5-minute TTL), 2x (1-hour TTL).
    public var cacheWrite5m: Double { input * 1.25 }
    public var cacheWrite1h: Double { input * 2 }
}

/// Anthropic first-party API list prices (source: claude-api skill, cached 2026-11-03).
/// Claude Code subscription plans are not billed per token, so this is an *estimate* of
/// what the same traffic would cost on the API.
public enum Pricing {
    private static let perMillion = 1_000_000.0

    /// Matched by longest prefix, so `claude-opus-5-5` wins over `claude-opus-5`.
    private static let table: [(prefix: String, price: ModelPrice)] = [
        ("claude-fable-5-2", ModelPrice(input: 8, output: 40, cacheRead: 0.20, fastMultiplier: 2)),
        ("claude-mythos-5-2", ModelPrice(input: 8, output: 40, cacheRead: 0.20, fastMultiplier: 2)),
        ("claude-fable-5-1", ModelPrice(input: 10, output: 50, cacheRead: 0.25, fastMultiplier: 1)),
        ("claude-mythos-5-1", ModelPrice(input: 10, output: 50, cacheRead: 0.25, fastMultiplier: 1)),
        ("claude-fable-5", ModelPrice(input: 10, output: 50, cacheRead: 1.00, fastMultiplier: 1)),
        ("claude-mythos-5", ModelPrice(input: 10, output: 50, cacheRead: 1.00, fastMultiplier: 1)),
        ("claude-opus-5-5", ModelPrice(input: 4, output: 20, cacheRead: 0.20, fastMultiplier: 2)),
        ("claude-opus-5", ModelPrice(input: 5, output: 25, cacheRead: 0.50, fastMultiplier: 2)),
        ("claude-opus-4-8", ModelPrice(input: 5, output: 25, cacheRead: 0.50, fastMultiplier: 1)),
        ("claude-opus-4-7", ModelPrice(input: 5, output: 25, cacheRead: 0.50, fastMultiplier: 1)),
        ("claude-opus-4-6", ModelPrice(input: 5, output: 25, cacheRead: 0.50, fastMultiplier: 1)),
        ("claude-sonnet-5-5", ModelPrice(input: 2, output: 10, cacheRead: 0.10, fastMultiplier: 1)),
        ("claude-sonnet-5", ModelPrice(input: 2, output: 10, cacheRead: 0.20, fastMultiplier: 1)),
        ("claude-sonnet-4", ModelPrice(input: 3, output: 15, cacheRead: 0.30, fastMultiplier: 1)),
        // Haiku 5.5: list price for prompts up to 100K tokens. Cache-read rate assumed at the
        // standard 0.1x of input (not published in the source) — needs verification.
        ("claude-haiku-5-5", ModelPrice(input: 0.10, output: 0.50, cacheRead: 0.01, fastMultiplier: 1)),
        ("claude-haiku-4-5", ModelPrice(input: 1, output: 5, cacheRead: 0.10, fastMultiplier: 1)),
    ].sorted { $0.prefix.count > $1.prefix.count }

    public static func price(for model: String) -> ModelPrice? {
        table.first { model.hasPrefix($0.prefix) }?.price
    }

    /// `nil` when the model is not in the price table.
    public static func cost(of entry: UsageEntry) -> Double? {
        guard let price = price(for: entry.model) else { return nil }
        let base = Double(entry.inputTokens) * price.input
            + Double(entry.outputTokens) * price.output
            + Double(entry.cacheWrite5mTokens) * price.cacheWrite5m
            + Double(entry.cacheWrite1hTokens) * price.cacheWrite1h
            + Double(entry.cacheReadTokens) * price.cacheRead
        let multiplier = entry.isFastMode ? price.fastMultiplier : 1
        return base / perMillion * multiplier
    }
}
