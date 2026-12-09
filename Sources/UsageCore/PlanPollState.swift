import Foundation

/// Decides when the official usage endpoint may be called again.
///
/// The endpoint's rate limit is undocumented and likely shared with Claude Code's own `/usage`,
/// so calls are spaced out and every consecutive 429 doubles the wait. Persisted across launches
/// so restarting the app does not hit the endpoint right away.
public struct PlanPollState: Codable, Equatable, Sendable {
    public static let firstBackoff: TimeInterval = 2 * 60
    public static let maxBackoff: TimeInterval = 30 * 60

    public private(set) var lastAttemptAt: Date?
    public private(set) var backoffUntil: Date?
    public private(set) var consecutiveRateLimits = 0

    public init() {}

    public func canFetch(now: Date, minimumGap: TimeInterval) -> Bool {
        if let backoffUntil, now < backoffUntil { return false }
        guard let lastAttemptAt else { return true }
        return now.timeIntervalSince(lastAttemptAt) >= minimumGap
    }

    public mutating func recordAttempt(at now: Date) {
        lastAttemptAt = now
    }

    public mutating func recordSuccess() {
        backoffUntil = nil
        consecutiveRateLimits = 0
    }

    /// - Parameter retryAfter: the server's `Retry-After`, used when longer than our own backoff.
    public mutating func recordRateLimit(at now: Date, retryAfter: TimeInterval?) {
        consecutiveRateLimits += 1
        let exponent = Double(consecutiveRateLimits - 1)
        let backoff = min(Self.firstBackoff * pow(2, exponent), Self.maxBackoff)
        backoffUntil = now.addingTimeInterval(max(backoff, retryAfter ?? 0))
    }
}
