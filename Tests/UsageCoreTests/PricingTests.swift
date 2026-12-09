import Foundation
import Testing
@testable import UsageCore

@Suite("Pricing")
struct PricingTests {
    private let now = Date(timeIntervalSince1970: 0)

    @Test("prefers the longest matching model prefix")
    func longestPrefixWins() {
        #expect(Pricing.price(for: "claude-opus-5-5")?.input == 4)
    }

    @Test("prices every token class")
    func pricesEveryTokenClass() throws {
        // Opus 5.5: $4 in, $20 out, $5 5m write, $8 1h write, $0.20 read — 1M tokens each.
        let entry = UsageEntry(
            timestamp: now, model: "claude-opus-5-5",
            inputTokens: 1_000_000, outputTokens: 1_000_000,
            cacheWrite5mTokens: 1_000_000, cacheWrite1hTokens: 1_000_000, cacheReadTokens: 1_000_000
        )
        let cost = try #require(Pricing.cost(of: entry))
        #expect(abs(cost - 37.2) < 0.0001)
    }

    @Test("doubles the cost in fast mode")
    func fastModeMultiplier() throws {
        let entry = UsageEntry(timestamp: now, model: "claude-opus-5-5", outputTokens: 1_000_000, isFastMode: true)
        let cost = try #require(Pricing.cost(of: entry))
        #expect(abs(cost - 40) < 0.0001)
    }

    @Test("returns nil for unknown models")
    func unknownModel() {
        #expect(Pricing.cost(of: UsageEntry(timestamp: now, model: "gpt-x", inputTokens: 10)) == nil)
    }
}
