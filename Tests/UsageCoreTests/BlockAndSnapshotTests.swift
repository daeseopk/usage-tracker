import Foundation
import Testing
@testable import UsageCore

@Suite("BlockCalculator & SnapshotBuilder")
struct BlockAndSnapshotTests {
    /// 2026-12-08 00:00:00 UTC
    private let base = Date(timeIntervalSince1970: 1_796_688_000)
    private let hour: TimeInterval = 3600

    private func entry(at offset: TimeInterval, tokens: Int = 100) -> UsageEntry {
        UsageEntry(timestamp: base.addingTimeInterval(offset), model: "claude-opus-5-5", outputTokens: tokens)
    }

    @Test("floors the block start to the hour")
    func floorsStart() {
        let blocks = BlockCalculator.blocks(from: [entry(at: 1.5 * hour)])
        #expect(blocks.first?.start == base.addingTimeInterval(hour))
    }

    @Test("starts a new block at the first request after the block ends")
    func splitsBlocks() {
        let blocks = BlockCalculator.blocks(from: [entry(at: 0), entry(at: 4 * hour), entry(at: 5 * hour)])
        #expect(blocks.map(\.entries.count) == [2, 1])
    }

    @Test("reports the active block with burn rate and projection")
    func activeBlock() throws {
        let snapshot = SnapshotBuilder.build(
            entries: [entry(at: 0, tokens: 600)],
            now: base.addingTimeInterval(hour)
        )
        let active = try #require(snapshot.activeBlock)
        // 600 tokens over 60 min = 10/min; 240 min remain → 600 + 2400.
        #expect(active.projectedTokens == 3000)
    }

    @Test("uses the largest finished block as the default budget")
    func largestFinishedBlock() {
        let snapshot = SnapshotBuilder.build(
            entries: [entry(at: 0, tokens: 500), entry(at: 6 * hour, tokens: 900), entry(at: 12 * hour, tokens: 50)],
            now: base.addingTimeInterval(13 * hour)
        )
        #expect(snapshot.largestFinishedBlockTokens == 900)
    }

    @Test("has no active block once the last block has ended")
    func noActiveBlock() {
        let snapshot = SnapshotBuilder.build(entries: [entry(at: 0)], now: base.addingTimeInterval(6 * hour))
        #expect(snapshot.activeBlock == nil)
    }
}
