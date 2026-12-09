import Foundation
import Testing
@testable import UsageCore

@Suite("PlanPollState")
struct PlanPollStateTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    @Test("allows the first fetch")
    func firstFetch() {
        #expect(PlanPollState().canFetch(now: now, minimumGap: 60))
    }

    @Test("waits for the minimum gap after an attempt")
    func minimumGap() {
        var state = PlanPollState()
        state.recordAttempt(at: now)
        #expect(!state.canFetch(now: now.addingTimeInterval(30), minimumGap: 60))
    }

    @Test("doubles the backoff on consecutive rate limits", arguments: [
        (1, 120.0),
        (2, 240.0),
        (3, 480.0),
        (6, 1800.0),
    ])
    func exponentialBackoff(count: Int, expected: TimeInterval) {
        var state = PlanPollState()
        for _ in 0..<count { state.recordRateLimit(at: now, retryAfter: nil) }
        #expect(state.backoffUntil == now.addingTimeInterval(expected))
    }

    @Test("honors a longer Retry-After")
    func retryAfter() {
        var state = PlanPollState()
        state.recordRateLimit(at: now, retryAfter: 900)
        #expect(state.backoffUntil == now.addingTimeInterval(900))
    }

    @Test("blocks fetching during backoff")
    func blocksDuringBackoff() {
        var state = PlanPollState()
        state.recordRateLimit(at: now, retryAfter: nil)
        #expect(!state.canFetch(now: now.addingTimeInterval(60), minimumGap: 0))
    }

    @Test("resets the backoff after a success")
    func resetsOnSuccess() {
        var state = PlanPollState()
        state.recordRateLimit(at: now, retryAfter: nil)
        state.recordSuccess()
        state.recordRateLimit(at: now, retryAfter: nil)
        #expect(state.backoffUntil == now.addingTimeInterval(120))
    }

    @Test("survives a JSON round trip")
    func codable() throws {
        var state = PlanPollState()
        state.recordAttempt(at: now)
        state.recordRateLimit(at: now, retryAfter: nil)
        let decoded = try JSONDecoder().decode(PlanPollState.self, from: JSONEncoder().encode(state))
        #expect(decoded == state)
    }
}
