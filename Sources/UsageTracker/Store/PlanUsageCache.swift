import Foundation
import UsageCore

/// Persists the last official usage and the polling state, so a relaunch shows the previous
/// value and respects an ongoing backoff instead of calling the endpoint immediately.
struct PlanUsageCache {
    private static let usageKey = "planUsageCache"
    private static let pollStateKey = "planPollState"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadUsage() -> FetchedPlanUsage? {
        guard let stored: StoredUsage = load(Self.usageKey) else { return nil }
        return FetchedPlanUsage(usage: stored.usage, fetchedAt: stored.fetchedAt)
    }

    func saveUsage(_ usage: PlanUsage, fetchedAt: Date) {
        save(StoredUsage(usage: usage, fetchedAt: fetchedAt), forKey: Self.usageKey)
    }

    func loadPollState() -> PlanPollState {
        load(Self.pollStateKey) ?? PlanPollState()
    }

    func savePollState(_ state: PlanPollState) {
        save(state, forKey: Self.pollStateKey)
    }

    /// Undecodable data (e.g. from an older version) is treated as absent.
    private func load<Value: Decodable>(_ key: String) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }

    private func save(_ value: some Encodable, forKey key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}

private struct StoredUsage: Codable {
    let usage: PlanUsage
    let fetchedAt: Date
}
